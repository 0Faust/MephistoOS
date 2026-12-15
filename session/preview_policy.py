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
        data = json.loads(path.read_text())
    except (OSError, ValueError):
        return set()
    ids = data.get("shown") if isinstance(data, dict) else None
    if not isinstance(ids, list):
        return set()
    return {str(x) for x in ids if isinstance(x, str) and x}


def private_apps(profile: Path, include_probe: bool = True) -> list[str]:
    # Same initial list as AngelOS services/Privacy.qml.
    defaults = ["org.telegram.desktop", "io.github.snowyfluffy.freshgram",
                "Bitwarden", "helium", "discord"]
    if profile.exists():
        try:
            raw = json.loads(profile.read_text())
        except (OSError, ValueError):
            raw = None
        apps = raw.get("apps") if isinstance(raw, dict) else None
        if isinstance(apps, list):
            defaults = [app["id"] for app in apps
                        if isinstance(app, dict) and isinstance(app.get("id"), str)
                        and app["id"] and app.get("on", True) is not False]
    shown = shown_apps()
    defaults = [app for app in defaults if app not in shown]
    if include_probe:
        defaults = defaults + ["mephisto-probe-private"]
    return sorted(set(defaults))


def materialize_shaders(rules: str, template_dir: Path) -> str:
    """Resolve relative [effects.preset.*] shader paths against the template directory."""
    def resolve(match: re.Match[str]) -> str:
        indent, value = match.group(1), match.group(2)
        path = Path(value)
        if not path.is_absolute():
            value = str((template_dir / path).resolve())
        return f"{indent}shader = {json.dumps(value, ensure_ascii=False)}"

    return re.sub(r'^(\s*)shader\s*=\s*"([^"]+)"', resolve, rules, flags=re.MULTILINE)


if __name__ == "__main__":
    args = sys.argv[1:]
    when_enabled = "--when-enabled" in args
    args = [a for a in args if a != "--when-enabled"]
    profile, template, destination = map(Path, args[:3])
    rules = materialize_shaders(template.read_text(), template.parent)
    if when_enabled and not privacy_enabled(profile):
        apps = []
    else:
        apps = private_apps(profile, include_probe=not when_enabled)
        for app in apps:
            pattern = json.dumps("^" + re.escape(app) + "$", ensure_ascii=False)
            rules += f"\n[[window_rule]]\nmatch.app_id = {pattern}\nblock_capture = true\n"
    destination.write_text(rules)
    print(json.dumps(apps, ensure_ascii=False))
