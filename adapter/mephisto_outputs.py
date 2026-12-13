#!/usr/bin/env python3
"""Apply and persist MephistoOS monitor settings to Umbriel TOML via toml_txn.py.

Supports mode, scale, vrr (on/off), hdr (on/off), transform, position, and enabled.
Uses a detached 15s rollback watchdog on `apply` so a black screen always recovers.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import sys

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402


RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
TOKEN_FILE = RUNTIME_DIR / "mephistoos-outputs.pending-confirm"
DESKTOP_TOML = REPO / "session/umbriel-desktop.toml"
RUNTIME_TOML = RUNTIME_DIR / "mephistoos-umbriel.toml"


def format_output_block(name: str, cfg: dict) -> str:
    lines = [f"[output.{name}]"]
    if cfg.get("off"):
        lines.append("enabled = false")
        return "\n".join(lines) + "\n"
    mode = str(cfg.get("mode") or "").strip()
    if mode:
        lines.append(f'mode = "{mode}"')
    scale = cfg.get("scale")
    if scale is not None:
        lines.append(f"scale = {float(scale):.2f}".rstrip("0").rstrip("."))
    if cfg.get("vrr") is not None:
        vrr_val = cfg["vrr"]
        if isinstance(vrr_val, bool):
            vrr_str = "always" if vrr_val else "disabled"
        else:
            vrr_str = str(vrr_val) if str(vrr_val) in ("disabled", "always", "fullscreen", "fullscreen_any") else "disabled"
        lines.append(f'vrr = "{vrr_str}"')
    if cfg.get("hdr") is not None:
        hdr_val = cfg["hdr"]
        if isinstance(hdr_val, bool):
            hdr_str = "on" if hdr_val else "off"
        else:
            hdr_str = str(hdr_val) if str(hdr_val) in ("off", "on", "auto", "fullscreen") else "off"
        lines.append(f'hdr = "{hdr_str}"')
    transform = str(cfg.get("transform") or "normal").lower()
    if transform and transform != "normal":
        lines.append(f'transform = "{transform}"')
    if cfg.get("x") is not None and cfg.get("y") is not None:
        lines.append(f"position = [{int(round(cfg['x']))}, {int(round(cfg['y']))}]")
    return "\n".join(lines) + "\n"


def update_toml_outputs(text: str, outputs: dict) -> str:
    # Replace or append [output.<name>] blocks cleanly.
    for name, cfg in outputs.items():
        if not isinstance(cfg, dict):
            continue
        block = format_output_block(name, cfg)
        pattern = re.compile(
            rf"(?ms)^\[output\.{re.escape(name)}\]\n.*?(?=^\[|\Z)"
        )
        if pattern.search(text):
            text = pattern.sub(block + "\n", text, count=1)
        else:
            text = text.rstrip() + "\n\n" + block
    return text


def main() -> int:
    if len(sys.argv) < 2:
        print(json.dumps({"ok": False, "error": "usage: mephisto_outputs.py apply|save|confirm [json]"}))
        return 2
    cmd = sys.argv[1]
    if cmd == "confirm":
        res = toml_txn.confirm_change(TOKEN_FILE)
        print(json.dumps(res, ensure_ascii=False))
        return 0 if res.get("ok") else 1

    payload = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
    outputs = payload.get("outputs") if isinstance(payload, dict) else {}
    if not isinstance(outputs, dict) or not outputs:
        print(json.dumps({"ok": False, "error": "no outputs provided"}))
        return 1

    # Always update runtime TOML (for live compositor reload); on `save`, also persist to DESKTOP_TOML.
    target = RUNTIME_TOML if RUNTIME_TOML.exists() else DESKTOP_TOML
    candidate = update_toml_outputs(target.read_text(encoding="utf-8"), outputs)
    timeout = 15.0 if cmd == "apply" else 0.0
    res = toml_txn.apply_config(target, candidate, confirm_timeout=timeout, token_file=TOKEN_FILE)
    if res.get("ok") and cmd == "save" and target != DESKTOP_TOML and DESKTOP_TOML.exists():
        persisted = update_toml_outputs(DESKTOP_TOML.read_text(encoding="utf-8"), outputs)
        res_p = toml_txn.apply_config(DESKTOP_TOML, persisted, confirm_timeout=0.0)
        res["persisted"] = res_p.get("ok", False)
    print(json.dumps(res, ensure_ascii=False))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
