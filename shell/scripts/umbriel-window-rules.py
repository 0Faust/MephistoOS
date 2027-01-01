#!/usr/bin/env python3
"""Transactional manager for user [[window_rule]] entries in umbriel-desktop.toml.

Usage:
  umbriel-window-rules.py list
  umbriel-window-rules.py upsert <app_id> [--floating] [--block-capture] [--blur] [--fullscreen] [--workspace N]
  umbriel-window-rules.py delete <app_id>
  umbriel-window-rules.py migrate     rules of the removed second editor moved here; no reload
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

START_MARK = "# --- mephisto-window-rules:start ---"
END_MARK = "# --- mephisto-window-rules:end ---"
META_PREFIX = "# rule-json: "
LEGACY_MARK = "# ─── MephistoOS Managed Window Rules (UI) ───"
LEGACY_HEADER = re.compile(r"[ \t]*\[\[window_rules\]\][ \t]*# mephisto-ui-rule")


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
            "fullscreen": bool(r.get("fullscreen")),
            "workspace": int(r.get("workspace") or 0),
        }
        lines.append(META_PREFIX + json.dumps(meta, separators=(",", ":"), ensure_ascii=False))
        lines.append("[[window_rule]]")
        lines.append(f"match.app_id = {json.dumps('^' + re.escape(app_id) + '$', ensure_ascii=False)}")
        if meta["floating"]:
            lines.append("default_floating = true")
        if meta["fullscreen"]:
            lines.append("default_fullscreen = true")
        if meta["block_capture"]:
            lines.append("block_capture = true")
        if meta["blur"]:
            lines.append("blur = true")
            lines.append("blur_optimized = true")
            lines.append("blur_ignore_alpha = 0.05")
        if meta["workspace"] > 0:
            lines.append(f"default_workspace = {meta['workspace']}")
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


def _migrate_legacy(text: str) -> tuple[str, list[dict]]:
    """Move rules of the removed second editor ([[window_rules]], a key Umbriel does not have) here.

    Returns the new text and all rules. Only blocks that editor marked are touched; when both
    editors had a rule for an app, the one from this editor wins.
    """
    rules = _parse_rules(text)
    known = {r["app_id"] for r in rules}
    kept: list[str] = []
    found = False
    for block in re.split(r"(?m)^(?=[ \t]*\[)", text):
        if not LEGACY_HEADER.match(block):
            kept.append(block)
            continue
        found = True
        app = re.search(r'(?m)^\s*app_id\s*=\s*"([^"]+)"', block)
        if app and app.group(1) not in known:
            known.add(app.group(1))
            workspace = re.search(r"(?m)^\s*workspace\s*=\s*(\d+)", block)
            rules.append({
                "app_id": app.group(1),
                "workspace": int(workspace.group(1)) if workspace else 0,
                "floating": bool(re.search(r"(?m)^\s*floating\s*=\s*true", block)),
                "fullscreen": bool(re.search(r"(?m)^\s*fullscreen\s*=\s*true", block)),
            })
        # comments after the last key belong to whatever follows the block
        kept.append("\n" + "".join(l for l in block.splitlines(keepends=True)[1:] if l.lstrip().startswith("#")))
    if not found:
        return text, rules
    cleaned = "".join(kept).replace(LEGACY_MARK + "\n", "")
    return _replace_block(cleaned, _render_block(rules)), rules


def _write(target: Path, new_text: str, reload: bool = True) -> None:
    result = toml_txn.apply_config(target, new_text, toml_txn._default_umbriel(), reload=reload)
    if not result.get("ok"):
        raise RuntimeError(f"rule not saved ({result.get('stage')}): {result.get('error')}")


def main() -> int:
    parser = argparse.ArgumentParser()
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list")
    p_up = sub.add_parser("upsert")
    p_up.add_argument("app_id")
    p_up.add_argument("--floating", action="store_true")
    p_up.add_argument("--block-capture", action="store_true")
    p_up.add_argument("--blur", action="store_true")
    p_up.add_argument("--fullscreen", action="store_true")
    p_up.add_argument("--workspace", type=int, default=0)
    p_del = sub.add_parser("delete")
    p_del.add_argument("app_id")
    sub.add_parser("migrate")

    args = parser.parse_args()
    target = toml_txn.desktop_toml_path()
    original = target.read_text(encoding="utf-8") if target.exists() else ""
    text, rules = _migrate_legacy(original)

    if args.cmd in ("list", "migrate"):
        if text != original:
            try:
                _write(target, text, reload=args.cmd == "list")
            except RuntimeError as err:
                print(err, file=sys.stderr)
                if args.cmd == "migrate":
                    return 1
        if args.cmd == "list":
            print(json.dumps(rules, ensure_ascii=False))
        return 0

    app_id = args.app_id.strip()
    rules = [r for r in rules if r.get("app_id") != app_id]
    if args.cmd == "upsert":
        if not app_id:
            sys.exit("app_id is required")
        ws = max(0, min(9, int(args.workspace or 0)))
        if not (args.floating or args.block_capture or args.blur or args.fullscreen or ws > 0):
            sys.exit("select at least one rule option")
        rules.append({
            "app_id": app_id,
            "floating": args.floating,
            "block_capture": args.block_capture,
            "blur": args.blur,
            "fullscreen": args.fullscreen,
            "workspace": ws,
        })
    try:
        _write(target, _replace_block(text, _render_block(rules)))
    except RuntimeError as err:
        sys.exit(str(err))
    print(json.dumps(rules, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
