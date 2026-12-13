#!/usr/bin/env python3
"""Remember and restore floating window positions via the MephistoOS Umbriel adapter.

Subscribes to $MEPHISTO_ADAPTER_SOCKET (newline-delimited state snapshots).
Saves each closed floating window's (x, y, w, h, output) by app_id into
$MEPHISTO_STATE_DIR/window-memory.json, and moves the first newly opened
floating window of that app back to its remembered coordinates via `window-move-to`.

  window-memory.py            the watcher (services/WindowConfig runs it)
  window-memory.py list       what is kept
  window-memory.py forget [APP_ID]   forget one program, or all
"""
from __future__ import annotations

import json
import os
import socket
import sys
import threading
import time
from pathlib import Path

HOME = Path.home()
STATE_DIR = Path(os.environ.get("MEPHISTO_STATE_DIR") or (HOME / ".local/state/mephistoos"))
STATE = STATE_DIR / "window-memory.json"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
ADAPTER_SOCK = Path(os.environ.get("MEPHISTO_ADAPTER_SOCKET") or (RUNTIME / "mephistoos-adapter/control.sock"))
SKIP = {"", "quickshell", "org.quickshell"}
MIN_W, MIN_H = 200, 120
desk = False


def load() -> dict:
    try:
        return json.loads(STATE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def save(mem: dict) -> None:
    STATE.parent.mkdir(parents=True, exist_ok=True)
    tmp = STATE.with_suffix(".tmp")
    tmp.write_text(json.dumps(mem, ensure_ascii=False, indent=1, sort_keys=True), encoding="utf-8")
    tmp.replace(STATE)


def send_adapter(payload: dict) -> None:
    if not ADAPTER_SOCK.exists():
        return
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(2.0)
            s.connect(str(ADAPTER_SOCK))
            s.sendall((json.dumps(payload, ensure_ascii=False) + "\n").encode("utf-8"))
    except OSError:
        pass


class Memory:
    def __init__(self) -> None:
        self.mem = load()
        self.windows: dict[str, dict] = {}
        self.geo: dict[str, dict] = {}
        self.outputs: dict[str, tuple[int, int]] = {}
        self.seen: set[str] = set()
        self.started = False

    def ingest(self, snap: dict) -> None:
        outs: dict[str, tuple[int, int]] = {}
        for o in snap.get("outputs") or []:
            ls = o.get("logical_size") or {}
            if o.get("name") and ls.get("width") and ls.get("height"):
                outs[str(o["name"])] = (int(ls["width"]), int(ls["height"]))
        if outs:
            self.outputs = outs

        current: dict[str, dict] = {}
        for w in snap.get("windows") or []:
            wid = str(w.get("id") or "")
            if not wid:
                continue
            current[wid] = w
            if w.get("floating") and w.get("w", 0) >= MIN_W and w.get("h", 0) >= MIN_H:
                self.geo[wid] = {
                    "x": int(round(w.get("x", 0))),
                    "y": int(round(w.get("y", 0))),
                    "w": int(w.get("w", 0)),
                    "h": int(w.get("h", 0)),
                    "output": w.get("output") or "",
                }

        if not self.started:
            self.windows = current
            self.seen = set(current.keys())
            self.started = True
            return

        # Closed windows: save last floating geometry
        for wid in list(self.windows.keys()):
            if wid not in current:
                old = self.windows.pop(wid)
                g = self.geo.pop(wid, None)
                self.seen.discard(wid)
                if old.get("floating") and g and desk and not old.get("minimized"):
                    app = str(old.get("app_id") or "")
                    if app not in SKIP and g["w"] >= MIN_W and g["h"] >= MIN_H:
                        self.mem[app] = g
                        save(self.mem)

        # Newly opened floating windows: restore position
        for wid, w in current.items():
            if wid not in self.windows and wid not in self.seen:
                self.seen.add(wid)
                self.restore(wid, w, current)
        self.windows = current

    def restore(self, wid: str, w: dict, current: dict[str, dict]) -> None:
        app = str(w.get("app_id") or "")
        g = self.mem.get(app)
        if not g or app in SKIP or not desk or not w.get("floating"):
            return
        if any(o.get("app_id") == app and oid != wid for oid, o in current.items()):
            return
        threading.Thread(target=self.place, args=(wid, g, str(w.get("output") or "")), daemon=True).start()

    def place(self, wid: str, g: dict, out_name: str) -> None:
        time.sleep(0.15)
        sw, sh = self.outputs.get(out_name) or next(iter(self.outputs.values()), (1920, 1080))
        x = max(0, min(int(g["x"]), sw - min(int(g["w"]), 120)))
        y = max(0, min(int(g["y"]), sh - 60))
        send_adapter({
            "type": "action",
            "action": "window-move-to",
            "window": wid,
            "anchor": "top_left",
            "x": x,
            "y": y,
        })


def read_shell() -> None:
    global desk
    for line in sys.stdin:
        if line.startswith("desk "):
            desk = line.split()[1] == "on"
    os._exit(0)


def serve() -> None:
    threading.Thread(target=read_shell, daemon=True).start()
    mem = Memory()
    while True:
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.connect(str(ADAPTER_SOCK))
                with s.makefile("r", encoding="utf-8") as fh:
                    for line in fh:
                        try:
                            msg = json.loads(line)
                        except ValueError:
                            continue
                        if isinstance(msg, dict) and msg.get("type") == "state":
                            mem.ingest(msg)
        except OSError:
            pass
        time.sleep(2)


def main() -> int:
    a = sys.argv[1:]
    if not a:
        serve()
    elif a[0] == "list":
        for app, g in sorted(load().items()):
            print(f"{app}: {g['w']}x{g['h']} at ({g['x']}, {g['y']}) on {g.get('output')}")
    elif a[0] == "forget":
        mem = load()
        if len(a) > 1:
            mem.pop(a[1], None)
        else:
            mem = {}
        save(mem)
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
