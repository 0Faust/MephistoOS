#!/usr/bin/env python3
"""MephistoOS game / eco / motion mode helper for Umbriel (replaces niri-game-mode).

Applies transactional [animation] and [appearance.blur] updates to umbriel-desktop.toml
based on:
  - $XDG_RUNTIME_DIR/mephistoos/esports  (esports power profile: animations off, blur off, performance)
  - $XDG_RUNTIME_DIR/mephistoos/eco      (eco mode: animations off, blur off)
  - $MEPHISTO_CONFIG_DIR/settings.json   (appearance.motion == "off": animations off)

Writes "game" or "" to $XDG_RUNTIME_DIR/mephistoos-game-mode/state so Shell.gaming stays in sync.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config" / "mephistoos"))
SETTINGS = CONFIG_DIR / "settings.json"
FLAG_DIR = RUNTIME / "mephistoos"
ECO_FLAG = FLAG_DIR / "eco"
ESPORTS_FLAG = FLAG_DIR / "esports"
GAME_FLAG = FLAG_DIR / "game"
PREV_PROFILE = FLAG_DIR / "prev_profile"
STATE_DIR = RUNTIME / "mephistoos-game-mode"
STATE_FILE = STATE_DIR / "state"
TARGET_TOML = REPO / "session" / "umbriel-desktop.toml"


def read_settings() -> dict:
    try:
        return json.loads(SETTINGS.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}


def write_state(gaming: bool) -> None:
    STATE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_suffix(".tmp")
    tmp.write_text("game\n" if gaming else "\n", encoding="utf-8")
    os.replace(tmp, STATE_FILE)


def main() -> int:
    cfg = read_settings()
    appearance = cfg.get("appearance") if isinstance(cfg.get("appearance"), dict) else {}
    motion_off = appearance.get("motion") == "off"
    want_blur = appearance.get("blur", True) is not False
    is_eco = ECO_FLAG.exists()
    is_esports = ESPORTS_FLAG.exists()
    is_game = GAME_FLAG.exists()
    is_gaming = is_esports or is_game

    anim_enabled = not (is_gaming or is_eco or motion_off)
    blur_enabled = False if (is_gaming or is_eco) else want_blur

    write_state(is_gaming)

    if is_gaming:
        if not PREV_PROFILE.exists():
            try:
                cur = subprocess.check_output(["powerprofilesctl", "get"], text=True, stderr=subprocess.DEVNULL).strip()
                if cur and cur != "performance":
                    FLAG_DIR.mkdir(parents=True, exist_ok=True)
                    PREV_PROFILE.write_text(cur + "\n", encoding="utf-8")
            except (OSError, subprocess.SubprocessError):
                pass
        subprocess.run(["powerprofilesctl", "set", "performance"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    elif PREV_PROFILE.exists() and not is_eco:
        try:
            prev = PREV_PROFILE.read_text(encoding="utf-8").strip()
            PREV_PROFILE.unlink(missing_ok=True)
            if prev in ("balanced", "power-saver", "performance"):
                subprocess.run(["powerprofilesctl", "set", prev], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            pass

    if not TARGET_TOML.exists():
        return 0

    original = TARGET_TOML.read_text(encoding="utf-8")
    updated = toml_txn.upsert_section_keys(original, "animation", {"enabled": anim_enabled})
    updated = toml_txn.upsert_section_keys(updated, "appearance.blur", {"enabled": blur_enabled})

    if updated == original:
        return 0

    res = toml_txn.apply_config(TARGET_TOML, updated)
    if not res.get("ok"):
        print(f"mephisto-game-mode: {res.get('error', 'failed')}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
