#!/usr/bin/env python3
"""Laptop keys status helper for MephistoOS (Umbriel).

Never touches ~/.config/niri; laptop media/brightness/project keys live in
~/.config/mephistoos/umbriel-desktop.toml.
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


def read_status() -> dict:
    has_keys = False
    if TARGET.exists():
        try:
            kb = tomllib.loads(TARGET.read_text(encoding="utf-8")).get("keybinds") or {}
            has_keys = any("XF86MonBrightness" in k for k in kb)
        except Exception:
            pass
    return {"keys": has_keys, "switches": False, "skipped": []}


def main(argv: list[str]) -> int:
    if not argv:
        print(json.dumps(read_status(), ensure_ascii=False))
        return 0
    # Laptop keybindings are managed in umbriel-desktop.toml; return clean status without touching niri.
    print(json.dumps({"ok": True, **read_status()}, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
