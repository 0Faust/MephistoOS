#!/usr/bin/env python3
"""Save and restore Niri workspace app sessions.

Usage:
  niri-session.py save [name]      Save open windows per workspace (default: "default")
  niri-session.py restore [name]   Restore missing apps on their saved workspaces
  niri-session.py list             List saved sessions as JSON
  niri-session.py delete <name>    Delete a saved session
"""
import configparser
from collections import Counter
import json
import os
import re
import shlex
import subprocess
import sys
import time
from pathlib import Path

STATE_DIR = Path.home() / ".local" / "state" / "mephistoos" / "niri-sessions"
DESKTOP_DIRS = [
    Path.home() / ".local" / "share" / "applications",
    Path("/usr/local/share/applications"),
    Path("/usr/share/applications"),
    Path.home() / ".local" / "share" / "flatpak" / "exports" / "share" / "applications",
    Path("/var/lib/flatpak/exports/share/applications"),
]


def safe_name(raw: str) -> str:
    name = re.sub(r"[^A-Za-z0-9._-]+", "-", (raw or "default").strip()).strip("-")
    return name or "default"


def niri_json(cmd: str):
    out = subprocess.check_output(["niri", "msg", "-j", cmd], text=True, stderr=subprocess.DEVNULL)
    return json.loads(out)


def find_desktop_exec(app_id: str) -> list[str]:
    if not app_id:
        return []
    low = app_id.lower()
    candidates = [f"{app_id}.desktop", f"{low}.desktop"]
    for d in DESKTOP_DIRS:
        if not d.is_dir():
            continue
        for c in candidates:
            p = d / c
            if p.is_file():
                cmd = parse_exec(p)
                if cmd:
                    return cmd
    # Fallback: match basename or StartupWMClass
    for d in DESKTOP_DIRS:
        if not d.is_dir():
            continue
        for p in d.glob("*.desktop"):
            if p.stem.lower() == low or p.stem.lower().endswith("." + low):
                cmd = parse_exec(p)
                if cmd:
                    return cmd
    for d in DESKTOP_DIRS:
        if not d.is_dir():
            continue
        for p in d.glob("*.desktop"):
            wm_class = parse_wm_class(p)
            if wm_class and wm_class.lower() == low:
                cmd = parse_exec(p)
                if cmd:
                    return cmd
    return [app_id]


def parse_wm_class(desktop_file: Path) -> str:
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        cp.read(desktop_file, encoding="utf-8")
        return cp.get("Desktop Entry", "StartupWMClass", fallback="").strip()
    except Exception:
        return ""


def parse_exec(desktop_file: Path) -> list[str]:
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        cp.read(desktop_file, encoding="utf-8")
        raw = cp.get("Desktop Entry", "Exec", fallback="").strip()
    except Exception:
        return []
    if not raw:
        return []
    # Strip desktop entry field codes (%u, %U, %f, %F, %i, %c, %k, etc.)
    cleaned = re.sub(r"%[a-zA-Z]", "", raw).strip()
    try:
        return shlex.split(cleaned)
    except ValueError:
        return cleaned.split()


def notify(title: str, body: str) -> None:
    try:
        subprocess.Popen(
            ["notify-send", "-a", "MephistoOS", title, body],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        pass


def cmd_save(name: str) -> int:
    name = safe_name(name)
    workspaces = niri_json("workspaces")
    windows = niri_json("windows")
    ws_map = {w["id"]: w for w in workspaces}

    entries = []
    for win in windows:
        app_id = (win.get("app_id") or "").strip()
        if not app_id:
            continue
        ws = ws_map.get(win.get("workspace_id"), {})
        entries.append(
            {
                "app_id": app_id,
                "title": win.get("title") or "",
                "workspace_idx": ws.get("idx", 1),
                "workspace_name": ws.get("name") or "",
                "output": ws.get("output") or "",
                "exec": find_desktop_exec(app_id),
            }
        )

    STATE_DIR.mkdir(parents=True, exist_ok=True)
    target = STATE_DIR / f"{name}.json"
    data = {
        "name": name,
        "saved_at": int(time.time()),
        "windows": entries,
    }
    target.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    msg = f"Saved {len(entries)} window(s) to '{name}'"
    print(msg)
    notify("MephistoOS · Niri Session", msg)
    return 0


def cmd_restore(name: str) -> int:
    name = safe_name(name)
    target = STATE_DIR / f"{name}.json"
    if not target.is_file():
        print(f"Session '{name}' not found", file=sys.stderr)
        return 1

    data = json.loads(target.read_text(encoding="utf-8"))
    saved = data.get("windows") or []
    workspaces = niri_json("workspaces")
    windows = niri_json("windows")
    ws_map = {w["id"]: w for w in workspaces}

    running: dict[int, Counter[str]] = {}
    known_ids: set[int] = set()
    for win in windows:
        wid = win.get("id")
        if wid is not None:
            known_ids.add(wid)
        ws_idx = ws_map.get(win.get("workspace_id"), {}).get("idx", 1)
        aid = (win.get("app_id") or "").lower()
        if aid:
            running.setdefault(ws_idx, Counter())[aid] += 1

    by_ws: dict[int, list[dict]] = {}
    for item in saved:
        by_ws.setdefault(int(item.get("workspace_idx") or 1), []).append(item)

    launched = 0
    pending: list[tuple[str, int]] = []
    for ws_idx in sorted(by_ws):
        ws_running = running.setdefault(ws_idx, Counter())
        to_launch: list[dict] = []
        for it in by_ws[ws_idx]:
            aid = (it.get("app_id") or "").lower()
            if not aid:
                continue
            if ws_running[aid] > 0:
                ws_running[aid] -= 1
                continue
            to_launch.append(it)
        if not to_launch:
            continue
        subprocess.run(
            ["niri", "msg", "action", "focus-workspace", str(ws_idx)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
        time.sleep(0.12)
        for it in to_launch:
            cmd = it.get("exec") or find_desktop_exec(it.get("app_id") or "")
            if not cmd:
                continue
            try:
                subprocess.Popen(
                    cmd,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                launched += 1
                pending.append(((it.get("app_id") or "").lower(), ws_idx))
            except OSError:
                continue
            time.sleep(0.15)

    # Relocate slow-starting windows that mapped after we moved to another workspace.
    if pending:
        deadline = time.monotonic() + 5.0
        while pending and time.monotonic() < deadline:
            time.sleep(0.25)
            try:
                cur_ws_map = {w["id"]: w for w in niri_json("workspaces")}
                cur_windows = niri_json("windows")
            except Exception:
                break
            for win in cur_windows:
                wid = win.get("id")
                if wid is None or wid in known_ids:
                    continue
                aid = (win.get("app_id") or "").lower()
                match_idx = next((i for i, (p_aid, _) in enumerate(pending) if p_aid == aid), None)
                if match_idx is None:
                    continue
                known_ids.add(wid)
                _, target_ws = pending.pop(match_idx)
                cur_ws = cur_ws_map.get(win.get("workspace_id"), {}).get("idx")
                if cur_ws != target_ws:
                    subprocess.run(
                        [
                            "niri", "msg", "action", "move-window-to-workspace",
                            "--window-id", str(wid), "--focus", "false", str(target_ws),
                        ],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        check=False,
                    )

    msg = f"Restored '{name}': launched {launched} app(s)"
    print(msg)
    notify("MephistoOS · Niri Session", msg)
    return 0


def cmd_list() -> int:
    out = []
    if STATE_DIR.is_dir():
        for p in sorted(STATE_DIR.glob("*.json")):
            try:
                d = json.loads(p.read_text(encoding="utf-8"))
                out.append(
                    {
                        "name": d.get("name") or p.stem,
                        "saved_at": d.get("saved_at", 0),
                        "count": len(d.get("windows") or []),
                    }
                )
            except Exception:
                continue
    print(json.dumps(out, ensure_ascii=False))
    return 0


def cmd_delete(name: str) -> int:
    name = safe_name(name)
    target = STATE_DIR / f"{name}.json"
    if target.is_file():
        target.unlink()
        print(f"Deleted '{name}'")
        return 0
    print(f"Session '{name}' not found", file=sys.stderr)
    return 1


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    action = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else "default"
    if action == "save":
        return cmd_save(arg)
    if action == "restore":
        return cmd_restore(arg)
    if action == "list":
        return cmd_list()
    if action == "delete":
        return cmd_delete(arg)
    print(f"Unknown action: {action}", file=sys.stderr)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
