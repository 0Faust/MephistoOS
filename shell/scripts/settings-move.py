#!/usr/bin/env python3
"""Settings from before the story was removed, put where the shell looks for them now.

The sounds, the boot screen and the sparkles shared a section ("y2k") with the angel and the
demon. Here they go to `sfx`, `boot` and `desktop` with the values they had; the story's own
settings are dropped. A copy stays next to the file: settings.json.before-story-removal (the
first one is never written over).

    settings-move.py      bin/mephisto and the session run it before the shell starts, a restore
                          of a backup right after it. Nothing to move: nothing is written.

A file that doesn't parse is left alone (config/JsonRescue puts that right); its last good copy
and the user's own presets are moved too.
"""
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from old_names import OLD  # noqa: E402

CONFIG = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or Path.home() / ".config/mephistoos")
COPY = "settings.json.before-story-removal"
# section now: {its key in "y2k": its key now}
MOVED = {
    "sfx": {k: k for k in ("sounds", "soundVolume", "soundOff", "soundTweaks", "soundPack", "clickButtons", "clickRelease",
                           "quietFullscreen", "quietHours", "quietFrom", "quietTo", "cuteSounds", "settingsMusic")},
    "boot": {"boot": "screen", "bootScreens": "screens"},
    "desktop": {"sparkles": "sparkles", "sparkleScreens": "sparkleScreens"},
}
# cursor sets that are not made any more, and the keys that went with them
GONE_CURSOR = re.compile(OLD["goneCursors"])
CURSOR_KEYS = ("hell", "hellPick", "hellByCircle", "beforeHell", "beforeHellSize")


def move(data):
    """the settings in place; True when something changed"""
    changed = False
    if "y2k" in data:
        old = data.pop("y2k")
        changed = True
        for section, keys in MOVED.items() if isinstance(old, dict) else ():
            there = data.get(section, {})
            if not isinstance(there, dict):
                continue
            found = {new: old[was] for was, new in keys.items() if was in old and new not in there}
            if found:
                data[section] = {**there, **found}
    if "game" in data:
        game = data.pop("game")
        changed = True
        look = data.get("appearance", {})
        # the game's "calm mode" became a motion setting of its own
        if isinstance(game, dict) and game.get("calm") is True and isinstance(look, dict) and look.get("motion", "full") == "full":
            data["appearance"] = {**look, "motion": "calm"}
    cursor = data.get("cursor")
    if isinstance(cursor, dict) and any(k in cursor for k in CURSOR_KEYS):
        changed = True
        if GONE_CURSOR.match(str(cursor.get("theme") or "")):
            cursor["theme"] = cursor.get("beforeHell") or ""
            if cursor["theme"] and cursor.get("beforeHellSize"):
                cursor["size"] = cursor["beforeHellSize"]
        for k in CURSOR_KEYS:
            cursor.pop(k, None)
    # what was saved under the shell's old name
    for key, names in OLD["settings"].items():
        section, name = key.split(".")
        there = data.get(section)
        if isinstance(there, dict) and isinstance(there.get(name), str) and there[name] in names:
            there[name] = names[there[name]]
            changed = True
    return changed


def move_presets(data):
    """the user's own presets: {"presets": [{"set": {"section.key": value}}]}"""
    names = {f"y2k.{was}": f"{section}.{new}" for section, keys in MOVED.items() for was, new in keys.items()}
    changed = False
    for preset in data.get("presets") or []:
        values = preset.get("set") if isinstance(preset, dict) else None
        if not isinstance(values, dict) or not any(k.startswith("y2k.") for k in values):
            continue
        changed = True
        preset["set"] = {names.get(k, k): v for k, v in values.items() if k in names or not k.startswith("y2k.")}
    return changed


def rewrite(path, change, copy=None):
    """a whole new file in place of the old one, or the old one untouched"""
    path = path.resolve()       # the settings may be a link into someone's dotfiles
    try:
        raw = path.read_bytes()
        data = json.loads(raw)
    except (OSError, ValueError):
        return False
    if not isinstance(data, dict) or not change(data):
        return False
    mode = path.stat().st_mode & 0o777
    if copy is not None and not copy.exists():
        save(copy, raw, mode)
    save(path, (json.dumps(data, ensure_ascii=False, indent=4) + "\n").encode(), mode)
    return True


def save(path, raw, mode):
    fresh = path.with_name(path.name + ".moving")
    fresh.unlink(missing_ok=True)
    with os.fdopen(os.open(fresh, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "wb") as f:
        f.write(raw)
    fresh.chmod(mode)
    fresh.replace(path)


def main():
    try:
        rewrite(CONFIG / "settings.json", move, CONFIG / COPY)
        rewrite(CONFIG / "settings.json.last-good", move)
        rewrite(CONFIG / "presets.json", move_presets)
    except OSError as e:
        print(f"settings-move: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
