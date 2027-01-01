"""What Umbriel shows right now, from the MephistoOS adapter (the only owner of Umbriel's IPC).

The adapter sends its whole snapshot to every client that connects, then again on each change:
one JSON object a line, {"type": "state", "windows": […], "workspaces": […], "outputs": […], …}.
"""
from __future__ import annotations

import json
import os
import socket
from pathlib import Path


def socket_path() -> Path:
    explicit = os.environ.get("MEPHISTO_ADAPTER_SOCKET")
    if explicit:
        return Path(explicit)
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    return Path(os.environ.get("MEPHISTO_ADAPTER_DIR") or Path(runtime) / "mephistoos-adapter") / "control.sock"


def connect(timeout: float = 3.0) -> socket.socket:
    """a connection whose first line is the snapshot; OSError when the adapter is not there"""
    conn = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    conn.settimeout(timeout)
    try:
        conn.connect(str(socket_path()))
    except OSError:
        conn.close()
        raise
    return conn


def snapshot(timeout: float = 3.0) -> dict:
    """the state now; {} when the adapter is not running or Umbriel is not connected to it"""
    try:
        with connect(timeout) as conn, conn.makefile("r", encoding="utf-8") as lines:
            state = json.loads(lines.readline() or "{}")
    except (OSError, ValueError):
        return {}
    return state if isinstance(state, dict) and state.get("connected") else {}


def rows(state: dict, key: str) -> list[dict]:
    return [row for row in state.get(key) or [] if isinstance(row, dict)]


def outputs() -> list[dict]:
    return rows(snapshot(), "outputs")


def modes(output: dict) -> tuple[dict, dict] | None:
    """(the mode now, the fastest one at that size) of a listed output; None when it is off"""
    listed = [m for m in output.get("modes") or [] if isinstance(m, dict)]
    now = next((m for m in listed if m.get("current")), None)
    if not output.get("enabled") or now is None:
        return None
    same = [m for m in listed if (m["width"], m["height"]) == (now["width"], now["height"])]
    return now, max(same, key=lambda m: m["refresh_mhz"])
