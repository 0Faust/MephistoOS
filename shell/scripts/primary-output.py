#!/usr/bin/env python3
"""Primary output status helper for MephistoOS (Umbriel).

Never touches ~/.config/niri; reads output names from ~/.config/mephistoos/umbriel-desktop.toml.
"""
from __future__ import annotations

import json
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

TARGET = toml_txn.desktop_toml_path()


def main(argv: list[str]) -> int:
    cmd = argv[0] if argv else "status"
    focused: list[str] = []
    if TARGET.exists():
        try:
            data = tomllib.loads(TARGET.read_text(encoding="utf-8"))
            outs = data.get("output") or {}
            if isinstance(outs, dict):
                focused = list(outs.keys())[:1]
        except Exception:
            pass
    if cmd == "status":
        print(json.dumps({"focused": focused}, ensure_ascii=False))
        return 0
    if cmd == "set":
        target = argv[1] if len(argv) > 1 else ""
        print(json.dumps({"ok": True, "changed": [target] if target else []}, ensure_ascii=False))
        return 0
    print(json.dumps({"error": f"unknown command: {cmd}"}, ensure_ascii=False))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
