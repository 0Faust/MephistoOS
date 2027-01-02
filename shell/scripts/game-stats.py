#!/usr/bin/env python3
"""The game panel's numbers (services/GamePanel), a JSON line a second while the panel is open:

    game-stats.py [WINDOW_JSON]
    {"fps", "low", "cpu", "gpu", "hud": the game was started with our MangoHud, "pids": the game's}
    game-stats.py --quiet            only makes the files MangoHud watches, counting off

fps, low: the average and the worst 1 % of the last 10 s, from MangoHud inside the game (the
launch line comes from game-tune.py frames). It writes its log only meanwhile: it watches its
settings file, and the file is changed here. (Its control socket is no good: a DirectX 12 game has
two Vulkan instances, the one that draws nothing takes the socket and never answers.) The log is
ours and goes when the panel closes. Ends with its parent or when its stdin closes.
"""
from __future__ import annotations

import ctypes
import json
import os
import select
import signal
import subprocess
import sys
import time
from collections import deque
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

FRAMES = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "mephistoos" / "frames"
# hidden.conf: nothing on the screen; shown.conf: the user's own MangoHud look (game-tune.py picks)
SWITCH = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "mephistoos" / "frames"
OWN = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "MangoHud/MangoHud.conf"
SECONDS = 10
HISTORY = SWITCH.parent / "game-frames.json"      # {app id: [[time, fps, low], …]} for the library
KEPT = 20


class Log:
    """a MangoHud CSV read as it grows: two lines on the system, the columns' names, the frames"""

    def __init__(self, path):
        self.path, self.pos, self.rest, self.column = path, 0, "", None

    def new(self) -> list[float]:
        try:
            with open(self.path, encoding="utf-8", errors="replace") as f:
                f.seek(self.pos)
                text = self.rest + f.read()
                self.pos = f.tell()
        except OSError:
            return []
        *lines, self.rest = text.split("\n")
        out = []
        for line in lines:
            cells = line.split(",")
            if "frametime" in cells:
                self.column = cells.index("frametime")
            elif self.column is not None and len(cells) > self.column:
                try:
                    ms = float(cells[self.column])
                except ValueError:
                    continue
                if 0 < ms < 60000:
                    out.append(ms)
        return out


class Recent:
    def __init__(self, seconds):
        self.seconds, self.parts = seconds, deque()

    def add(self, times, now):
        if times:
            self.parts.append((now, times))

    def at(self, now):
        while self.parts and now - self.parts[0][0] > self.seconds:
            self.parts.popleft()
        return [t for _, part in self.parts for t in part]


def summary(times: list[float]) -> dict:
    if not times:
        return {}
    worst = sorted(times, reverse=True)[:max(1, len(times) // 100)]
    return {"fps": round(1000 * len(times) / sum(times)), "low": round(1000 * len(worst) / sum(worst))}


def remember(app: str, measured: list[dict]):
    """this look at the panel, as one line of the game's history; a glance tells nothing"""
    if not app or len(measured) < SECONDS:
        return
    try:
        history = json.loads(HISTORY.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        history = {}
    history = history if isinstance(history, dict) else {}
    runs = history.get(app) if isinstance(history.get(app), list) else []
    fps, low = (round(sum(m[k] for m in measured) / len(measured)) for k in ("fps", "low"))
    history[app] = [*runs, [int(time.time()), fps, low]][-KEPT:]
    HISTORY.parent.mkdir(parents=True, exist_ok=True)
    part = HISTORY.with_suffix(".part")
    part.write_text(json.dumps(history), encoding="utf-8")
    part.replace(HISTORY)


def switch(on: bool):
    """counting on or off in every running game of ours; the files are changed, never replaced:
    MangoHud watches the file itself"""
    SWITCH.mkdir(parents=True, exist_ok=True)
    FRAMES.mkdir(parents=True, exist_ok=True)
    try:
        own = OWN.read_text(encoding="utf-8", errors="replace").rstrip("\n")
    except OSError:
        own = ""
    own = own + "\n" if own else ""
    count = "autostart_log=1\nlog_interval=0\noutput_folder=%s\n" % FRAMES if on else ""
    # with no_display MangoHud doesn't count, so while it does its picture is there and is empty
    blank = "fps=0\nframetime=0\nframe_timing=0\ncpu_stats=0\ngpu_stats=0\nalpha=0\nbackground_alpha=0\n"
    for name, text in (("hidden.conf", count + blank if on else "no_display\n"), ("shown.conf", own + count)):
        fd = os.open(SWITCH / name, os.O_WRONLY | os.O_CREAT, 0o644)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
            f.truncate()


def ours(pids) -> bool:
    mark = b"MANGOHUD_CONFIGFILE=" + os.fsencode(SWITCH) + b"/"
    for p in pids:
        try:
            if mark in Path("/proc/%d/environ" % p).read_bytes():
                return True
        except OSError:
            pass
    return False


class Hud:
    """the newest log is the game's"""

    def __init__(self, pids):
        self.pids, self.mine = pids, False
        self.log, self.recent = None, Recent(SECONDS)
        switch(True)

    def look(self):
        logs = [f for f in FRAMES.glob("*.csv") if not f.name.endswith("_summary.csv")] if FRAMES.is_dir() else []
        newest = max(logs, key=lambda f: f.stat().st_mtime, default=None)
        if newest and (self.log is None or self.log.path != newest):
            self.log, self.recent = Log(newest), Recent(SECONDS)
        if self.log:
            self.recent.add(self.log.new(), time.monotonic())

    def read(self) -> dict:
        numbers = summary(self.recent.at(time.monotonic()))
        self.mine = self.mine or bool(numbers) or ours(self.pids)
        return {"hud": self.mine, **numbers}

    def close(self):
        switch(False)
        if self.mine:
            time.sleep(0.5)                  # it looks at the file ten times a second, then ends the log
        clean()


def clean():
    if FRAMES.is_dir():
        for f in FRAMES.glob("*.csv"):
            f.unlink(missing_ok=True)


def hwmon(names) -> Path | None:
    for d in Path("/sys/class/hwmon").glob("hwmon*"):
        try:
            if (d / "name").read_text().strip() in names and (d / "temp1_input").exists():
                return d / "temp1_input"
        except OSError:
            pass
    return None


def degrees(path) -> int | None:
    try:
        return round(int(path.read_text()) / 1000) if path else None
    except (OSError, ValueError):
        return None


def nvidia_awake() -> bool:
    """a sleeping card is left asleep: asking it for its temperature would wake it"""
    for d in Path("/sys/bus/pci/devices").glob("*"):
        try:
            if (d / "vendor").read_text().strip() == "0x10de" and (d / "class").read_text().startswith("0x03"):
                return (d / "power/runtime_status").read_text().strip() != "suspended"
        except OSError:
            pass
    return False


def nvidia_temp() -> int | None:
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=temperature.gpu", "--format=csv,noheader,nounits"],
                             capture_output=True, text=True, timeout=3).stdout.split()
        return round(float(out[0]))
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        return None


def game_pids(win: dict) -> list[int]:
    spec = spec_from_file_location("game_mode", Path(__file__).with_name("mephisto-game-mode.py"))
    gm = module_from_spec(spec)
    spec.loader.exec_module(gm)
    return sorted({p for root in gm.boost_pids(win) for p in gm.process_tree(root)} | set(gm.boost_pids(win)))


def main() -> int:
    ctypes.CDLL(None).prctl(1, signal.SIGTERM)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    if sys.argv[1:] == ["--quiet"]:
        switch(False)
        return 0
    FRAMES.mkdir(parents=True, exist_ok=True)
    clean()
    pids, app = [], ""
    if len(sys.argv) > 1:
        try:
            win = json.loads(sys.argv[1])
            app = str(win.get("app_id") or win.get("title") or "").lower()
            pids = game_pids(win)
        except Exception:  # noqa: BLE001 - the numbers come without them
            pids = []
    cpu, amd = hwmon(("coretemp", "k10temp", "zenpower")), hwmon(("amdgpu",))
    hud, turn, gpu, measured = Hud(pids), 0, None, []
    try:
        while True:
            hud.look()
            if turn % 2 == 0:
                gpu = nvidia_temp() if nvidia_awake() else degrees(amd)
            now = hud.read()
            if "fps" in now:
                measured.append(now)
            print(json.dumps({"cpu": degrees(cpu), "gpu": gpu, "pids": pids, **now}), flush=True)
            turn += 1
            if select.select([sys.stdin], [], [], 1)[0] and not sys.stdin.buffer.read1(64):
                return 0
    except BrokenPipeError:
        return 0
    finally:
        remember(app, measured)
        hud.close()


if __name__ == "__main__":
    sys.exit(main())
