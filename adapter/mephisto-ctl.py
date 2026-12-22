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
        # The adapter pushes its snapshot unconditionally on connect, before it even reads
        # the request. So the first line is that push, not the answer to what we asked:
        # the answer (pong/ack/error) is the next message that is not a state.
        parsed: object = None
        found = False
        for _ in range(64):
            reply = reader.readline()
            if not reply:
                break
            candidate = json.loads(reply)
            kind = candidate.get("type") if isinstance(candidate, dict) else None
            if want_state:
                if kind != "state":
                    continue
            elif kind == "state":
                continue
            parsed = candidate
            found = True
            break
        if not found:
            print("adapter sent no reply", file=sys.stderr)
            return 1
        print(json.dumps(parsed, ensure_ascii=False, indent=2 if want_state else None))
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
    sub.add_parser("ping", help="check that the adapter is alive")
    theme = sub.add_parser("theme", help="set the shell theme")
    theme.add_argument("name", choices=("classic", "relic", "mephisto", "serp"))
    sub.add_parser("theme-toggle", help="cycle classic -> relic -> mephisto -> serp")
    action = sub.add_parser("action", help="forward an allowed compositor action")
    action.add_argument("name")
    action.add_argument("value", nargs="?")
    action.add_argument("--window")
    action.add_argument("--command", dest="spawn_command")
    action.add_argument("--layout")
    action.add_argument("--scratchpad")
    action.add_argument("--anchor")
    action.add_argument("--x", type=int)
    action.add_argument("--y", type=int)
    action.add_argument("--skip-confirmation", action="store_true")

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
        elif args.name == "workspace-set-layout":
            message["layout"] = args.value
        elif args.name in ("scratchpad-toggle", "window-toggle-scratchpad"):
            message["scratchpad"] = args.value
        elif args.name == "window-move-to":
            parts = args.value.split()
            if len(parts) != 3:
                print("usage: action window-move-to [anchor x y] [--window ID]", file=sys.stderr)
                return 2
            try:
                message["anchor"] = parts[0]
                message["x"] = int(parts[1])
                message["y"] = int(parts[2])
            except ValueError:
                print("window-move-to needs numeric x and y", file=sys.stderr)
                return 2
        elif args.name == "session-quit" and args.value in ("skip", "skip-confirmation"):
            message["skip_confirmation"] = True
        elif args.name == "submap":
            message["name"] = args.value
        elif args.name == "window-set-region":
            message["region"] = args.value
        elif args.name.startswith("effect-") and args.name.endswith("-set"):
            message["name"] = args.value
        elif args.name.startswith("effect-") and args.name.endswith("-cycle"):
            message["pool"] = args.value
        elif args.name == "output-sdr-white":
            try:
                message["nits"] = int(args.value)
            except ValueError:
                print("output-sdr-white needs numeric nits", file=sys.stderr)
                return 2
        elif args.name == "column-focus-tab":
            try:
                message["index"] = int(args.value)
            except ValueError:
                print("column-focus-tab needs numeric index", file=sys.stderr)
                return 2
        elif args.name in ("screencast-set-output", "output-toggle", "output-enable", "output-disable", "dpms-off", "dpms-on"):
            message["output"] = args.value
        else:
            message["value"] = args.value
    if args.layout is not None:
        message["layout"] = args.layout
    if args.scratchpad is not None:
        message["scratchpad"] = args.scratchpad
    if args.anchor is not None:
        message["anchor"] = args.anchor
    if args.x is not None:
        message["x"] = args.x
    if args.y is not None:
        message["y"] = args.y
    if args.skip_confirmation:
        message["skip_confirmation"] = True
    return exchange(args.socket, [message], False)


if __name__ == "__main__":
    raise SystemExit(main())
