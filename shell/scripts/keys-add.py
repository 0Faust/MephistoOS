#!/usr/bin/env python3
"""Keys the shell got since the user's umbriel-desktop.toml was made (it is copied from the
template once): each is added one time, where it is free; keys of what was removed go the same way.

    keys-add.py             before the compositor starts (the session)
    keys-add.py --reload    in a running session (`mephisto restart`)

What was offered is remembered in the state folder (keys-added.json), so a key the user removes
or changes stays that way. Writing goes through adapter/toml_txn.py: checked, with a backup.
"""
from __future__ import annotations

import json
import os
import sys
import tomllib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import keybinds  # noqa: E402

TEMPLATE = keybinds.REPO / "session/umbriel-desktop.toml"
DONE = Path(os.environ.get("MEPHISTO_STATE_DIR") or Path.home() / ".local/state/mephistoos") / "keys-added.json"
NEW = ["Mod+Ctrl+A", "Mod+Ctrl+P", "Mod+P", "XF86Display", "Mod+Ctrl+X", "Mod+Ctrl+Shift+X", "Mod+G", "Mod+Shift+G"]
# keys whose action changed: only where the old one still stands
# (Mod+Period is what Mod+/ is on the Russian layout; Mod+] still does what it did)
# keys of what left the shell: taken out while they still call it
GONE = {"Mod+Ctrl+D": "ipc call mephistoos themestudio"}
CHANGED = {"Mod+W": "column-toggle-tabbed", "Mod+Period": "window-consume-or-expel-right"}


def main() -> int:
    try:
        done = json.loads(DONE.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        done = []
    todo = [k for k in (*NEW, *CHANGED, *(f"-{k}" for k in GONE)) if k not in done]
    if not todo:
        return 0
    ours = {k: v["action"] for k, v in tomllib.loads(TEMPLATE.read_text(encoding="utf-8"))["keybinds"].items() if isinstance(v, dict)}
    text = keybinds.TARGET.read_text(encoding="utf-8")
    there = {keybinds.norm_key(b["key"]): b for b in keybinds.parse(text)[2]}
    ops = []
    for key in todo:
        bind = there.get(keybinds.norm_key(key))
        if key.startswith("-"):
            bind = there.get(keybinds.norm_key(key[1:]))
            if bind and GONE[key[1:]] in bind["action"]:
                ops.append({"op": "delete", "id": bind["id"]})
        elif key in CHANGED:
            if bind and bind["action"] == CHANGED[key]:
                ops.append({"op": "set", "id": bind["id"], "action": ours[key]})
        elif not bind:
            ops.append({"op": "add", "key": key, "action": ours[key]})
    if ops:
        result = keybinds.toml_txn.apply_config(keybinds.TARGET, keybinds.apply_ops(text, ops), reload="--reload" in sys.argv)
        if not result.get("ok"):
            print("keys-add:", result.get("error"), file=sys.stderr)
            return 1
    DONE.parent.mkdir(parents=True, exist_ok=True)
    DONE.write_text(json.dumps(done + todo), encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
