# Игротека Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** all the user's games on one full-screen surface (Mod+Shift+G), a scene of its own in every theme, keyboard, mouse and gamepad.

**Architecture:** `shell/scripts/game-library.py list` reads Steam, Heroic, Faugus and Lutris when the window opens and prints one JSON. `services/GameLibrary.qml` joins it with the user's choices (`Config.gaming`), launches and watches for the window. `modules/gamelib/GameLibraryWindow.qml` holds the input, the search and the menu and loads one scene per theme. A daemon worker reads the gamepad.

**Spec:** `docs/superpowers/specs/2027-01-02-game-library-design.md`

## Global Constraints
- Foreign files are read only; a broken one drops its source, never the list. Network: only `*.epicgames.com` images, by Heroic's links.
- Five themes, ru+en through `I18n.t`, RightClickGuard, no `.exe` strings in QML/JS, no singleton cycles, umbriel IPC only through the adapter, TOML only through `adapter/toml_txn.py`.
- Nothing of it lives in memory while closed, save the home-button wait while a gamepad is connected.

## Review Focus
- The same title in two stores: two entries, each with its store.
- A store file half-written or of another shape: the other stores still show.
- No games at all, or a search with no match: a message, arrows don't throw.
- A game already running: «Играть» goes to its window.
- The gamepad unplugged while the library is open; a button held when it opens.

### Task 1: the list
`shell/scripts/game-library.py`, `shell/tests/test_game_library.py`. Produces `list` → `{"games": [{id, source, name, installed, minutes, twoWeeks, last, cover, hero, coverUrl, heroUrl, dir, store, run, steamId}], "frames": {app_id: {fps, low}}}`; `art` reads `[url, kind]` JSON lines from stdin and prints `{"url", "path"}`.
Tests: every store from samples; add-ons, tools, soundtracks left out; names and art of uninstalled Steam games; broken files; only Epic hosts are fetched.

### Task 2: the frames remembered
`game-stats.py` writes the run's average to `~/.local/state/mephistoos/game-frames.json` (`{app_id: [[time, fps, low], …20]}`) when closed, if it measured at least 10 s. The list gives the median.

### Task 3: the gamepad
`shell/scripts/pad-nav.py`, a daemon worker `padnav`: prints `left right up down ok back x y menu home` and `pad xbox|sony|nintendo|none`; `home` after the centre button is held 1 s; repeats a held direction; silent but for `home` until told `on`. Tests feed it events, one uses a virtual pad.

### Task 4: the window and what opens it
Service, window, IPC `games`, Mod+Shift+G (template, `keys-add.py`, `Keybinds.qml`), search row, Settings → Games group (home button, hidden games), menu, search, «add your own», launch screen.

### Task 5: the scenes
Mosaic, Serpantinum, Classic (with a day room), Relic, Mephisto, by the approved mockup.

### Task 6: repairs
One screen-time counter (Wellbeing's; the adapter's goes, its days are merged, the file put in archives). GameMode's group in the installer's step; the owner types the password once.

### Task 7: the check
Gate, live run on the owner's screen in five themes, a virtual pad, a real Steam start, memory after closing, CHANGELOG, README.
