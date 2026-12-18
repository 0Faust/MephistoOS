#!/usr/bin/env python3
"""Inspect Umbriel HDR/VRR output capabilities and measure MephistoOS shell startup time.

Usage:
  python3 ~/MephistoOS/probes/mephisto_perf.py
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys


def default_umbriel() -> Path:
    configured = os.environ.get("MEPHISTO_UMBRIEL")
    if configured:
        return Path(configured)
    installed = shutil.which("umbriel")
    if installed:
        return Path(installed)
    current = Path.home() / "umbriel-current/build/umbriel"
    if current.is_file() and os.access(current, os.X_OK):
        return current
    return Path.home() / "umbriel-ae24886b/build/umbriel"


UMBRIEL = default_umbriel()
_LOCAL_LIB = Path.home() / "mephisto-build-deps/wlroots020/usr/lib"
_USES_LOCAL_BUILD = str(UMBRIEL).startswith(str(Path.home() / "umbriel-")) and "/build/umbriel" in str(UMBRIEL)
UMBRIEL_LIB = Path(os.environ["MEPHISTO_UMBRIEL_LIB"]) if os.environ.get("MEPHISTO_UMBRIEL_LIB") else (_LOCAL_LIB if _USES_LOCAL_BUILD else None)


def umbriel_env() -> dict[str, str]:
    env = os.environ.copy()
    if UMBRIEL_LIB and UMBRIEL_LIB.is_dir():
        prev = env.get("LD_LIBRARY_PATH", "")
        env["LD_LIBRARY_PATH"] = f"{UMBRIEL_LIB}:{prev}" if prev else str(UMBRIEL_LIB)
    return env


def main() -> int:
    try:
        raw = sp.check_output([str(UMBRIEL), "outputs", "--json"], env=umbriel_env(), text=True, timeout=5)
        outputs = json.loads(raw)
    except Exception as err:
        print(f"Не удалось опросить Umbriel outputs: {err}", file=sys.stderr)
        return 1

    print("=== Выходы Umbriel (HDR / VRR / режимы) ===")
    for o in outputs:
        name = o.get("name", "?")
        vrr = o.get("vrr", o.get("adaptive_sync", "n/a"))
        hdr = o.get("hdr", "n/a")
        cur = next((m for m in (o.get("modes") or []) if m.get("current")), {})
        mode_str = f"{cur.get('width')}x{cur.get('height')}@{cur.get('refresh_mhz', 0)/1000:.2f}Hz" if cur else "?"
        print(f"  {name}: mode={mode_str}, scale={o.get('scale')}, vrr={vrr}, hdr={hdr}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
