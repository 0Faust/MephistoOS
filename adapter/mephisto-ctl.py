#!/usr/bin/env python3
"""Small client for the MephistoOS adapter control socket.

Examples:
  mephisto-ctl.py state
  mephisto-ctl.py theme classic
  mephisto-ctl.py theme-toggle
  mephisto-ctl.py action workspace-switch 2
"""

from __future__ import annotations

import argparse
import json
import os
import socket
import sys
from pathlib import Path


def default_socket() -> Path:
    explicit = os.environ.get("MEPHISTO_ADAPTER_SOCKET")
    if explicit:
        return Path(explicit)
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    if not runtime:
        raise SystemExit("XDG_RUNTIME_DIR is not set")
    return Path(runtime) / "mephistoos-adapter" / "control.sock"


def exchange(sock_path: Path, messages: list[dict], want_state: bool) -> int:
    client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    client.settimeout(5.0)
    try:
        client.connect(str(sock_path))
        reader = client.makefile("r", encoding="utf-8")
        for message in messages:
            client.sendall((json.dumps(message, ensure_ascii=False) + "\n").encode("utf-8"))
        reply = reader.readline()
        if not reply:
            print("adapter closed the connection", file=sys.stderr)
            return 1
        parsed = json.loads(reply)
        if want_state:
            print(json.dumps(parsed, ensure_ascii=False, indent=2))
        else:
            print(json.dumps(parsed, ensure_ascii=False))
        if isinstance(parsed, dict) and parsed.get("type") == "error":
            return 1
        return 0
    except (OSError, ValueError) as error:
        print(f"adapter error: {error}", file=sys.stderr)
        return 1
    finally:
        client.close()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--socket", type=Path, default=default_socket())
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("state", help="print the current adapter snapshot")
    ping = sub.add_parser("ping", help="check that the adapter is alive")
    theme = sub.add_parser("theme", help="set the shell theme")
    theme.add_argument("name", choices=("classic", "relic", "mephisto"))
    sub.add_parser("theme-toggle", help="switch between classic and relic")
    action = sub.add_parser("action", help="forward an allowed compositor action")
    action.add_argument("name")
    action.add_argument("value", nargs="?")
    action.add_argument("--window")
    action.add_argument("--command", dest="spawn_command")

    args = parser.parse_args()
    if args.command == "state":
        return exchange(args.socket, [{"type": "get-state"}], True)
    if args.command == "ping":
        return exchange(args.socket, [{"type": "ping"}], False)
    if args.command == "theme":
        return exchange(args.socket, [{"type": "theme-set", "theme": args.name}], False)
    if args.command == "theme-toggle":
        return exchange(args.socket, [{"type": "theme-toggle"}], False)

    message = {"type": "action", "action": args.name}
    if args.window is not None:
        message["window"] = args.window
    if args.spawn_command is not None:
        message["command"] = args.spawn_command
    if args.value is not None:
        if args.name in ("workspace-switch", "window-move-to-workspace"):
            try:
                message["workspace"] = int(args.value)
            except ValueError:
                message["workspace"] = args.value
        else:
            message["value"] = args.value
    return exchange(args.socket, [message], False)


if __name__ == "__main__":
    raise SystemExit(main())
