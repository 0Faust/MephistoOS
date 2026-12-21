#!/usr/bin/env python3
"""Lightweight filesystem helper for MephistoOS Typer (list, read, write UTF-8 docs)."""
from __future__ import annotations

import json
import os
import sys
from pathlib import Path

EXTS = {".md", ".markdown", ".txt", ".org", ".rst", ".json", ".toml", ".yaml", ".yml"}
MAX_BYTES = 2 * 1024 * 1024


def cmd_list(folder: str) -> int:
    root = Path(os.path.expanduser(folder or "~/Documents/Typer"))
    if not root.exists():
        root.mkdir(parents=True, exist_ok=True)
    items = []
    try:
        for entry in sorted(root.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
            if entry.name.startswith("."):
                continue
            if entry.is_file() and (entry.suffix.lower() in EXTS or entry.suffix == ""):
                items.append({"name": entry.name, "path": str(entry), "dir": False})
            elif entry.is_dir():
                for child in sorted(entry.iterdir(), key=lambda p: p.name.lower())[:50]:
                    if child.is_file() and not child.name.startswith(".") and child.suffix.lower() in EXTS:
                        items.append({"name": f"{entry.name}/{child.name}", "path": str(child), "dir": False})
            if len(items) >= 200:
                break
    except OSError as exc:
        print(json.dumps({"error": str(exc), "items": []}))
        return 1
    print(json.dumps({"folder": str(root), "items": items}, ensure_ascii=False))
    return 0


def cmd_read(path_str: str) -> int:
    path = Path(os.path.expanduser(path_str))
    try:
        raw = path.read_bytes()
        if len(raw) > MAX_BYTES:
            print(json.dumps({"error": "File is larger than 2 MB"}))
            return 1
        if b"\x00" in raw[:4096]:
            print(json.dumps({"error": "Binary file cannot be opened as text"}))
            return 1
        text = raw.decode("utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    print(json.dumps({"path": str(path), "name": path.name, "text": text}, ensure_ascii=False))
    return 0


def cmd_write(path_str: str) -> int:
    path = Path(os.path.expanduser(path_str))
    text = sys.stdin.read()
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
        tmp.write_text(text, encoding="utf-8")
        os.replace(tmp, path)
    except OSError as exc:
        print(json.dumps({"error": str(exc)}))
        return 1
    print(json.dumps({"ok": True, "path": str(path), "name": path.name}, ensure_ascii=False))
    return 0


def main() -> int:
    if len(sys.argv) < 2:
        return 2
    cmd = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    if cmd == "list":
        return cmd_list(arg)
    if cmd == "read":
        return cmd_read(arg)
    if cmd == "write":
        return cmd_write(arg)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
