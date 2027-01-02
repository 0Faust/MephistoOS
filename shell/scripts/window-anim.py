#!/usr/bin/env python3
"""Read or set Umbriel window open/close animations ([animation.windows_in], [animation.windows_out]).

  window-anim.py                          -> {"open": {"preset", "speed", "ms"},
                                              "close": {...}, "presets": {"open": [...], "close": [...]}}
  window-anim.py <open|close> <preset> [speed]
  window-anim.py recolor [palette.json]   -> no-op on Umbriel (keeps hook compatibility)
"""
from __future__ import annotations

import json
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

TARGET = toml_txn.desktop_toml_path()
SECTIONS = {"open": "animation.windows_in", "close": "animation.windows_out"}
PRESETS = {
    "open": ["theme", *toml_txn.THEME_ANIMS, "default", "off", "popin", "zoom", "slide", "fade"],
    "close": ["theme", *toml_txn.THEME_ANIMS, "default", "off", "fade", "slide", "popin", "zoom"],
}
BASE_MS = {"open": 220, "close": 210}
SHADER_MS = {"open": 340, "close": 280}
# the theme's own shaders keep their own easing, the timeline under them is linear
SHADER_EFFECTS = {
    "theme": {"open": "theme_win_in", "close": "theme_win_out"},
    **{name: {"open": f"{name}_win_in", "close": f"{name}_win_out"} for name in toml_txn.THEME_ANIMS},
}


def shader_file(preset: str, kind: str) -> str:
    role = "win_in" if kind == "open" else "win_out"
    name = f"theme_{role}" if preset == "theme" else toml_txn.THEME_ANIMS[preset][role]
    return f"shaders/{name}/shader.glsl"


def clamp_speed(speed: float) -> float:
    return max(0.25, min(4.0, float(speed)))


def read_state() -> dict:
    data = tomllib.loads(TARGET.read_text(encoding="utf-8")) if TARGET.exists() else {}
    anim = data.get("animation") or {}
    out: dict[str, object] = {"presets": PRESETS}
    for kind, key in (("open", "windows_in"), ("close", "windows_out")):
        sec = anim.get(key) or {}
        if sec.get("enabled") is False:
            out[kind] = {"preset": "off", "speed": 1.0, "ms": 0}
        elif name := next((p for p, e in SHADER_EFFECTS.items() if e[kind] == sec.get("effect")), ""):
            ms = int(sec.get("duration_ms", SHADER_MS[kind]))
            speed = round(SHADER_MS[kind] / max(1, ms), 2)
            # written before the themes had their own: a curve of its own under the old shaders
            out[kind] = {"preset": name, "speed": speed, "ms": ms, "stale": sec.get("curve") != "linear"}
        else:
            style = str(sec.get("style", "default"))
            if style not in PRESETS[kind]:
                style = "default"
            ms = int(sec.get("duration_ms", BASE_MS[kind]))
            speed = round(BASE_MS[kind] / max(1, ms), 2)
            out[kind] = {"preset": style, "speed": speed, "ms": ms}
    return out


def set_anim(kind: str, preset: str, speed: float = 1.0) -> str:
    if kind not in SECTIONS:
        raise ValueError(f"unknown kind: {kind}")
    sp = clamp_speed(speed)
    if preset == "off":
        updates: dict[str, object] = {"enabled": False, "effect": None}
    elif preset in SHADER_EFFECTS:
        ms = max(80, round(SHADER_MS[kind] / sp))
        updates = {"enabled": True, "style": "fade", "effect": SHADER_EFFECTS[preset][kind], "curve": "linear", "duration_ms": ms}
    else:
        style = preset if preset in ("popin", "zoom", "slide", "fade") else ("popin" if kind == "open" else "fade")
        curve = "ease-out-cubic" if kind == "open" else "ease-out-quad"
        ms = max(40, round(BASE_MS[kind] / sp))
        updates = {"enabled": True, "style": style, "effect": None, "curve": curve, "duration_ms": ms}
    text = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""
    updated = text
    if preset in SHADER_EFFECTS:
        eff_name = SHADER_EFFECTS[preset][kind]
        updated = toml_txn.upsert_section_keys(
            updated,
            f"effects.preset.{eff_name}",
            {"kind": "animation", "shader": shader_file(preset, kind), "palette": True},
        )
    updated = toml_txn.upsert_section_keys(updated, SECTIONS[kind], updates)
    if updated == text:
        return "Unchanged"
    res = toml_txn.apply_config(TARGET, updated)
    if not res.get("ok"):
        raise RuntimeError(res.get("error", "umbriel config validate failed"))
    return "Saved · " + str(res.get("backup", ""))


def main(argv: list[str]) -> int:
    if not argv:
        print(json.dumps(read_state(), ensure_ascii=False))
        return 0
    if argv[0] == "recolor":
        print("Unchanged")
        return 0
    kind = argv[0]
    preset = argv[1] if len(argv) > 1 else "default"
    speed = float(argv[2]) if len(argv) > 2 else 1.0
    print(set_anim(kind, preset, speed))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
