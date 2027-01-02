#!/usr/bin/env python3
"""Copy a live AngelOS profile into a target HOME (seed or nested session).

Only reads the source.  Secrets are never copied: plugin data blocks and any
file that contains a token-like string are skipped.  The settings file is
sanitized in place before it is written.  Pass --nested to also copy
niri/kitty/foot configs for the nested session.
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

SECRET = re.compile(r"(sk-[A-Za-z0-9_-]{16,}|ghp_[A-Za-z0-9]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|\bBearer\s+[A-Za-z0-9._-]{16,})")
KEEP_SETTINGS = ("settingsUi", "serpSkin", "appearance", "wallpaper", "bar", "workspaces",
                 "desktop", "island", "sfx", "boot", "y2k", "plugins", "lock", "idle",
                 "alttab", "sidebar", "network", "audio", "power", "peripherals",
                 "laptop", "gestures", "stream", "lens", "circle", "quickshare",
                 "quicklook", "halo", "decor", "windows", "menus", "keycast",
                 "notifications", "osd", "launcher", "voxtype", "capture",
                 "dotfiles", "system", "developer", "updates", "spell", "vault",
                 "discord", "wellbeing", "recovery", "setup", "lyrics", "cursor")


def has_secret(text: str) -> bool:
    return bool(SECRET.search(text))


def sanitize(value):
    if isinstance(value, dict):
        out = {}
        for key, item in value.items():
            low = key.lower()
            if low in ("token", "apikey", "api_key", "secret", "password"):
                continue
            # `key` is usually a shortcut ("Mod+Return"), but can hold an API key.
            if low == "key" and isinstance(item, str):
                if len(item) >= 16 and not any(c.isspace() for c in item) and "+" not in item:
                    continue
            out[key] = sanitize(item)
        return out
    if isinstance(value, list):
        return [sanitize(item) for item in value]
    if isinstance(value, str) and has_secret(value):
        return ""
    return value


def copy_file(src: Path, dst: Path) -> bool:
    try:
        raw = src.read_bytes()
    except OSError:
        return False
    text = None
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        pass
    if text is not None and has_secret(text):
        print(f"skip secret file: {src}", file=sys.stderr)
        return False
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(raw)
    return True


def main() -> int:
    args = [a for a in sys.argv[1:] if a != "--nested"]
    nested = len(args) != len(sys.argv) - 1
    if len(args) != 2:
        print("usage: copy_config.py [--nested] SOURCE_HOME DEST_HOME", file=sys.stderr)
        return 2
    source = Path(args[0]) / ".config" / "angelos"
    dest_root = Path(args[1])
    dest = dest_root / ".config" / "angelos"
    if not source.is_dir():
        print(f"no AngelOS profile at {source}", file=sys.stderr)
        return 1

    dest.mkdir(parents=True, exist_ok=True)

    settings = source / "settings.json"
    if settings.is_file():
        try:
            data = json.loads(settings.read_text(encoding="utf-8"))
        except ValueError:
            data = {}
        if isinstance(data, dict):
            plugins = data.get("plugins")
            if isinstance(plugins, dict):
                plugins = dict(plugins)
                plugins.pop("data", None)      # per-plugin data holds tokens
                plugins.pop("usage", None)
                plugins.pop("searchHistory", None)
                data["plugins"] = plugins
            data = {key: sanitize(value) for key, value in data.items() if key in KEEP_SETTINGS}
            # Fallback any removed skin/style to classic / angelos.
            if isinstance(data.get("settingsUi"), dict):
                data["settingsUi"] = dict(data["settingsUi"])
                if data["settingsUi"].get("skin") not in ("classic", "relic", "mephisto", "serp", "mosaic"):
                    data["settingsUi"]["skin"] = "classic"
            # The nested copy keeps the bar visible so a screenshot can be compared.
            if isinstance(data.get("bar"), dict):
                data["bar"] = dict(data["bar"])
                data["bar"]["autoHide"] = False
                if data["bar"].get("startStyle") == "tiles":
                    data["bar"]["startStyle"] = "classic"
            if isinstance(data.get("bar"), dict):
                if data["bar"].get("startLabel") in ("angelOS", "AngelOS"):
                    data["bar"]["startLabel"] = "MephistoOS"
            if isinstance(data.get("alttab"), dict):
                data["alttab"] = dict(data["alttab"])
                if data["alttab"].get("style") not in ("angelos", "niri"):
                    data["alttab"]["style"] = "angelos"
            # The nested output is WL-1 or HEADLESS-1, not eDP-1: show the Halo everywhere.
            if isinstance(data.get("halo"), dict):
                data["halo"] = dict(data["halo"])
                data["halo"]["screens"] = []
        (dest / "settings.json").write_text(
            json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    for name in ("save.json", "active", "dotfiles-source"):
        copy_file(source / name, dest / name)

    plugins_src = source / "plugins"
    if plugins_src.is_dir():
        for path in plugins_src.rglob("*"):
            if not path.is_file() or path.name.endswith(".lock"):
                continue
            copy_file(path, dest / "plugins" / path.relative_to(plugins_src))

    state_src = Path(args[0]) / ".local" / "state" / "angelos"
    if state_src.is_dir():
        for path in state_src.iterdir():
            if not path.is_file() or path.name in ("backups", "clipboard.json"):
                continue
            copy_file(path, dest_root / ".local" / "state" / "angelos" / path.name)

    # Reuse the last weather answer so the clock shows weather offline.
    weather_cache = Path(args[0]) / ".cache" / "angelos" / "weather.json"
    if weather_cache.is_file():
        copy_file(weather_cache, dest_root / ".cache" / "angelos" / "weather.json")

    # Keybinds (Settings → Shortcuts) and the terminal theme come from the live
    # profile.  These are plain config files; secrets are still filtered.
    if nested:
        for name in ("niri", "kitty", "foot"):
            src_dir = Path(args[0]) / ".config" / name
            if src_dir.is_dir():
                for path in src_dir.rglob("*"):
                    if not path.is_file():
                        continue
                    copy_file(path, dest_root / ".config" / name / path.relative_to(src_dir))

    fonts_src = Path(args[0]) / ".local" / "share" / "fonts"
    if fonts_src.is_dir():
        for path in fonts_src.rglob("*"):
            if not path.is_file():
                continue
            copy_file(path, dest_root / ".local" / "share" / "fonts" / path.relative_to(fonts_src))

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
