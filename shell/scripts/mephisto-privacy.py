#!/usr/bin/env python3
"""MephistoOS stream privacy manager (replaces niri-cast-privacy for Umbriel).

Commands:
  on | off | toggle | status
  app add|remove|toggle|forget [app_id]
  show toggle|on|off|clear [app_id]
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

DEFAULTS = [
    {"id": "org.telegram.desktop", "name": "Telegram", "on": True},
    {"id": "io.github.snowyfluffy.freshgram", "name": "Freshgram", "on": True},
    {"id": "Bitwarden", "name": "Bitwarden", "on": True},
    {"id": "helium", "name": "Helium", "on": True},
    {"id": "discord", "name": "Discord", "on": True},
]

CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config" / "mephistoos"))
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
LIST_PATH = CONFIG_DIR / "privacy.json"
FLAG_PATH = RUNTIME_DIR / "mephistoos-privacy.on"
SHOWN_PATH = RUNTIME_DIR / "mephistoos" / "privacy-shown.json"
ADAPTER_STATE = Path(os.environ.get("MEPHISTO_ADAPTER_DIR") or (RUNTIME_DIR / "mephistoos-adapter")) / "state.json"
SHELL_DIR = Path(__file__).resolve().parent.parent
MEPHISTO_CLI = SHELL_DIR / "bin" / "mephisto"


def load_apps() -> list[dict]:
    if LIST_PATH.exists():
        try:
            data = json.loads(LIST_PATH.read_text(encoding="utf-8"))
            apps = data.get("apps")
            if isinstance(apps, list):
                out = []
                for a in apps:
                    if isinstance(a, dict) and isinstance(a.get("id"), str) and a["id"]:
                        out.append({
                            "id": a["id"],
                            "name": a.get("name") or a["id"],
                            "on": a.get("on", True) is not False,
                        })
                return out
        except (OSError, ValueError):
            pass
    return [dict(item) for item in DEFAULTS]


def save_apps(apps: list[dict]) -> None:
    CONFIG_DIR.mkdir(parents=True, exist_ok=True)
    tmp = LIST_PATH.with_suffix(".json.tmp")
    tmp.write_text(json.dumps({"apps": apps}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(tmp, LIST_PATH)


def load_shown() -> list[str]:
    if SHOWN_PATH.exists():
        try:
            data = json.loads(SHOWN_PATH.read_text(encoding="utf-8"))
            ids = data.get("shown")
            if isinstance(ids, list):
                return [x for x in ids if isinstance(x, str) and x]
        except (OSError, ValueError):
            pass
    return []


def save_shown(shown: list[str]) -> None:
    SHOWN_PATH.parent.mkdir(parents=True, exist_ok=True)
    tmp = SHOWN_PATH.with_suffix(".json.tmp")
    tmp.write_text(json.dumps({"shown": sorted(set(shown))}, ensure_ascii=False) + "\n", encoding="utf-8")
    os.replace(tmp, SHOWN_PATH)


def focused_app_id() -> str:
    try:
        state = json.loads(ADAPTER_STATE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return ""
    if not isinstance(state, dict):
        return ""
    focused = state.get("focused_window")
    if isinstance(focused, dict) and focused.get("app_id"):
        return str(focused["app_id"])
    for w in state.get("windows") or []:
        if isinstance(w, dict) and (w.get("active") or w.get("is_focused")) and w.get("app_id"):
            return str(w["app_id"])
    return ""


def reload_umbriel() -> None:
    if MEPHISTO_CLI.exists():
        subprocess.run([str(MEPHISTO_CLI), "reload-umbriel"], check=False, stdout=subprocess.DEVNULL)


def main(argv: list[str]) -> int:
    if not argv:
        print("usage: mephisto-privacy.py <on|off|toggle|status|app|show>", file=sys.stderr)
        return 2
    cmd = argv[0]

    if cmd == "status":
        print("on" if FLAG_PATH.exists() else "off")
        return 0
    if cmd == "on":
        FLAG_PATH.write_text("on\n", encoding="utf-8")
        reload_umbriel()
        return 0
    if cmd == "off":
        FLAG_PATH.unlink(missing_ok=True)
        reload_umbriel()
        return 0
    if cmd == "toggle":
        if FLAG_PATH.exists():
            FLAG_PATH.unlink(missing_ok=True)
        else:
            FLAG_PATH.write_text("on\n", encoding="utf-8")
        reload_umbriel()
        return 0

    if cmd == "app":
        if len(argv) < 2:
            print("mephisto-privacy: missing app action", file=sys.stderr)
            return 2
        action = argv[1]
        app_id = argv[2] if len(argv) > 2 else focused_app_id()
        if not app_id:
            print("mephisto-privacy: no focused window", file=sys.stderr)
            return 1
        apps = load_apps()
        idx = next((i for i, a in enumerate(apps) if a["id"] == app_id), -1)
        if action == "add":
            if idx >= 0:
                apps[idx]["on"] = True
            else:
                apps.append({"id": app_id, "name": app_id, "on": True})
        elif action == "remove":
            if idx >= 0:
                apps[idx]["on"] = False
        elif action == "forget":
            if idx >= 0:
                apps.pop(idx)
        elif action == "toggle":
            if idx >= 0:
                apps[idx]["on"] = not apps[idx]["on"]
            else:
                apps.append({"id": app_id, "name": app_id, "on": True})
        else:
            print(f"mephisto-privacy: unknown app action: {action}", file=sys.stderr)
            return 2
        save_apps(apps)
        if FLAG_PATH.exists():
            reload_umbriel()
        return 0

    if cmd == "show":
        if len(argv) < 2:
            print("mephisto-privacy: missing show action", file=sys.stderr)
            return 2
        action = argv[1]
        if action == "clear":
            save_shown([])
            if FLAG_PATH.exists():
                reload_umbriel()
            return 0
        app_id = argv[2] if len(argv) > 2 else focused_app_id()
        if not app_id:
            print("mephisto-privacy: no focused window", file=sys.stderr)
            return 1
        shown = load_shown()
        if action == "on":
            if app_id not in shown:
                shown.append(app_id)
        elif action == "off":
            shown = [x for x in shown if x != app_id]
        elif action == "toggle":
            if app_id in shown:
                shown = [x for x in shown if x != app_id]
            else:
                shown.append(app_id)
        else:
            print(f"mephisto-privacy: unknown show action: {action}", file=sys.stderr)
            return 2
        save_shown(shown)
        if FLAG_PATH.exists():
            reload_umbriel()
        return 0

    print(f"mephisto-privacy: unknown command: {cmd}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
