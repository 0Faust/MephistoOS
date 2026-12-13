#!/usr/bin/env bash
# MephistoOS region screenshot helper (grim + slurp + capture_save.py, no niri dependency).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CACHE_DIR="${MEPHISTO_CACHE_DIR:-$HOME/.cache/mephistoos}"
mkdir -p "$CACHE_DIR"
TMP_SHOT="$CACHE_DIR/region-$(date +%s%N).png"

GEOM="$(slurp -b '#17141f88' -c '#fb407fff' -w 2 2>/dev/null)" || exit 0
[[ -n "$GEOM" ]] || exit 0

grim -g "$GEOM" "$TMP_SHOT"
python3 "$SCRIPT_DIR/capture_save.py" save "$TMP_SHOT" >/dev/null
rm -f "$TMP_SHOT"
