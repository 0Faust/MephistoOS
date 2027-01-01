#!/usr/bin/env python3
"""MephistoOS's little programs for the setup wizard's «Scripts» step (and Settings → Games):
what is there, what runs, switching the services.

  features.py status                 JSON {gameMode, mouse, voice, privacy, ocr, circle, translate, shot, record}:
                                     {"installed", "enabled"} each; mouse also "devices" (the
                                     USB mice) and "uinput" (a virtual mouse may be made); voice
                                     also "model" (the Whisper model is there)
  features.py set game-mode on|off   gaming.autoMode in settings.json (game: no animations,
                                     performance; applied by scripts/mephisto-game-mode.py)
  features.py set mouse on|off       installs scripts/mouse-coalesce.service as a user unit and
                                     enables it (scripts/mouse-coalesce.py thins the mouse in
                                     games; the rate is settings.json gaming.mouseRate)
  features.py set voice on|off       voxtype.service + its indicator (installing it:
                                     scripts/voxtype-install.sh)
"""
import importlib.util
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
BIN = HOME / ".local/bin"
SCRIPTS = Path(__file__).resolve().parent
CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (HOME / ".config" / "mephistoos"))
SETTINGS = CONFIG_DIR / "settings.json"
UNITS = {"mouse": ["mouse-coalesce.service"], "voice": ["voxtype.service"]}
UNIT_TEMPLATE = SCRIPTS / "mouse-coalesce.service"


def have(name):
    return (BIN / name).is_file() or bool(shutil.which(name))


def script(name):
    """A MephistoOS script next to this file (or an installed copy in PATH)."""
    return (SCRIPTS / name).is_file() or have(name)


def read_settings():
    try:
        data = json.loads(SETTINGS.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def write_settings(data):
    SETTINGS.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, indent=4, sort_keys=True) + "\n"
    # written in place: the shell's FileView watches settings.json and reloads it
    SETTINGS.write_text(text, encoding="utf-8")


def set_game_auto(on):
    data = read_settings()
    gaming = data.get("gaming")
    if not isinstance(gaming, dict):
        gaming = {}
        data["gaming"] = gaming
    gaming["autoMode"] = bool(on)
    write_settings(data)
    return True, ""


def enabled(unit):
    r = subprocess.run(["systemctl", "--user", "is-enabled", unit], capture_output=True, text=True)
    return r.stdout.strip() in ("enabled", "enabled-runtime", "static", "alias")


def mice():
    out = []
    for p in sorted(Path("/dev/input/by-id").glob("*-event-mouse")):
        # usb-Vendor_Model_Serial-event-mouse → "Vendor Model"
        name = p.name.removeprefix("usb-").removesuffix("-event-mouse").rsplit("_", 1)[0].replace("_", " ")
        if name not in out:
            out.append(name)
    return out


def status():
    models = HOME / ".local/share" / "voxtype" / "models"
    gaming = read_settings().get("gaming")
    auto_mode = gaming.get("autoMode", True) if isinstance(gaming, dict) else True
    coalescer = bool(script("mouse-coalesce.py") and importlib.util.find_spec("evdev"))
    return {
        "gameMode": {"installed": script("mephisto-game-mode.py"), "enabled": bool(auto_mode)},
        "mouse": {"installed": coalescer, "enabled": coalescer and enabled("mouse-coalesce.service"),
                  "devices": mice(), "uinput": os.access("/dev/uinput", os.W_OK)},
        "voice": {"installed": have("voxtype"), "enabled": enabled("voxtype.service"),
                  "model": any(models.glob("*large-v3-turbo*")) if models.is_dir() else False},
        # MephistoOS's own tools (scripts/mephisto-privacy.py, Privacy.qml, `mephisto privacy`)
        "privacy": {"installed": script("mephisto-privacy.py")
                    and ((SCRIPTS.parent / "bin" / "mephisto").is_file() or have("mephisto")), "enabled": True},
        # OCR of a screen region: classic selector (mephisto-ocr-region.py) or Circle (circle.py)
        "ocr": {"installed": (script("mephisto-ocr-region.py") or script("circle.py"))
                and bool(shutil.which("tesseract") and shutil.which("grim")), "enabled": True},
        # Circle to Search (scripts/circle.py): reading needs tesseract, translating needs trans
        "circle": {"installed": bool(shutil.which("tesseract") and shutil.which("grim")), "enabled": True,
                   "translate": bool(shutil.which("trans"))},
        # the translator (scripts/mephisto-translate.py)
        "translate": {"installed": bool(shutil.which("trans")), "enabled": True},
        # region screenshot (services/Capture.qml screenshotTool, mephisto-record-region.sh)
        "shot": {"installed": script("mephisto-screenshot-region.py") and bool(shutil.which("grim")), "enabled": True},
        # region recording: the script, its region selector, and a recorder it can use
        "record": {"installed": script("mephisto-record-region.sh") and script("mephisto-screenshot-region.py")
                   and bool(shutil.which("wf-recorder") or shutil.which("gpu-screen-recorder")), "enabled": True},
    }


def set_unit(what, on):
    units = UNITS[what]
    cmd = ["systemctl", "--user", "enable" if on else "disable", "--now", *units]
    r = subprocess.run(cmd, capture_output=True, text=True)
    lines = (r.stderr or "").strip().splitlines()
    return r.returncode == 0, lines[-1] if lines else ""


def install_mouse_unit():
    if not (SCRIPTS / "mouse-coalesce.py").is_file() or not UNIT_TEMPLATE.is_file():
        return False, "mouse-coalesce.py or its unit template is missing"
    unit_dir = Path(os.environ.get("XDG_CONFIG_HOME") or (HOME / ".config")) / "systemd/user"
    unit_dir.mkdir(parents=True, exist_ok=True)
    target = unit_dir / "mouse-coalesce.service"
    text = UNIT_TEMPLATE.read_text(encoding="utf-8").replace("@SCRIPT@", str(SCRIPTS / "mouse-coalesce.py"))
    target.write_text(text, encoding="utf-8")
    r = subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True, text=True)
    if r.returncode != 0:
        return False, ((r.stderr or "").strip().splitlines() or ["daemon-reload failed"])[-1]
    return True, ""


def set_mouse(on):
    if on:
        ok, why = install_mouse_unit()
        if not ok:
            return False, why
    return set_unit("mouse", on)


def main():
    if sys.argv[1:] == ["status"] or not sys.argv[1:]:
        print(json.dumps(status(), ensure_ascii=False))
    elif len(sys.argv) == 4 and sys.argv[1] == "set" and sys.argv[2] in ("game-mode", "mouse", "voice") and sys.argv[3] in ("on", "off"):
        what, on = sys.argv[2], sys.argv[3] == "on"
        if what == "game-mode":
            ok, why = set_game_auto(on)
            print(json.dumps({"ok": ok, "why": why}))
            sys.exit(0 if ok else 1)
        elif what == "mouse":
            ok, why = set_mouse(on)
            print(json.dumps({"ok": ok, "why": why}))
            sys.exit(0 if ok else 1)
        ok, why = set_unit(what, on)
        print(json.dumps({"ok": ok, "why": why}))
        sys.exit(0 if ok else 1)
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
