#!/usr/bin/env python3
"""Read or update Umbriel [appearance.blur] settings in umbriel-desktop.toml transactionally."""
from __future__ import annotations

import argparse
import json
import math
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

TARGET = REPO / "session" / "umbriel-desktop.toml"
DEFAULTS = {"passes": 3, "offset": 3.0, "noise": 0.018, "saturation": 1.0}
LIMITS = {"passes": (0, 8), "offset": (0.5, 10.0), "noise": (0.0, 1.0), "saturation": (0.0, 2.0)}


def read(path: Path) -> dict:
    data = tomllib.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    blur = (data.get("appearance") or {}).get("blur") or {}
    radius = float(blur.get("radius", DEFAULTS["offset"] * 3.0))
    return {
        "passes": int(blur.get("passes", DEFAULTS["passes"])),
        "offset": round(max(0.5, min(10.0, radius / 3.0)), 2),
        "noise": float(blur.get("noise", DEFAULTS["noise"])),
        "saturation": float(blur.get("saturation", DEFAULTS["saturation"])),
    }


def save(path: Path, changes: dict) -> str:
    if not changes or set(changes) - DEFAULTS.keys():
        raise ValueError("Unknown or empty blur preference")
    updates: dict[str, object] = {}
    for key, raw in changes.items():
        val = float(raw)
        lo, hi = LIMITS[key]
        if not math.isfinite(val) or not lo <= val <= hi:
            raise ValueError(f"Blur value out of range: {key}")
        if key == "passes":
            if val != int(val):
                raise ValueError("Passes must be an integer")
            updates["passes"] = int(val)
        elif key == "offset":
            updates["radius"] = max(0, min(100, int(round(val * 3.0))))
        else:
            updates[key] = round(val, 4)

    text = path.read_text(encoding="utf-8") if path.exists() else ""
    updated = toml_txn.upsert_section_keys(text, "appearance.blur", updates)
    if updated == text:
        return "Unchanged"
    res = toml_txn.apply_config(path, updated)
    if not res.get("ok"):
        raise ValueError(res.get("error", "umbriel config validate failed"))
    return "Saved · " + str(res.get("backup", ""))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("changes", nargs="?")
    parser.add_argument("--config", type=Path, default=TARGET)
    parser.add_argument("--backup-root", type=Path, default=None)
    args = parser.parse_args()
    target = args.config if args.config.suffix == ".toml" else TARGET
    if args.changes is None:
        print(json.dumps(read(target)))
    else:
        print(save(target, json.loads(args.changes)))


if __name__ == "__main__":
    main()
