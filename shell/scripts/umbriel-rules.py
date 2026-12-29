#!/usr/bin/env python3
"""Transactional manager for Umbriel [[window_rules]] in ~/.config/mephistoos/umbriel-desktop.toml.

Usage:
  umbriel-rules.py list
  umbriel-rules.py add --app <app_id> [--ws <1..9>] [--floating] [--fullscreen]
  umbriel-rules.py remove --index <0..N>
"""

import argparse
import json
import os
import pathlib
import re
import subprocess
import sys

TOML_PATH = pathlib.Path.home() / ".config/mephistoos/umbriel-desktop.toml"
MARKER_START = "# ─── MephistoOS Managed Window Rules (UI) ───"


def parse_rules(text: str) -> list[dict]:
    rules: list[dict] = []
    # Parse [[window_rules]] blocks
    blocks = re.split(r"(?m)^(?=\[\[window_rules\]\])", text)
    for idx, blk in enumerate(blocks):
        if not blk.lstrip().startswith("[[window_rules]]"):
            continue
        app_m = re.search(r'(?m)^\s*app_id\s*=\s*"([^"]+)"', blk)
        if not app_m:
            continue
        ws_m = re.search(r"(?m)^\s*workspace\s*=\s*(\d+)", blk)
        fl_m = re.search(r"(?m)^\s*floating\s*=\s*(true|false)", blk)
        fs_m = re.search(r"(?m)^\s*fullscreen\s*=\s*(true|false)", blk)
        rules.append({
            "index": len(rules),
            "app_id": app_m.group(1),
            "workspace": int(ws_m.group(1)) if ws_m else 0,
            "floating": (fl_m.group(1) == "true") if fl_m else False,
            "fullscreen": (fs_m.group(1) == "true") if fs_m else False,
            "managed": "# mephisto-ui-rule" in blk,
        })
    return rules


def reload_umbriel() -> None:
    try:
        subprocess.run(["umbriel", "msg", "config-reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=4)
    except Exception:
        pass


def atomic_write(path: pathlib.Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".toml.tmp")
    tmp.write_text(content, encoding="utf-8")
    os.replace(tmp, path)


def main() -> int:
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    p_add = sub.add_parser("add")
    p_add.add_argument("--app", required=True)
    p_add.add_argument("--ws", type=int, default=0)
    p_add.add_argument("--floating", action="store_true")
    p_add.add_argument("--fullscreen", action="store_true")
    p_rm = sub.add_parser("remove")
    p_rm.add_argument("--app", required=True)
    args = ap.parse_args()

    text = TOML_PATH.read_text(encoding="utf-8") if TOML_PATH.exists() else ""

    if args.cmd == "list":
        print(json.dumps(parse_rules(text), ensure_ascii=False))
        return 0

    if args.cmd == "add":
        app = args.app.strip().replace('"', "")
        if not app:
            return 1
        lines = ["", "[[window_rules]] # mephisto-ui-rule", f'app_id = "{app}"']
        if args.ws > 0:
            lines.append(f"workspace = {args.ws}")
        if args.floating:
            lines.append("floating = true")
        if args.fullscreen:
            lines.append("fullscreen = true")
        block = "\n".join(lines) + "\n"
        if MARKER_START not in text:
            text = text.rstrip() + "\n\n" + MARKER_START + "\n"
        text = text.rstrip() + "\n" + block
        atomic_write(TOML_PATH, text)
        reload_umbriel()
        print(json.dumps(parse_rules(text), ensure_ascii=False))
        return 0

    if args.cmd == "remove":
        target_app = args.app.strip()
        blocks = re.split(r"(?m)^(?=\[\[window_rules\]\])", text)
        kept = []
        removed = False
        for blk in blocks:
            if not removed and blk.lstrip().startswith("[[window_rules]]"):
                app_m = re.search(r'(?m)^\s*app_id\s*=\s*"([^"]+)"', blk)
                if app_m and app_m.group(1) == target_app:
                    removed = True
                    continue
            kept.append(blk)
        new_text = "".join(kept)
        if removed:
            atomic_write(TOML_PATH, new_text)
            reload_umbriel()
        print(json.dumps(parse_rules(new_text), ensure_ascii=False))
        return 0

    return 0


if __name__ == "__main__":
    sys.exit(main())
