# Live wallpapers, stage 1: implementation plan

> Executed natively in one session (superpowers:executing-plans). Steps use `- [ ]`.

**Goal:** live wallpapers (Steam Workshop, own videos) chosen in the shell's picker and back after every restart.
**Architecture:** a live wallpaper is stored as the path of its still, so the existing wallpaper code keeps and restores it. `live-engine.py` (child of the shell) runs the Frame Rust engine on the Background layer; the shell's own wallpaper window goes to Bottom, see-through once the engine is ready.
**Tech stack:** QML (Quickshell), Python 3 stdlib, `frame-tools` 3.9.0, ffmpeg.
**Spec:** `docs/superpowers/specs/2027-01-01-live-wallpapers-design.md`

## Global constraints
- No Frame Rust code or binaries in the repository; never call `run-*` with `--help` (it starts a wallpaper).
- Never write `~/.config/frame-rust`. Work in the `MephistoOS-live` worktree: the owner's shell runs from `MephistoOS`.
- Four themes, colours from Theme, `sourceSize` on every Image, ru + en texts.
- Every test compositor runs headless with its own XDG_RUNTIME_DIR.

## Measured before the plan (headless Umbriel 1.1.0)
- Two windows on Background: the later one covers. This is the bug the owner sees.
- Shell window on Bottom + engine on Background: right order however often either restarts.
- A window already covered by the engine does not apply a layer change: switch the layer first, start the engine after.
- A window moved to Bottom lands over `mephistoos-desktop`: map the desktop window again (30 ms) after the move.

## Decisions that refine the spec
- One wallpaper on every screen is always one process, paused only when every screen is covered (the engine
  itself pauses a single covered screen). Splitting by pause state would restart it at each fullscreen window.
- Videos need `FRAME_MPV_DLL` and `LD_LIBRARY_PATH` to the engine's `lib/`.

## Review focus
- Source gone (unsubscribed): the still stays, a plain message, no retry loop.
- The supervisor killed with SIGKILL: no engine is left.
- Garbage or huge `project.json`, title with odd characters: the list still loads.
- Volume dragged quickly: the engine is not restarted.
- Engine hangs without `ready`: counted as a failure after 20 s.

### Task 1: library (`shell/scripts/live_library.py`, `shell/tests/test_live_library.py`)
Produces: `engine_dir() -> Path|None`, `engine_env(dir) -> dict`, `read_project(dir) -> dict|None`, `library() -> list`,
`prepare(source, size, run) -> dict`; CLI `list`, `prepare SOURCE --size WxH`, `foreign`, `release`.
Item: `{id, title, type: scene|video|web, source, preview, playable, reason, still}`.
- [ ] failing tests: types, capital `Scene`, preset (with and without its base), broken file, video file id, still fallback to preview
- [ ] implement, pass, commit

### Task 2: supervisor (`shell/scripts/live-engine.py`, `shell/tests/test_live_engine.py`)
stdin line: `{"walls": {output: {"still": path, "paused": bool}}, "fps", "volume", "muted", "highPerf", "pauseMaximized", "pauseBattery", "retry"}`.
stdout lines: `{"event": "ready"|"failed"|"stopped", "outputs": [...], "still", "error"}`.
- [ ] failing tests with a fake engine: ready, crash → backoff 1/5/15 s → failed, switch, volume/pause without restart, two screens, parent death, stdin closed, missing source, hang
- [ ] implement, pass, commit

### Task 3: shell (`shell/services/LiveEngine.qml`, `WallpaperView.qml`, `Background.qml`, `SettingsSchema.qml`)
Produces: `LiveEngine.isLive(path)`, `readyOn(output)`, `mode`, `errorOn(output)`, `retry()`, `togglePause()`, `library`, `prepare(item, then)`.
- [ ] wire, qml checks, headless check: start, restart, crash, widgets and icons on top; commit

### Task 4: picker tab and settings (`shell/modules/wallpicker/LiveTab.qml`, `WallPickerWindow.qml`, `catalog/Wallpaper.qml`)
- [ ] tab, side panel, Frame Rust handover prompt, settings group, screenshots in four themes; commit

### Task 5: verification
- [ ] every wallpaper of the owner: still and `ready`; CPU playing and paused; menu frame times with and without; full test suite; CHANGELOG, README
