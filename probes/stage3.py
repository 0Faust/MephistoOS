"""Exercise the running nested shell. Invoked by run.fish --stage3-check DIR."""
import base64
import io
import json
import os
from pathlib import Path
import select
import shlex
import signal
import subprocess as sp
import sys
import time
from contextlib import ExitStack

from PIL import Image

from umbriel import stop

ROOT = Path(__file__).resolve().parents[1]
PUBLIC = (251, 13, 229)
PRIVATE = (19, 247, 61)
NEUTRAL = (30, 30, 30)
# The app updates the same surface even when minimized. A second capture after
# restore distinguishes a stalled thumbnail from a client that never repainted.
PAINTER = """
import os, sys, time
from pathlib import Path
while True:
    colour = Path(sys.argv[1]).read_text().strip()
    if colour:
        print('\\033[48;2;' + colour + 'm\\033[2J\\033[H', end='', flush=True)
    time.sleep(.15)
"""


def run(*args):
    return sp.check_output(args, timeout=8)


class StepFailure(RuntimeError):
    def __init__(self, step, detail):
        self.step = step
        super().__init__(detail)


def wait_for(step, predicate):
    deadline = time.monotonic() + 6
    while time.monotonic() < deadline:
        try:
            result = predicate()
        except Exception as error:
            raise StepFailure(step, str(error)) from error
        if result:
            return result
        time.sleep(.03)
    raise StepFailure(step, "условие не выполнено за 6 с")


def build_keyboard(binary, directory):
    directory.mkdir(exist_ok=True)
    protocol = Path(binary).resolve().parents[1] / "protocols/virtual-keyboard-unstable-v1.xml"
    for mode, name in [("client-header", "virtual-keyboard.h"), ("private-code", "protocol.c")]:
        run("wayland-scanner", mode, protocol, directory / name)
    flags = shlex.split(run("pkg-config", "--cflags", "--libs", "wayland-client", "xkbcommon").decode())
    helper = directory / "keyboard"
    run("cc", "-I", directory, ROOT / "probes/stage3-keyboard.c", directory / "protocol.c",
        "-o", helper, *flags)
    return helper


class Keyboard:
    codes = {"F8": 66, "F9": 67, "Escape": 1, "Return": 28, "Tab": 15, "Alt": 56, "Shift": 42}

    def __init__(self, helper, stack):
        self.proc = sp.Popen([helper], stdin=sp.PIPE, stdout=sp.PIPE, text=True)
        stack.callback(self.proc.stdout.close)
        stack.callback(self.proc.stdin.close)
        stack.callback(stop, self.proc)
        self.ack("ready", "подключение клавиатуры к вложенной сессии")

    def ack(self, expected, step):
        if not select.select([self.proc.stdout], [], [], 6)[0] or self.proc.stdout.readline().strip() != expected:
            raise StepFailure(step, "нет подтверждения Wayland roundtrip")

    def send(self, name, pressed):
        self.proc.stdin.write(f"{self.codes[name]} {int(pressed)}\n")
        self.proc.stdin.flush()
        self.ack("ok", f"{name} {'press' if pressed else 'release'}")

    def tap(self, name):
        self.send(name, True)
        self.send(name, False)


def paint(path, rgb):
    path.write_text(";".join(map(str, rgb)))


def matches(frame, rgb, tolerance):
    return sum(n for n, pixel in frame.convert("RGB").getcolors(frame.width * frame.height)
               if all(abs(a - b) <= tolerance for a, b in zip(pixel, rgb)))


def main():
    if os.environ.get("MEPHISTO_NESTED") != "1":
        sys.exit("Use session/run.fish --stage3-check DIR")
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True, exist_ok=False)
    binary = os.environ["MEPHISTO_UMBRIEL"]
    ctl = [sys.executable, ROOT / "adapter/mephisto-ctl.py"]
    report = {}

    def windows():
        return json.loads(run(binary, "windows", "--json"))

    def window(wid):
        return next((w for w in windows() if w["id"] == wid), {})

    def action(*args):
        run(binary, "msg", *args)

    def layer(name):
        return any(row["namespace"] == name and row["mapped"]
                   for row in json.loads(run(binary, "layers", "--json")))

    def shell_call(*args):
        return run("qs", "-p", os.environ["MEPHISTO_SHELL"], "ipc", "call", "mephistoos", *args)

    def status():
        return json.loads(shell_call("switchWindowStatus"))

    def key(name):
        keyboard.tap(name)

    def opened():
        def focused():
            layers = json.loads(run(binary, "layers", "--json"))
            return any(row["namespace"] == "mephistoos-alttab" and row["mapped"] and row["focused"]
                       for row in layers)
        wait_for("Alt+Tab: слой показан и получил фокус клавиатуры", focused)
        return status()["serial"]

    def closed(serial, event):
        wait_for(f"Alt+Tab #{serial}: оболочка получила {event}",
                 lambda: status()["receipt"] == f"{serial}:{event}")
        wait_for(f"Alt+Tab #{serial}: слой закрылся после {event}", lambda: not layer("mephistoos-alttab"))


    def shot(name):
        run("grim", str(out / (name + ".png")))

    def frame(wid):
        data = run(sys.executable, ROOT / "shell/scripts/window-preview.py", wid)
        with Image.open(io.BytesIO(base64.b64decode(data.split(b",", 1)[1]))) as image:
            return image.convert("RGB")

    def focus(wid):
        action("window-focus", wid)
        wait_for(f"фокус окна {wid}", lambda: window(wid).get("active"))
        time.sleep(.2)  # wait for the shell's debounced state subscription

    def terminal(app, rgb):
        path = Path(os.environ["XDG_RUNTIME_DIR"]) / (app + ".rgb")
        paint(path, rgb)
        proc = sp.Popen(["foot", "-a", app, "-T", app, sys.executable, "-c", PAINTER, path])
        stack.callback(stop, proc)
        return wait_for(f"появление окна {app}", lambda: next((w["id"] for w in windows() if w["app_id"] == app), None)), path

    def switcher(theme):
        run(*ctl, "theme", theme)
        for wid in (first, second, private):
            focus(wid)
        key("F8")
        serial = opened()
        time.sleep(.4)
        shot("switcher-" + theme)
        key("Escape")
        closed(serial, "Escape")
        wait_for("Esc: вернулся фокус исходного окна", lambda: window(private).get("active"))
        key("F8")
        serial = opened()
        key("Return")
        closed(serial, "confirm")
        wait_for("Enter: фокус перешёл ко второму окну", lambda: window(second).get("active"))
        keyboard.send("Shift", True)
        key("F8")
        keyboard.send("Shift", False)
        serial = opened()
        key("Return")
        closed(serial, "confirm")
        wait_for("Shift+F8 и Enter: фокус перешёл к первому окну", lambda: window(first).get("active"))

    def alt_release():
        for wid in (first, second, private):
            focus(wid)
        keyboard.send("Alt", True)
        key("Tab")
        serial = opened()
        keyboard.send("Alt", False)
        closed(serial, "release")
        wait_for("отпускание Alt: фокус перешёл ко второму окну", lambda: window(second).get("active"))

    def move():
        focus(second)
        run(*ctl, "action", "window-move-to-workspace", "2", "--window", first)
        desks = json.loads(run(binary, "workspaces", "--json"))
        target = next(ws["id"] for ws in desks if ws["index"] == 2)
        wait_for("выбранное окно перешло на стол 2 с фокусом", lambda: window(first)["workspace"] == target and window(first).get("active"))
        if window(second)["workspace"] == target:
            raise RuntimeError("wrong window moved")
        run(*ctl, "action", "window-move-to-workspace", "1", "--window", first)
        wait_for("выбранное окно вернулось на стол 1 с фокусом", lambda: window(first)["workspace"] != target and window(first).get("active"))

    def dynamic():
        focus(first)
        if not window(first)["floating"]:
            action("window-toggle-floating", first)
            wait_for("плавающее окно допускает сворачивание", lambda: window(first).get("minimizable"))
        wait_for("публичный маркер виден перед сворачиванием", lambda: matches(frame(first), PUBLIC, 2) > 40)
        action("window-minimize", first)
        wait_for("окно свернулось", lambda: window(first).get("minimized"))
        start = frame(first)
        start.save(out / "minimized-before.png")
        paint(colour, PRIVATE)
        samples = []
        try:
            for _ in range(3):
                time.sleep(1)
                sample = frame(first)
                samples.append(matches(sample, PRIVATE, 2))
            sample.save(out / "minimized-after.png")
        finally:
            focus(first)
        wait_for("новый цвет виден после восстановления", lambda: matches(frame(first), PRIVATE, 2) > 40)
        return {"status": "live" if max(samples) > 40 else "frozen" if matches(start, PUBLIC, 2) > 40 and matches(sample, PUBLIC, 2) > 40 else "inconclusive",
                "second_colour_pixels": samples}

    def recording(theme):
        # All coloured windows stay on desk 1. Only their overview cards
        # can contribute either marker to the strip on desk 2.
        paint(colour, PUBLIC)
        focus(first)
        wait_for("публичный маркер перед записью", lambda: matches(frame(first), PUBLIC, 2) > 40)
        action("workspace-switch", "--index", "2")
        run(*ctl, "theme", theme)
        time.sleep(.5)
        video = out / ("privacy-" + theme + ".mkv")
        proc = sp.Popen(["wf-recorder", "-D", "--no-dmabuf", "-c", "ffv1", "-f", video])
        try:
            time.sleep(1)
            if proc.poll() is not None:
                raise RuntimeError("recorder exited before opening overview")
            key("F9")
            wait_for("F9: открылся обзор столов", lambda: layer("mephistoos-mission"))
            time.sleep(3)
            shot("overview-" + theme)
        finally:
            if proc.poll() is None:
                proc.send_signal(signal.SIGINT)
                try:
                    proc.wait(5)
                finally:
                    stop(proc)
            if layer("mephistoos-mission"):
                key("Escape")
                wait_for("Esc: закрылся обзор столов", lambda: not layer("mephistoos-mission"))
        if proc.returncode:
            raise RuntimeError("recorder failed")
        # Classify EVERY decoded frame, including the transition. Downscale
        # only the strip that contains workspace cards; their interiors are flat.
        pixels = run("ffmpeg", "-v", "error", "-i", video, "-vf",
                     "crop=iw:ih/4:0:0,scale=640:90:flags=neighbor",
                     "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-")
        stride = 640 * 90 * 3
        counts = []
        for i in range(0, len(pixels), stride):
            image = Image.frombytes("RGB", (640, 90), pixels[i:i+stride])
            counts.append([matches(image, rgb, 8) for rgb in (PUBLIC, PRIVATE)])
        if not counts or max(a for a, _ in counts) < 8:
            raise RuntimeError("public thumbnail marker absent: privacy result inconclusive")
        if any(b for _, b in counts):
            raise RuntimeError("private marker detected in recorded region")
        return {"frames": len(counts), "public_max": max(a for a, _ in counts), "private_max": 0}

    cases = [
        ("switcher_classic", lambda: switcher("classic"), True),
        ("switcher_relic", lambda: switcher("relic"), True),
        ("alt_release_nested", alt_release, True),
        ("move_selected_window", move, False),
        ("minimized", dynamic, False),
        ("recording_classic", lambda: recording("classic"), True),
        ("recording_relic", lambda: recording("relic"), True),
    ]
    def diagnose():
        try:
            return {
                "switcher": status(),
                "active_windows": [w["id"] for w in windows() if w.get("active")],
                "input_layers": [
                    row for row in json.loads(run(binary, "layers", "--json"))
                    if row["focused"] or row["namespace"] == "mephistoos-alttab"
                ],
            }
        except Exception as error:
            return {"diagnostic_error": str(error)}

    helper = None
    for name, test, needs_keyboard in cases:
        step = "подготовка вложенной сессии"
        evidence = {}
        try:
            with ExitStack() as stack:
                if layer("mephistoos-alttab"):
                    shell_call("switchWindow", "cancel")
                    wait_for("восстановление после предыдущей проверки: закрытие Alt+Tab",
                             lambda: not layer("mephistoos-alttab"))
                if layer("mephistoos-mission"):
                    shell_call("mission")
                    wait_for("восстановление после предыдущей проверки: закрытие обзора",
                             lambda: not layer("mephistoos-mission"))
                action("workspace-switch", "--index", "1")
                if needs_keyboard:
                    step = "подключение постоянной тестовой клавиатуры"
                    if helper is None:
                        helper = build_keyboard(binary, Path(os.environ["XDG_RUNTIME_DIR"]) / "stage3-input")
                    keyboard = Keyboard(helper, stack)
                step = "создание трёх тестовых окон"
                first, colour = terminal("mephisto-stage3-public", PUBLIC)
                second, _ = terminal("mephisto-stage3-second", NEUTRAL)
                private, _ = terminal("mephisto-probe-private", PRIVATE)
                step = name
                try:
                    result = test() or "passed"
                except Exception:
                    # Inspect focus while the keyboard and all three windows still exist.
                    evidence = diagnose()
                    raise
            report[name] = result
        except Exception as error:
            report[name] = {"step": getattr(error, "step", step), "error": str(error),
                            **(evidence or diagnose())}
        temp = out / "summary.tmp"
        temp.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
        temp.replace(out / "summary.json")
    print(out / "summary.json")
    return int(any(isinstance(v, dict) and ("error" in v or v.get("status") in ("inconclusive", "frozen")) for v in report.values()))


if __name__ == "__main__":
    sys.exit(main())
