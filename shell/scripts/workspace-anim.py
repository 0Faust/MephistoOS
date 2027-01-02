#!/usr/bin/env python3
"""Read or set Umbriel workspace-switch animation ([animation.workspaces]) in umbriel-desktop.toml.

  workspace-anim.py                          -> {"preset", "routed", "slowdown", "speed", "ms"}
  workspace-anim.py <preset> [--route|--native] [--speed X]
"""
from __future__ import annotations

import argparse
import json
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

TARGET = toml_txn.desktop_toml_path()
PRESETS = {
    "soft": (380, "ease-out-cubic"),
    "dash": (460, "ease-out-quint"),
    "snap": (170, "ease-out-expo"),
    "spring": (320, "spring"),
    "instant": None,
}
# the themes' own shaders (reveal): they keep their own easing, the timeline is linear
SHADER_MS = 460
SHADERS = {
    "theme": "theme_ws",
    **{("burn" if name == "mephisto" else name): roles["ws"] for name, roles in toml_txn.THEME_ANIMS.items()},
}


def clamp_speed(speed: float) -> float:
    return max(0.25, min(4.0, float(speed)))


def read_state() -> dict:
    data = tomllib.loads(TARGET.read_text(encoding="utf-8")) if TARGET.exists() else {}
    ws = ((data.get("animation") or {}).get("workspaces")) or {}
    if ws.get("enabled") is False:
        return {"preset": "instant", "routed": False, "slowdown": 1.0, "speed": 1.0, "ms": 0}
    ms = int(ws.get("duration_ms", 380))
    curve = str(ws.get("curve", "ease-out-cubic"))
    style = str(ws.get("style", "slide"))
    effect = str(ws.get("effect", ""))
    for name, wanted in SHADERS.items():
        if style == "reveal" and effect == wanted:
            return {"preset": name, "routed": False, "slowdown": 1.0, "speed": round(SHADER_MS / max(1, ms), 2), "ms": ms, "old": curve != "linear"}
    preset = "custom"
    speed = 1.0
    for name, spec in PRESETS.items():
        if spec is None:
            continue
        if curve == spec[1]:
            preset = name
            speed = round(spec[0] / max(1, ms), 2)
            break
    return {"preset": preset, "routed": False, "slowdown": 1.0, "speed": speed, "ms": ms}


def apply_preset(preset: str, speed: float) -> str:
    if preset not in PRESETS and preset not in SHADERS:
        raise ValueError(f"unknown preset: {preset}")
    spec = PRESETS.get(preset)
    if preset in SHADERS:
        ms = max(160, min(1840, round(SHADER_MS / clamp_speed(speed))))
        updates: dict[str, object] = {"enabled": True, "style": "reveal", "effect": SHADERS[preset], "duration_ms": ms, "curve": "linear"}
    elif spec is None:
        updates = {"enabled": False, "style": "slide", "effect": None}
    elif spec[1] == "spring":
        updates = {"enabled": True, "style": "slide", "effect": None, "curve": "spring", "duration_ms": None}
    else:
        ms = max(40, round(spec[0] / clamp_speed(speed)))
        updates = {"enabled": True, "style": "slide", "effect": None, "duration_ms": ms, "curve": spec[1]}
    text = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""
    updated = text
    if preset in SHADERS:
        effect = SHADERS[preset]
        updated = toml_txn.upsert_section_keys(
            updated,
            f"effects.preset.{effect}",
            {"kind": "animation", "shader": f"shaders/{effect}/shader.glsl", "palette": True},
        )
    updated = toml_txn.upsert_section_keys(updated, "animation.workspaces", updates)
    if updated == text:
        return "Unchanged"
    res = toml_txn.apply_config(TARGET, updated)
    if not res.get("ok"):
        raise RuntimeError(res.get("error", "umbriel config validate failed"))
    return "Saved · " + str(res.get("backup", ""))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("preset", nargs="?")
    parser.add_argument("--route", action="store_true")
    parser.add_argument("--native", action="store_true")
    parser.add_argument("--speed", type=float, default=1.0)
    args = parser.parse_args()
    if args.preset is None:
        print(json.dumps(read_state(), ensure_ascii=False))
        return 0
    print(apply_preset(args.preset, args.speed))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
