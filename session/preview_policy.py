"""Generate capture rules for the private copy of the nested Umbriel config."""
import json
import re
import sys
from pathlib import Path


def private_apps(profile):
    # Same initial list as AngelOS services/Privacy.qml.
    defaults = ["org.telegram.desktop", "io.github.snowyfluffy.freshgram",
                "Bitwarden", "helium", "discord"]
    if profile.exists():
        apps = json.loads(profile.read_text())["apps"]
        defaults = [app["id"] for app in apps if app.get("on", True)]
    return sorted(set(defaults + ["mephisto-probe-private"]))


if __name__ == "__main__":
    profile, template, destination = map(Path, sys.argv[1:])
    apps = private_apps(profile)
    rules = template.read_text()
    for app in apps:
        pattern = json.dumps("^" + re.escape(app) + "$", ensure_ascii=False)
        rules += f"\n[[window_rule]]\nmatch.app_id = {pattern}\nblock_capture = true\n"
    destination.write_text(rules)
    print(json.dumps(apps, ensure_ascii=False))
