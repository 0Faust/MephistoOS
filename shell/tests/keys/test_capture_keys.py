#!/usr/bin/env python3
"""Static check: screenshot keys in the MephistoOS Umbriel key template.

Print and Mod+Shift+S must start the shell capture overlay (ipc call mephistoos
capture); Mod+Shift+T must not be bound.
"""
from __future__ import annotations

import sys
from pathlib import Path

BINDS = ("Print", "Mod+Shift+S")
FORBIDDEN = "Mod+Shift+T"


def parse_keybinds(text: str) -> dict[str, str]:
    out: dict[str, str] = {}
    in_section = False
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("["):
            in_section = stripped == "[keybinds]"
            continue
        if not in_section or not stripped or stripped.startswith("#"):
            continue
        if stripped.startswith('"'):
            key, sep, rest = stripped[1:].partition('" = ')
            if sep:
                out[key] = rest.strip()
    return out


def main() -> int:
    shell = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else Path(__file__).resolve().parents[2]
    template = shell.parent / "session" / "umbriel-desktop.toml"
    if not template.is_file():
        print(f"  ✕ Key template not found: {template}")
        return 1
    binds = parse_keybinds(template.read_text(encoding="utf-8"))
    bad = False
    for key in BINDS:
        action = binds.get(key, "")
        if "mephistoos" in action and "capture" in action:
            continue
        print(f"  ✕ {key} does not start MephistoOS capture in {template.name}")
        bad = True
    if FORBIDDEN in binds:
        print(f"  ✕ {FORBIDDEN} must not be bound in {template.name}")
        bad = True
    if bad:
        return 1
    print("  ✓ screenshot keys in the key template")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
