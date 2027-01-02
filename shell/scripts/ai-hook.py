#!/usr/bin/env python3
"""Claude Code and Codex call this (ai-hooks.py adds it): «wait», it asks the user something; «go», it went on.

Only an empty file named after the session is kept, for ai-agents.py. It never answers, so the
agent asks its question as always, and it never fails the agent."""
import json
import os
import re
import sys
from pathlib import Path

try:
    agent, what = sys.argv[1:3]
    session = json.load(sys.stdin)["session_id"]
    if re.fullmatch(r"[A-Za-z0-9-]{1,80}", session) and agent in ("claude", "codex"):
        note = Path(os.environ["XDG_RUNTIME_DIR"]) / "mephistoos/agents" / f"{agent}-{session}"
        if what == "wait":
            note.parent.mkdir(parents=True, exist_ok=True)
            note.touch()
        else:
            note.unlink(missing_ok=True)
except Exception:
    pass
