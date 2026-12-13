#!/usr/bin/env python3
"""Read or update Umbriel window layout preferences in umbriel-desktop.toml transactionally.

Preserves the JSON interface expected by Settings → Windows:
  window-config.py                 -> JSON with current values
  window-config.py '<json>'        -> apply changes (gaps, center, defaultWidth, presets, frame, ...)
"""
from __future__ import annotations

import json
import re
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

TARGET = REPO / "session" / "umbriel-desktop.toml"
CENTER_TO_TOML = {"never": "never", "always": "always", "on-overflow": "on_overflow"}
CENTER_FROM_TOML = {v: k for k, v in CENTER_TO_TOML.items()}


def _parse_fraction(w: str) -> float | None:
    m = re.match(r"^proportion\s+(0?\.\d+|1(?:\.0+)?)$", str(w).strip())
    if m:
        return max(0.1, min(1.0, float(m.group(1))))
    return None


def _read_toml() -> tuple[str, dict]:
    text = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""
    data = tomllib.loads(text) if text else {}
    return text, data


def current() -> dict:
    text, data = _read_toml()
    layout = data.get("layout") or {}
    scrolling = layout.get("scrolling") or {}
    appearance = data.get("appearance") or {}
    keybinds = data.get("keybinds") or {}

    presets_raw = layout.get("extent_presets") or [0.33333, 0.5, 0.66667]
    presets = [f"proportion {round(float(x), 5)}" for x in presets_raw if isinstance(x, (int, float))]
    def_frac = float(scrolling.get("default_extent_fraction", 0.5))
    bw = int(appearance.get("border_width", 2))
    frame = "none" if bw == 0 else "all"

    binds_blob = json.dumps(keybinds)
    return {
        "gaps": float(layout.get("gap", 8)),
        "center": CENTER_FROM_TOML.get(str(scrolling.get("center_focused", "never")), "never"),
        "defaultWidth": f"proportion {round(def_frac, 5)}",
        "presets": presets,
        "frame": frame,
        "apps": {},
        "taskmgr": None,
        "alttab": "switchWindow" in binds_blob,
        "lens": "lens in" in binds_blob,
        "quit": "game off" in binds_blob,
        "streamAngel": False,
        "chalk": "chalk" in binds_blob,
        "peek": "showDesktop" in binds_blob,
    }


def apply(changes: dict) -> None:
    text, _ = _read_toml()
    updated = text

    layout_upd: dict[str, object] = {}
    scrolling_upd: dict[str, object] = {}
    appearance_upd: dict[str, object] = {}

    if "gaps" in changes:
        g = int(changes["gaps"])
        if not 0 <= g <= 64:
            raise ValueError("gap out of range")
        layout_upd["gap"] = g

    if "center" in changes:
        c = changes["center"]
        if c not in CENTER_TO_TOML:
            raise ValueError("invalid centering")
        scrolling_upd["center_focused"] = CENTER_TO_TOML[c]

    if "defaultWidth" in changes:
        frac = _parse_fraction(changes["defaultWidth"])
        if frac is not None:
            scrolling_upd["default_extent_fraction"] = round(frac, 4)

    if "presets" in changes:
        ps = [round(f, 5) for p in (changes["presets"] or []) if (f := _parse_fraction(p)) is not None]
        if ps:
            layout_upd["extent_presets"] = ps

    if "frame" in changes:
        fr = changes["frame"]
        if fr == "none":
            appearance_upd["border_width"] = 0
        elif fr == "all":
            appearance_upd["border_width"] = 2
        elif fr == "focus":
            appearance_upd["border_width"] = 3
        else:
            raise ValueError("invalid frame")

    if layout_upd:
        updated = toml_txn.upsert_section_keys(updated, "layout", layout_upd)
    if scrolling_upd:
        updated = toml_txn.upsert_section_keys(updated, "layout.scrolling", scrolling_upd)
    if appearance_upd:
        updated = toml_txn.upsert_section_keys(updated, "appearance", appearance_upd)

    if updated == text:
        print("No changes")
        return

    res = toml_txn.apply_config(TARGET, updated)
    if not res.get("ok"):
        raise RuntimeError("umbriel config validate failed, rolled back: " + str(res.get("error", ""))[-300:])
    print("Saved · " + str(res.get("backup", "")))


if __name__ == "__main__":
    if len(sys.argv) == 1:
        print(json.dumps(current(), ensure_ascii=False))
    else:
        apply(json.loads(sys.argv[1]))
