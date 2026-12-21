#!/usr/bin/env python3
"""Save and restore Umbriel workspace app layouts (used by ProjectsHub and Launcher).

Usage:
  umbriel-layouts.py list
  umbriel-layouts.py save <name>
  umbriel-layouts.py restore <name>
  umbriel-layouts.py delete <name>
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

STATE_DIR = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local/state/mephistoos"))
LAYOUTS_FILE = STATE_DIR / "layouts.json"
RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
ADAPTER_STATE = Path(os.environ.get("MEPHISTO_ADAPTER_DIR") or (RUNTIME_DIR / "mephistoos-adapter")) / "state.json"

SKIP_APPS = {"org.quickshell", "quickshell", "mephistoos", "angelos"}


def _load_all() -> dict[str, list[dict]]:
    if not LAYOUTS_FILE.exists():
        return {}
    try:
        data = json.loads(LAYOUTS_FILE.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, json.JSONDecodeError):
        return {}


def _save_all(data: dict[str, list[dict]]) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = LAYOUTS_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    tmp.replace(LAYOUTS_FILE)


def _snapshot_windows() -> list[dict]:
    if not ADAPTER_STATE.exists():
        return []
    try:
        state = json.loads(ADAPTER_STATE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []
    ws_index = {str(w.get("id")): int(w.get("index") or 1) for w in state.get("workspaces", []) if isinstance(w, dict)}
    seen: list[dict] = []
    for win in state.get("windows", []):
        if not isinstance(win, dict):
            continue
        app_id = str(win.get("app_id") or "").strip()
        if not app_id or app_id.lower() in SKIP_APPS:
            continue
        seen.append(
            {
                "app_id": app_id,
                "workspace": ws_index.get(str(win.get("workspace")), 1),
                "floating": bool(win.get("floating")),
            }
        )
    return seen


def _launch_app(app_id: str, floating: bool) -> None:
    action = "spawn-floating" if floating else "spawn"
    if shutil.which(app_id):
        cmd = app_id
    elif shutil.which("gtk-launch"):
        cmd = f"gtk-launch {app_id}"
    else:
        cmd = app_id
    subprocess.run(["umbriel", "msg", action, cmd], check=False, capture_output=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    p_save = sub.add_parser("save")
    p_save.add_argument("name")
    p_rest = sub.add_parser("restore")
    p_rest.add_argument("name")
    p_del = sub.add_parser("delete")
    p_del.add_argument("name")

    args = parser.parse_args()
    data = _load_all()

    if args.cmd == "list":
        for name, entries in sorted(data.items()):
            print(f"{name} ({len(entries)})")
        return 0

    if args.cmd == "save":
        name = args.name.strip()
        if not name:
            sys.exit("name required")
        wins = _snapshot_windows()
        if not wins:
            sys.exit("no windows to save")
        data[name] = wins
        _save_all(data)
        print(f"saved {name} ({len(wins)} windows)")
        return 0

    if args.cmd == "restore":
        name = args.name.strip()
        entries = data.get(name)
        if not entries:
            sys.exit(f"layout not found: {name}")
        current_apps = {w["app_id"].lower() for w in _snapshot_windows()}
        launched = 0
        for item in entries:
            app_id = str(item.get("app_id") or "").strip()
            if not app_id or app_id.lower() in current_apps:
                continue
            ws = int(item.get("workspace") or 1)
            subprocess.run(["umbriel", "msg", "workspace-switch", "--index", str(ws)], check=False, capture_output=True)
            _launch_app(app_id, bool(item.get("floating")))
            current_apps.add(app_id.lower())
            launched += 1
            time.sleep(0.15)
        print(f"restored {name} (+{launched} apps)")
        return 0

    if args.cmd == "delete":
        name = args.name.strip()
        if name in data:
            del data[name]
            _save_all(data)
        print(f"deleted {name}")
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
