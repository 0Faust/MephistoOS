# Mosaic's widgets as stained glass: plan

> Executed inline (superpowers:executing-plans). Spec: `docs/superpowers/specs/2027-01-02-mosaic-widgets-design.md`.

**Goal:** the desktop widgets of Mosaic become one glass of coloured panes, in the wallpaper's colours.
**Architecture:** `scripts/wallpaper-color.py --panes` → `services/MosaicGlass.qml` → `config/Panes.js` (colours, treemap) → `modules/desktop/mosaic/{Pane,PaneSheet,MosaicPlate}.qml` → one view per widget.

## Global constraints
- Only under `Theme.mosaic`; the other four themes' pictures stay the same.
- Text on any pane at least 4.5:1, its dim text too. Nothing animates at rest.
- The input copy over its face paints no fills (`overFace`).

## Tasks
1. Colours: `--panes` [main, second, third] (+ tests: near-black with a small red light, two-tone, grey, white); `Panes.js colours()` (+ contrast tests over black and white).
2. Glass: service, blurred still per screen, pane, sheet, plate with the name tab and the light in the seams; frame kind `glass`.
3. System (cores, no graphics card), clock (hours, next event), disks.
4. `scripts/disk-kinds.py` (+ tests) and its daily run: on mains, no game, resumable; treemap in `Panes.js` (+ tests).
5. Music with the last song (+ tests), note, picture, frame for Discord, chat race and plugins.
6. Settings: bright / calm; widget menu: count now, forget the last song. CHANGELOG, gate, live check.

## Review focus
- A wallpaper that changes while widgets are on show; a live wallpaper (no blurred copy).
- No graphics card, no weather, no events, no battery: neighbours take the place.
- More than 32 cores; a disk folder that can't be read; a symlink loop.
- A widget zoomed 70–130 %; a saved frame of its own.
- The last song's cover file is gone.
