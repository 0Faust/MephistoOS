#!/usr/bin/env python3
"""«Waiting for you» exactly: adds ai-hook.py to the settings of Claude Code or Codex, or takes it out.

  ai-hooks.py install|remove claude|codex

Everything else in the file stays. A copy goes to the state folder's backups first. A file that is
not as expected is left alone (exit 1). Codex asks the user to trust new hooks: /hooks there."""
import json
import os
import shlex
import shutil
import sys
import time
from pathlib import Path

FILES = {"claude": ".claude/settings.json", "codex": ".codex/hooks.json"}
HOOK = Path(__file__).resolve().parent / "ai-hook.py"
EVENTS = {"PermissionRequest": "wait", "PostToolUse": "go", "UserPromptSubmit": "go", "Stop": "go"}


def without(data):
    """the settings with our lines taken out, and the places that they alone had filled"""
    hooks = data.get("hooks")
    if hooks is None:
        return data
    if not isinstance(hooks, dict):
        raise ValueError("hooks: not as expected")
    for event in list(hooks):
        groups, ours = [], False
        for g in hooks[event]:
            keep = [h for h in g.get("hooks", []) if HOOK.name not in h.get("command", "")]
            if len(keep) == len(g.get("hooks", [])):
                groups.append(g)
                continue
            ours = True
            if keep:
                groups.append({**g, "hooks": keep})
        if groups or not ours:
            hooks[event] = groups
        else:
            del hooks[event]
    if not hooks:
        del data["hooks"]
    return data


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("install", "remove") or sys.argv[2] not in FILES:
        sys.exit(__doc__)
    what, agent = sys.argv[1:]
    file = (Path.home() / FILES[agent]).resolve()       # a link into someone's dotfiles stays a link
    try:
        before = file.read_text(encoding="utf-8") if file.exists() else ""
        data = json.loads(before or "{}")
        data = without(data)
        if what == "install":
            hooks = data.setdefault("hooks", {})
            for event, word in EVENTS.items():
                hooks.setdefault(event, []).append({"hooks": [{"type": "command", "command": f"python3 -I {shlex.quote(str(HOOK))} {agent} {word}", "timeout": 5}]})
    except (OSError, ValueError, AttributeError, TypeError) as e:
        sys.exit(f"{file}: {e}")
    if before:
        state = Path(os.environ.get("MEPHISTO_STATE_DIR") or Path.home() / ".local/state/mephistoos")
        copy = state / "backups" / f"{time.strftime('%Y%m%d-%H%M%S')}-{agent}-hooks-{time.time_ns() % 10**6}"
        copy.mkdir(parents=True)
        shutil.copy2(file, copy / file.name)
    file.parent.mkdir(parents=True, exist_ok=True)
    new = file.with_name(file.name + ".mephistoos-new")
    new.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    if before:
        shutil.copymode(file, new)
    new.replace(file)


if __name__ == "__main__":
    main()
