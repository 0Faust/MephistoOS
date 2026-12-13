"""Generate capture rules for Umbriel config.

By default (used by stage3 privacy tests) block_capture rules are always emitted.
With --when-enabled (used by live desktop sessions) block_capture rules are emitted
only while stream privacy mode is explicitly enabled, so browsers/apps stay visible
in normal screenshots.
"""
import json
import os
import re
import sys
from pathlib import Path


def privacy_enabled(profile: Path) -> bool:
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
    return (runtime / "mephistoos-privacy.on").exists()


def shown_apps() -> set[str]:
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
    path = runtime / "mephistoos" / "privacy-shown.json"
    if not path.exists():
        return set()
    try:
        ids = json.loads(path.read_text()).get("shown") or []
        return {str(x) for x in ids if isinstance(x, str) and x}
    except (OSError, ValueError):
        return set()


def private_apps(profile: Path, include_probe: bool = True) -> list[str]:
    # Same initial list as AngelOS services/Privacy.qml.
    defaults = ["org.telegram.desktop", "io.github.snowyfluffy.freshgram",
                "Bitwarden", "helium", "discord"]
    if profile.exists():
        try:
            apps = json.loads(profile.read_text()).get("apps") or []
            defaults = [app["id"] for app in apps if app.get("on", True)]
        except (OSError, ValueError):
            pass
    shown = shown_apps()
    defaults = [app for app in defaults if app not in shown]
    if include_probe:
        defaults = defaults + ["mephisto-probe-private"]
    return sorted(set(defaults))


if __name__ == "__main__":
    args = sys.argv[1:]
    when_enabled = "--when-enabled" in args
    args = [a for a in args if a != "--when-enabled"]
    profile, template, destination = map(Path, args[:3])
    rules = template.read_text()
    if when_enabled and not privacy_enabled(profile):
        apps = []
    else:
        apps = private_apps(profile, include_probe=not when_enabled)
        for app in apps:
            pattern = json.dumps("^" + re.escape(app) + "$", ensure_ascii=False)
            rules += f"\n[[window_rule]]\nmatch.app_id = {pattern}\nblock_capture = true\n"
    destination.write_text(rules)
    print(json.dumps(apps, ensure_ascii=False))
