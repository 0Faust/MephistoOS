"""What the AI agents are doing (scripts/ai-agents.py) and the «exact» hooks (ai-hooks.py, ai-hook.py)."""
from __future__ import annotations

import importlib.util
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest
from datetime import datetime, timezone
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]


def load(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), SHELL / f"scripts/{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


ai = load("ai-agents")
NOW = time.time()
MS = int(NOW * 1000)


class Base(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.notes = self.home / "run"
        self.procs = {}

    def proc(self, pid, comm, cwd="/w/site", start=NOW - 7200, parents=(7,), args=(), kids=()):
        self.procs[pid] = ai.Proc(pid, comm, cwd, start, [pid, *parents], [comm, *args], tuple(kids))

    def look(self, now=NOW):
        return {a["key"]: a for a in ai.Watch(self.home, self.notes, lambda: self.procs).look(now)["agents"]}

    def one(self, now=NOW):
        found = list(self.look(now).values())
        self.assertEqual(len(found), 1, found)
        return found[0]


class Claude(Base):
    def session(self, pid=100, **more):
        d = {"pid": pid, "sessionId": "s1", "cwd": "/w/site", "name": "Fix the menu", "kind": "interactive", "startedAt": MS - 3600_000,
             "status": "busy", "statusUpdatedAt": MS - 60_000, "promptedAt": MS - 60_000, **more}
        f = self.home / f".claude/sessions/{pid}.json"
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(json.dumps(d))

    def transcript(self, age):
        f = self.home / ".claude/projects/-w-site/s1.jsonl"
        f.parent.mkdir(parents=True, exist_ok=True)
        f.touch()
        os.utime(f, (NOW - age, NOW - age))

    def test_working_done_waiting(self):
        self.proc(100, "claude")
        for status, state in (("busy", "working"), ("idle", "done"), ("waiting", "waiting"), ("something new", "open")):
            self.session(status=status)
            a = self.one()
            self.assertEqual((a["state"], a["agent"], a["project"], a["title"], a["pids"]), (state, "claude", "site", "Fix the menu", [100, 7]))
            self.assertEqual(a["since"], MS - 60_000)

    def test_just_opened_is_not_finished(self):
        self.proc(100, "claude")
        self.session(status="idle", promptedAt=None)
        self.assertEqual(self.one()["state"], "open")

    def test_gone_or_someone_elses_process(self):
        self.session()
        self.assertEqual(self.look(), {})
        self.proc(100, "firefox")
        self.assertEqual(self.look(), {})

    def test_done_leaves_after_an_hour(self):
        self.proc(100, "claude")
        self.session(status="idle", statusUpdatedAt=MS - 3700_000)
        self.assertEqual(self.look(), {})

    def test_silence_is_told(self):
        self.proc(100, "claude")
        self.session(statusUpdatedAt=MS - 600_000)
        self.transcript(60)
        self.assertEqual(self.one()["quiet"], 0)
        self.transcript(330)
        self.assertEqual(self.one()["quiet"], 5)

    def test_note_from_the_hook(self):
        self.proc(100, "claude")
        self.session()
        self.notes.mkdir()
        (self.notes / "claude-s1").touch()
        os.utime(self.notes / "claude-s1", (NOW - 30, NOW - 30))
        self.transcript(40)
        a = self.one()
        self.assertEqual((a["state"], a["since"] // 1000), ("waiting", int(NOW - 30)))
        self.transcript(10)     # answered: it writes on
        self.assertEqual(self.one()["state"], "working")
        self.transcript(40)     # answered: a long command runs, the log is silent
        self.proc(100, "claude", kids=[NOW - 20])
        self.assertEqual(self.one()["state"], "working")
        self.proc(100, "claude", kids=[NOW - 2, NOW - 900])     # a passing helper, an old server
        self.assertEqual(self.one()["state"], "waiting")

    def test_broken_file(self):
        self.proc(100, "claude")
        self.session()
        (self.home / ".claude/sessions/100.json").write_text("{")
        self.assertEqual(self.look(), {})
        (self.home / ".claude/sessions/100.json").write_text('{"pid": 100, "status": ["x"], "cwd": 5}')
        self.assertEqual(self.one()["state"], "open")


class Codex(Base):
    def rollout(self, name, *events, cwd="/w/site", age=5):
        f = self.home / f".codex/sessions/2026/12/22/rollout-{name}.jsonl"
        f.parent.mkdir(parents=True, exist_ok=True)
        stamp = datetime.fromtimestamp(NOW - 60, timezone.utc).isoformat().replace("+00:00", "Z")
        lines = [{"type": "session_meta", "timestamp": stamp, "payload": {"id": name, "cwd": cwd}}]
        lines += [{"type": "event_msg", "timestamp": stamp, "payload": {"type": e}} for e in events]
        f.write_text("".join(json.dumps(x) + "\n" for x in lines))
        os.utime(f, (NOW - age, NOW - age))

    def test_states(self):
        self.proc(200, "codex")
        for events, state in ((("task_started",), "working"), (("task_started", "task_complete"), "done"), (("task_started", "turn_aborted"), "stopped"), ((), "open")):
            self.rollout("a", *events)
            a = self.one()
            self.assertEqual((a["state"], a["project"], a["key"]), (state, "site", "codex:a"))
            if events:
                self.assertEqual(a["since"] // 1000, int(NOW - 60))

    def test_a_long_log_is_read_from_its_end(self):
        self.proc(200, "codex")
        self.rollout("a", "task_started", *["token_count"] * 9000)
        self.assertEqual(self.one()["state"], "working")

    def test_two_in_one_folder(self):
        self.proc(200, "codex")
        self.proc(201, "codex", parents=(8,))
        self.rollout("a", "task_started")
        self.rollout("b", "task_started", "task_complete")
        self.assertEqual(sorted(a["state"] for a in self.look().values()), ["done", "working"])

    def test_old_session_other_folder_and_the_daemon(self):
        self.proc(200, "codex", start=NOW - 100)
        self.proc(201, "codex", args=("app-server",))
        self.rollout("old", "task_started", age=500)
        self.rollout("other", "task_started", cwd="/w/else")
        self.assertEqual(self.one()["state"], "open")


class Databases(Base):
    def db(self, path, sql, rows):
        f = self.home / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.unlink(missing_ok=True)
        with sqlite3.connect(f) as d:
            d.execute(sql)
            for r in rows:
                d.execute(f"insert into {sql.split()[2]} values ({','.join('?' * len(r))})", r)
        d.close()

    def opencode(self, *rows):
        self.db(".local/share/opencode/opencode.db", "create table session_v2 (id, parent_id, directory, title, time_busy, time_idle, idle_outcome, time_updated, time_archived)", rows)

    def test_opencode(self):
        self.proc(300, "opencode")
        for busy, idle, outcome, state in ((MS - 9000, None, None, "working"), (MS - 9000, MS - 5000, "succeeded", "done"), (MS - 9000, MS - 99000, "succeeded", "working"),
                                           (MS - 9000, MS - 5000, "failed", "error"), (MS - 9000, MS - 5000, "interrupted", "stopped"), (None, None, None, "open")):
            self.opencode(("x", None, "/w/site", "Menu", busy, idle, outcome, MS - 5000, None), ("child", "x", "/w/site", "", busy, None, None, MS, None))
            self.assertEqual(self.one()["state"], state)

    def test_antigravity(self):
        self.proc(400, "antigravity", cwd="/")
        sql = "create table conversation_summaries (conversation_id, title, last_modified_time, workspace_uris, status, parent_conversation_id, not_fully_idle, killed, last_user_input_time)"
        at = lambda ago: datetime.fromtimestamp(NOW - ago, timezone.utc).strftime("%Y-%m-%d %H:%M:%S.123456789+00:00")
        for status, busy, state in (("CASCADE_RUN_STATUS_RUNNING", 0, "working"), ("CASCADE_RUN_STATUS_IDLE", 1, "working"), ("CASCADE_RUN_STATUS_IDLE", 0, "done"), ("NEW", 0, "open")):
            self.db(".gemini/antigravity/conversation_summaries.db", sql, [("c", "Menu", at(50), '["file:///w/%D1%81%D0%B0%D0%B9%D1%82"]', status, "", busy, 0, at(90)),
                                                                           ("sub", "", at(5), "[]", "CASCADE_RUN_STATUS_RUNNING", "c", 0, 0, at(5))])
            a = self.one()
            self.assertEqual((a["state"], a["project"]), (state, "сайт"))

    def test_other_shape(self):
        self.proc(300, "opencode")
        self.db(".local/share/opencode/opencode.db", "create table sessions_v9 (id)", [])
        self.assertEqual(self.one()["state"], "open")


class Hooks(Base):
    def run_it(self, *args, **kw):
        env = {**os.environ, "HOME": str(self.home), "XDG_RUNTIME_DIR": str(self.home / "xdg"), "MEPHISTO_STATE_DIR": str(self.home / "state")}
        for k in ("CLAUDE_CONFIG_DIR", "CODEX_HOME"):
            env.pop(k, None)
        return subprocess.run([sys.executable, *args], env=env, capture_output=True, text=True, **kw)

    def files(self):
        return {"claude": self.home / ".claude/settings.json", "codex": self.home / ".codex/hooks.json"}

    def test_install_and_remove_keep_what_is_there(self):
        mine = {"theme": "dark", "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "mine"}]}], "PermissionRequest": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "own"}]}]}}
        for agent, f in self.files().items():
            f.parent.mkdir(parents=True)
            f.write_text(json.dumps(mine))
            for _ in range(2):      # twice is once
                self.assertEqual(self.run_it(str(SHELL / "scripts/ai-hooks.py"), "install", agent).returncode, 0)
            now = json.loads(f.read_text())
            self.assertEqual(now["theme"], "dark")
            self.assertEqual(now["hooks"]["Stop"][0], mine["hooks"]["Stop"][0])
            self.assertEqual(len([g for g in now["hooks"]["PermissionRequest"] if "ai-hook.py" in json.dumps(g)]), 1)
            self.assertTrue(ai.Watch(self.home, self.notes, dict).look(NOW)["exact"][agent]["on"])
            self.assertEqual(self.run_it(str(SHELL / "scripts/ai-hooks.py"), "remove", agent).returncode, 0)
            self.assertEqual(json.loads(f.read_text()), mine)
            self.assertFalse(ai.Watch(self.home, self.notes, dict).look(NOW)["exact"][agent]["on"])
        self.assertTrue(list((self.home / "state/backups").rglob("settings.json")))

    def test_no_file_yet_and_a_broken_one(self):
        f = self.files()["claude"]
        f.parent.mkdir()
        self.run_it(str(SHELL / "scripts/ai-hooks.py"), "install", "claude")
        self.run_it(str(SHELL / "scripts/ai-hooks.py"), "remove", "claude")
        self.assertEqual(json.loads(f.read_text()), {})
        for bad in ("{ not json", "[]", '{"hooks": []}'):
            f.write_text(bad)
            self.assertNotEqual(self.run_it(str(SHELL / "scripts/ai-hooks.py"), "install", "claude").returncode, 0)
            self.assertEqual(f.read_text(), bad)

    def test_a_linked_file_stays_a_link(self):
        f = self.files()["claude"]
        f.parent.mkdir()
        real = self.home / "dotfiles.json"
        real.write_text("{}")
        f.symlink_to(real)
        self.run_it(str(SHELL / "scripts/ai-hooks.py"), "install", "claude")
        self.assertTrue(f.is_symlink())
        self.assertIn("ai-hook.py", real.read_text())

    def test_the_hook_itself(self):
        note = self.home / "xdg/mephistoos/agents/claude-s1"
        hook = str(SHELL / "scripts/ai-hook.py")
        self.run_it(hook, "claude", "wait", input='{"session_id": "s1", "tool_input": {"command": "secret"}}')
        self.assertEqual(note.read_bytes(), b"")
        self.run_it(hook, "claude", "go", input='{"session_id": "s1"}')
        self.assertFalse(note.exists())
        for bad in ("", "{", "[]", '{"session_id": "../../evil"}'):
            r = self.run_it(hook, "claude", "wait", input=bad)
            self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))
        self.assertEqual(list(note.parent.iterdir()), [])


class Settings(unittest.TestCase):
    def test_every_section_is_reachable(self):
        """a section without its alias in Config.qml is undefined for the whole shell"""
        made = set(re.findall(r"^    property JsonObject (\w+):", (SHELL / "config/SettingsSchema.qml").read_text(), re.M))
        known = set(re.findall(r"^    property alias \w+: adapter\.(\w+)", (SHELL / "config/Config.qml").read_text(), re.M))
        self.assertTrue(made)
        self.assertEqual(made - known, set())


@unittest.skipUnless(shutil.which("node"), "node runs the shell's .js")
class News(unittest.TestCase):
    """AiAgents.js: what is worth a notification, whose window is whose"""

    def js(self, call, *args):
        js = (SHELL / "services/AiAgents.js").read_text(encoding="utf-8").replace(".pragma library", "")
        js += f"\nconsole.log(JSON.stringify({call}(...JSON.parse(process.argv[1]))));"
        return json.loads(subprocess.run(["node", "-e", js, json.dumps(args)], capture_output=True, text=True, check=True).stdout)

    def tell(self, *looks, focused=()):
        """the looks one after another; what the last one brought"""
        known, said = None, []
        for look in looks:
            out = self.js("news", known, [{"key": "a", "state": s, "since": at * 1000} for s, at in look], list(focused))
            known, said = out["known"], [(n["key"], n["state"]) for n in out["news"]]
        return said

    def test_finished(self):
        self.assertEqual(self.tell([("working", 0)], [("done", 60)]), [("a", "done")])
        self.assertEqual(self.tell([("working", 0)], [("error", 60)]), [("a", "error")])
        self.assertEqual(self.tell([("working", 0)], [("done", 60)], [("done", 60)]), [])
        self.assertEqual(self.tell([("working", 0)], [("stopped", 60)]), [])

    def test_short_answers_are_not_told(self):
        self.assertEqual(self.tell([("working", 0)], [("done", 12)]), [])
        self.assertEqual(self.tell([("working", 0)], [("waiting", 15)], [("working", 18)], [("done", 30)]), [("a", "done")], "the turn began at 0")

    def test_waiting(self):
        self.assertEqual(self.tell([("working", 0)], [("waiting", 2)]), [("a", "waiting")])
        self.assertEqual(self.tell([("done", 0)], [("waiting", 2)]), [("a", "waiting")])

    def test_first_look_and_the_window_in_front(self):
        self.assertEqual(self.tell([("done", 60)]), [])
        self.assertEqual(self.tell([("waiting", 60)]), [])
        self.assertEqual(self.tell([], [("done", 60)]), [])
        self.assertEqual(self.tell([("working", 0)], [("done", 60)], focused=["a"]), [])

    def test_windows(self):
        wins = [{"id": 1, "pid": 7, "app_id": "kitty", "title": "htop"}, {"id": 2, "pid": 7, "app_id": "kitty", "title": "✳ Fix the menu"}, {"id": 3, "pid": 9, "app_id": "Antigravity", "title": "x"}]
        a = {"agent": "claude", "title": "Fix the menu", "project": "site", "pids": [100, 7]}
        self.assertEqual(self.js("windowOf", a, wins), 2)
        self.assertEqual(self.js("windowOf", {**a, "title": ""}, wins), 1)
        self.assertEqual(self.js("windowOf", {**a, "pids": [100, 55]}, wins), -1)
        self.assertEqual(self.js("windowOf", {"agent": "antigravity", "title": "", "project": "", "pids": [400]}, wins), 3)

    def test_order(self):
        got = self.js("order", [{"key": s, "state": s, "since": 1} for s in ("open", "done", "working", "error", "waiting", "stopped")])
        self.assertEqual([a["key"] for a in got], ["waiting", "error", "working", "done", "stopped", "open"])


if __name__ == "__main__":
    unittest.main()
