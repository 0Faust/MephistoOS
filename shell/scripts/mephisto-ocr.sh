#!/usr/bin/env bash
# Zero-overhead screen OCR (rus+eng) -> Wayland clipboard.
# Triggered on-demand via Mod+Shift+O or Launcher ("ocr").
set -uo pipefail

for cmd in slurp grim tesseract wl-copy; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    command -v notify-send >/dev/null 2>&1 && notify-send -a "MephistoOS OCR" "OCR" "Missing dependency: ${cmd}"
    exit 1
  fi
done

region="$(slurp -b 18121e66 -c e2b25cff -w 2 2>/dev/null || true)"
[[ -n "$region" ]] || exit 0

langs="eng"
if grep -qx "rus" < <(tesseract --list-langs 2>/dev/null); then
  langs="rus+eng"
fi

text="$(grim -g "$region" - 2>/dev/null | tesseract stdin stdout -l "$langs" --psm 6 2>/dev/null || true)"
# Trim leading/trailing blank lines and spaces
text="$(printf '%s' "$text" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"

if [[ -z "$text" ]]; then
  command -v notify-send >/dev/null 2>&1 && notify-send -a "MephistoOS OCR" "OCR" "Текст на области не найден"
  exit 0
fi

printf '%s' "$text" | wl-copy
preview="$(printf '%s' "$text" | tr '\n' ' ' | cut -c1-120)"
command -v notify-send >/dev/null 2>&1 && notify-send -a "MephistoOS OCR" "Скопировано в буфер" "$preview"
