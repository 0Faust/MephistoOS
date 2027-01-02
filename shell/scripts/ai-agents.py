#!/usr/bin/env python3
"""What the AI agents on this machine are doing, for services/AiAgents.qml.

  ai-agents.py --watch 2    a line of JSON whenever something changed
  ai-agents.py              one look

Every agent keeps its own record; they are only read, and only the state, the times, the folder
and the title are taken from them, never the conversation:
  Claude Code   ~/.claude/sessions/<pid>.json
  Codex         ~/.codex/sessions/**/rollout-*.jsonl
  OpenCode      ~/.local/share/opencode/opencode.db
  Antigravity   ~/.gemini/antigravity/conversation_summaries.db
  freebuff      keeps nothing readable: only that it is open
«Waiting for you» comes from ai-hook.py, which ai-hooks.py adds when the user asks for it.
A record of an unknown shape gives the state "open", never a guess."""
from __future__ import annotations

import argparse
import json
import os
import signal
import sqlite3
import sys
import time
from contextlib import closing
from datetime import datetime
from pathlib import Path
from typing import NamedTuple
from urllib.parse import unquote, urlparse

NAMES = ("claude", "codex", "opencode", "antigravity", "freebuff")
SERVICES = {"app-server", "mcp-server", "mcp", "exec-server", "serve", "--type"}   # not someone's session
HOUR = 3600
OVER = ("done", "stopped", "error")
SETTINGS = {"claude": ".claude/settings.json", "codex": ".codex/hooks.json"}


class Proc(NamedTuple):
    pid: int
    comm: str
    cwd: str
    start: float            # seconds since 1970
    pids: list              # itself, its parent, … : one of them owns the window
    args: list
    kids: tuple = ()        # when its children started


TICK = os.sysconf("SC_CLK_TCK")


def _stat(pid):
    """(parent, start) of a process"""
    rest = Path(f"/proc/{pid}/stat").read_bytes().rsplit(b")", 1)[1].split()
    return int(rest[1]), _boot() + int(rest[19]) / TICK


def _boot(_kept=[]):
    if not _kept:
        _kept.append(next(int(x.split()[1]) for x in Path("/proc/stat").read_text().splitlines() if x.startswith("btime")))
    return _kept[0]


def processes():
    """{pid: Proc} of the agents alive now"""
    found = {}
    for entry in os.scandir("/proc"):
        if not entry.name.isdigit():
            continue
        try:
            with open(f"/proc/{entry.name}/comm") as f:
                comm = f.read().strip()
            if comm not in NAMES:
                continue
            pid = int(entry.name)
            parent, start = _stat(pid)
            chain = [pid]
            while parent > 1 and len(chain) < 20:
                chain.append(parent)
                parent = _stat(parent)[0]
            kids = []
            for kid in Path(f"/proc/{pid}/task/{pid}/children").read_text().split():
                try:
                    kids.append(_stat(kid)[1])
                except (OSError, ValueError, IndexError):
                    pass
            args = Path(f"/proc/{pid}/cmdline").read_bytes().decode(errors="replace").split("\0")
            found[pid] = Proc(pid, comm, os.readlink(f"/proc/{pid}/cwd"), start, chain, args, tuple(kids))
        except (OSError, ValueError, IndexError):
            continue        # gone meanwhile, or someone else's
    return found


def text(v):
    return v if isinstance(v, str) else ""


def number(v):
    return v if isinstance(v, (int, float)) and not isinstance(v, bool) else 0


def stamp(v):
    """ms of an ISO time; 0 when it is not one"""
    try:
        t = datetime.fromisoformat(text(v))
        return int(t.timestamp() * 1000)
    except (ValueError, OverflowError, OSError):
        return 0


def mtime(path):
    try:
        return path.stat().st_mtime
    except OSError:
        return 0


class Rollout:
    """a Codex log, read on from where the last look stopped"""

    def __init__(self, path):
        self.path, self.at = path, 0
        self.id, self.cwd, self.state, self.since, self.helper = path.stem, "", "open", 0, False

    def read(self):
        try:
            with open(self.path, "rb") as f:
                f.seek(self.at)
                for line in f:
                    if not line.endswith(b"\n"):
                        break       # still being written
                    self.at += len(line)
                    if b'"task_' in line or b'"turn_aborted"' in line or b'"session_meta"' in line:
                        self._line(line)
        except OSError:
            pass
        return self

    def _line(self, line):
        try:
            d = json.loads(line)
            kind, p = d["type"], d["payload"]
            if kind == "session_meta":
                if not self.cwd:
                    self.id, self.cwd = text(p.get("id")) or self.id, text(p.get("cwd"))
                    self.helper = isinstance(p.get("source"), dict)
            elif kind == "event_msg":
                state = {"task_started": "working", "task_complete": "done", "turn_aborted": "stopped"}.get(p.get("type"))
                if state:
                    self.state, self.since = state, stamp(d.get("timestamp"))
        except (ValueError, KeyError, TypeError, AttributeError):
            pass


class Watch:
    def __init__(self, home, notes, procs):
        self.home, self.notes, self.procs = Path(home), Path(notes), procs
        self.logs, self.rollouts, self.tables, self.hooked = {}, {}, {}, {}

    def look(self, now=None):
        now = now or time.time()
        procs = self.procs()
        # an agent started by the same agent is its helper
        alive = [p for p in procs.values() if not any(x in procs and procs[x].comm == p.comm for x in p.pids[1:])
                 and not any(a.split("=")[0] in SERVICES for a in p.args[1:3])]
        out = []
        for name in NAMES:
            mine = sorted((p for p in alive if p.comm == name), key=lambda p: p.start)
            if mine:
                out += getattr(self, name)(mine, now)
        return {"agents": [a for a in out if not (a["state"] in OVER and a["since"] and now - a["since"] / 1000 > HOUR)],
                "exact": {k: self._exact(k) for k in SETTINGS}}

    def _exact(self, agent):
        f = self.home / SETTINGS[agent]
        at = mtime(f)
        if self.hooked.get(agent, (None,))[0] != at:
            try:
                on = "ai-hook.py" in f.read_text(encoding="utf-8")
            except (OSError, ValueError):
                on = False
            self.hooked[agent] = (at, on)
        return {"on": self.hooked[agent][1], "file": str(f)}

    def _row(self, proc, now, key="", cwd="", title="", state="open", since=0, moved=0):
        cwd = (cwd or proc.cwd).rstrip("/")
        silent = now - moved if moved and state == "working" else 0
        return {"key": f"{proc.comm}:{key or proc.pid}", "agent": proc.comm, "project": "~" if cwd == str(self.home) else os.path.basename(cwd), "title": title,
                "state": state, "since": int(since or proc.start * 1000), "quiet": int(silent // 60) if silent >= 180 else 0, "pids": proc.pids}

    def _asked(self, proc, session, moved, now):
        """when ai-hook.py noted a question that still stands; 0 when there is none"""
        at = mtime(self.notes / f"{proc.comm}-{session}")
        if not at or moved > at + 3:
            return 0
        # said yes to a long command: it runs already, the log is silent until its end
        return 0 if any(k > at and now - k > 4 for k in proc.kids) else at

    # ---- each agent
    def claude(self, procs, now):
        out = []
        for p in procs:
            try:
                d = json.loads((self.home / f".claude/sessions/{p.pid}.json").read_text(encoding="utf-8"))
            except (OSError, ValueError):
                continue
            if not isinstance(d, dict) or (number(d.get("startedAt")) and p.start * 1000 > d["startedAt"] + 5000):
                continue        # left by an older process with the same number
            session = text(d.get("sessionId"))
            state = {"busy": "working", "idle": "done", "waiting": "waiting"}.get(text(d.get("status")), "open")
            if state == "done" and not number(d.get("promptedAt")):
                state = "open"  # nothing asked yet
            since, moved = number(d.get("statusUpdatedAt")), mtime(self._transcript(session)) if session else 0
            if state == "working":
                asked = self._asked(p, session, moved, now)
                if asked:
                    state, since = "waiting", asked * 1000
            out.append(self._row(p, now, session, text(d.get("cwd")), text(d.get("name")), state, since, moved and max(moved, since / 1000)))
        return out

    def _transcript(self, session):
        if session not in self.logs:
            found = next((self.home / ".claude/projects").glob(f"*/{session}.jsonl"), None) if session.replace("-", "").isalnum() else None
            if not found:
                return self.home / ".claude/none"
            self.logs[session] = found
        return self.logs[session]

    def codex(self, procs, now):
        recent = []
        for f in (self.home / ".codex/sessions").glob("*/*/*/rollout-*.jsonl"):
            at = mtime(f)
            if at >= procs[0].start - 2:
                r = self.rollouts.setdefault(f, Rollout(f)).read()
                if not r.helper:
                    recent.append((at, r))
        recent.sort(key=lambda x: -x[0])
        out = []
        for cwd in dict.fromkeys(p.cwd for p in procs):
            here = [p for p in procs if p.cwd == cwd]
            logs = [x for x in recent if x[1].cwd == cwd and x[0] >= here[0].start - 2][:len(here)]
            logs.sort(key=lambda x: x[1].path.name)     # the name holds the time it began
            for i, p in enumerate(here):
                if i >= len(logs):
                    out.append(self._row(p, now))
                    continue
                at, r = logs[i]
                state, since = r.state, r.since
                asked = self._asked(p, r.id, at, now) if state == "working" else 0
                if asked:
                    state, since = "waiting", asked * 1000
                out.append(self._row(p, now, r.id, cwd, "", state, since, at))
        return out

    def _rows(self, path, sql):
        """a question to another program's database; [] when it is not as we know it"""
        db = self.home / path
        seen = (mtime(db), mtime(db.with_name(db.name + "-wal")))
        if self.tables.get(path, (None,))[0] != seen:
            try:
                with closing(sqlite3.connect(f"{db.as_uri()}?mode=ro", uri=True, timeout=0.3)) as d:
                    self.tables[path] = (seen, d.execute(sql).fetchall())
            except sqlite3.OperationalError as e:
                if "locked" in str(e) or "busy" in str(e):
                    return self.tables.get(path, (None, []))[1]     # ask again next time
                self.tables[path] = (seen, [])
            except sqlite3.Error:
                self.tables[path] = (seen, [])
        return self.tables[path][1]

    def opencode(self, procs, now):
        rows = self._rows(".local/share/opencode/opencode.db",
                          "select id, directory, title, time_busy, time_idle, idle_outcome, time_updated from session_v2"
                          " where parent_id is null and time_archived is null order by time_updated desc limit 50")
        left = [r for r in rows if number(r[6]) >= procs[0].start * 1000]
        out = []
        for p in procs:
            r = next((r for r in left if text(r[1]).rstrip("/") == p.cwd and number(r[6]) >= p.start * 1000), None)
            if not r:
                out.append(self._row(p, now))
                continue
            left.remove(r)
            busy, idle = number(r[3]), number(r[4])
            if busy > idle:
                state, since = "working", busy
            else:
                state = {"succeeded": "done", "interrupted": "stopped", "aborted": "stopped", "failed": "error", "error": "error"}.get(r[5], "open")
                since = idle
            out.append(self._row(p, now, text(r[0]), text(r[1]), text(r[2]), state, since, number(r[6]) / 1000))
        return out

    def antigravity(self, procs, now):
        p = procs[0]
        rows = self._rows(".gemini/antigravity/conversation_summaries.db",
                          "select conversation_id, title, workspace_uris, status, not_fully_idle, last_modified_time, last_user_input_time from conversation_summaries"
                          " where parent_conversation_id = '' and not killed order by last_modified_time desc limit 20")
        out = []
        for cid, title, uris, status, unfinished, changed, asked in rows:
            changed = stamp(changed)
            if changed < p.start * 1000 or len(out) == 5:
                continue
            try:
                cwd = unquote(urlparse(json.loads(uris)[0]).path)
            except (ValueError, IndexError, TypeError, AttributeError, KeyError):
                cwd = "/"
            kind = text(status).removeprefix("CASCADE_RUN_STATUS_")
            state = "working" if unfinished or kind in ("RUNNING", "BUSY", "CANCELING") else "done" if kind == "IDLE" else "open"
            out.append(self._row(p, now, text(cid), cwd, text(title), state, stamp(asked) if state == "working" else changed, changed / 1000))
        return out or [self._row(p, now, cwd="/")]

    def freebuff(self, procs, now):
        return [self._row(p, now) for p in procs]


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--watch", type=float, metavar="SECONDS")
    a = ap.parse_args()
    signal.signal(signal.SIGPIPE, signal.SIG_DFL)
    watch = Watch(Path.home(), Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "mephistoos/agents", processes)
    last = None
    while True:
        line = json.dumps(watch.look(), ensure_ascii=False)
        if line != last:
            print(line, flush=True)
            last = line
        if not a.watch:
            return 0
        if os.getppid() == 1:
            return 0            # the shell is gone
        time.sleep(a.watch)


if __name__ == "__main__":
    sys.exit(main())
