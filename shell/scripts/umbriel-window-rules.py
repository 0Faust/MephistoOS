#!/usr/bin/env python3
"""Transactional manager for user [[window_rule]] entries in umbriel-desktop.toml.

Usage:
  umbriel-window-rules.py list
  umbriel-window-rules.py upsert <app_id> [--floating] [--block-capture] [--blur] [--workspace N]
  umbriel-window-rules.py delete <app_id>
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import sys
import tempfile
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

START_MARK = "# --- mephisto-window-rules:start ---"
END_MARK = "# --- mephisto-window-rules:end ---"
META_PREFIX = "# rule-json: "


def _parse_rules(text: str) -> list[dict]:
    s = text.find(START_MARK)
    e = text.find(END_MARK)
    if s < 0 or e < 0 or e < s:
        return []
    block = text[s + len(START_MARK) : e]
    rules: list[dict] = []
    for line in block.splitlines():
        line = line.strip()
        if line.startswith(META_PREFIX):
            try:
                obj = json.loads(line[len(META_PREFIX) :])
                if isinstance(obj, dict) and obj.get("app_id"):
                    rules.append(obj)
            except json.JSONDecodeError:
                continue
    return rules


def _render_block(rules: list[dict]) -> str:
    if not rules:
        return ""
    lines = [START_MARK]
    for r in rules:
        app_id = str(r["app_id"]).strip()
        if not app_id:
            continue
        meta = {
            "app_id": app_id,
            "floating": bool(r.get("floating")),
            "block_capture": bool(r.get("block_capture")),
            "blur": bool(r.get("blur")),
            "workspace": int(r.get("workspace") or 0),
        }
        lines.append(META_PREFIX + json.dumps(meta, separators=(",", ":"), ensure_ascii=False))
        lines.append("[[window_rule]]")
        lines.append(f"match.app_id = {json.dumps(app_id)}")
        if meta["floating"]:
            lines.append("floating = true")
        if meta["block_capture"]:
            lines.append("block_capture = true")
        if meta["blur"]:
            lines.append("blur = true")
            lines.append("blur_optimized = true")
            lines.append("blur_ignore_alpha = 0.05")
        if meta["workspace"] > 0:
            lines.append(f"workspace = {meta['workspace']}")
        lines.append("")
    lines.append(END_MARK)
    return "\n".join(lines) + "\n"


def _replace_block(text: str, block: str) -> str:
    pattern = re.compile(
        r"\n*" + re.escape(START_MARK) + r".*?" + re.escape(END_MARK) + r"\n*",
        re.DOTALL,
    )
    cleaned = pattern.sub("\n", text).rstrip() + "\n"
    if not block:
        return cleaned
    return cleaned + "\n" + block


def _write_transactional(target: Path, new_text: str) -> None:
    umbriel_bin = toml_txn._default_umbriel()
    with toml_txn.locked(target):
        fd, tmp_name = tempfile.mkstemp(prefix=".rules-", suffix=".toml", dir=str(target.parent))
        tmp = Path(tmp_name)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as fh:
                fh.write(new_text)
            ok, err = toml_txn.validate_toml(umbriel_bin, tmp)
            if not ok:
                raise RuntimeError(f"umbriel validation failed: {err}")
            backups = toml_txn.state_backups_dir()
            backups.mkdir(parents=True, exist_ok=True)
            if target.exists():
                shutil.copy2(target, backups / f"{target.name}.{int(time.time())}.bak")
                toml_txn.prune_backups(backups, target.name)
            tmp.replace(target)
        finally:
            tmp.unlink(missing_ok=True)
    try:
        toml_txn.reload_compositor(umbriel_bin, target)
    except (OSError, RuntimeError) as err:
        print(f"reload warning: {err}", file=sys.stderr)


def main() -> int:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    p_up = sub.add_parser("upsert")
    p_up.add_argument("app_id")
    p_up.add_argument("--floating", action="store_true")
    p_up.add_argument("--block-capture", action="store_true")
    p_up.add_argument("--blur", action="store_true")
    p_up.add_argument("--workspace", type=int, default=0)
    p_del = sub.add_parser("delete")
    p_del.add_argument("app_id")

    args = parser.parse_args()
    target = toml_txn.desktop_toml_path()
    text = target.read_text(encoding="utf-8") if target.exists() else ""
    rules = _parse_rules(text)

    if args.cmd == "list":
        print(json.dumps(rules, ensure_ascii=False))
        return 0

    if args.cmd == "upsert":
        app_id = args.app_id.strip()
        if not app_id:
            sys.exit("app_id is required")
        ws = max(0, min(9, int(args.workspace or 0)))
        if not (args.floating or args.block_capture or args.blur or ws > 0):
            sys.exit("select at least one rule option")
        entry = {
            "app_id": app_id,
            "floating": bool(args.floating),
            "block_capture": bool(args.block_capture),
            "blur": bool(args.blur),
            "workspace": ws,
        }
        rules = [r for r in rules if r.get("app_id") != app_id]
        rules.append(entry)
        _write_transactional(target, _replace_block(text, _render_block(rules)))
        print(json.dumps(rules, ensure_ascii=False))
        return 0

    if args.cmd == "delete":
        app_id = args.app_id.strip()
        rules = [r for r in rules if r.get("app_id") != app_id]
        _write_transactional(target, _replace_block(text, _render_block(rules)))
        print(json.dumps(rules, ensure_ascii=False))
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
