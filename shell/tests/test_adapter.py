#!/usr/bin/env python3
"""Unit tests for adapter/mephisto_adapter.py: theme state, snapshot, action validation."""
from __future__ import annotations

import asyncio
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import mephisto_adapter as ma  # noqa: E402


class AdapterTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.adapter = ma.Adapter(self.root, self.root / "control.sock")
        # never talk to a compositor in unit tests
        async def noop():
            return None
        self.adapter._apply_borders = noop

    def tearDown(self):
        self.tmp.cleanup()

    def test_default_theme_and_unknown_theme(self):
        self.assertEqual(self.adapter.theme, "classic")
        with self.assertRaises(ValueError):
            self.adapter.set_theme("goldengate")
        with self.assertRaises(ValueError):
            self.adapter.set_theme("mac")

    def test_theme_persistence_and_legacy(self):
        (self.root / "theme.json").write_text(json.dumps({"theme": "relic"}))
        a = ma.Adapter(self.root, self.root / "sock")
        self.assertEqual(a.theme, "relic")
        (self.root / "theme.json").write_text(json.dumps({"theme": "bogus"}))
        b = ma.Adapter(self.root, self.root / "sock")
        self.assertEqual(b.theme, "classic")

    def test_toggle_cycles_and_persists(self):
        async def run():
            self.adapter.set_theme("classic")
            self.adapter.toggle_theme()
            self.assertEqual(self.adapter.theme, "relic")
            self.adapter.toggle_theme()
            self.assertEqual(self.adapter.theme, "mephisto")
            self.adapter.toggle_theme()
            self.assertEqual(self.adapter.theme, "serp")
            self.adapter.toggle_theme()
            self.assertEqual(self.adapter.theme, "classic")
            await asyncio.sleep(0.05)   # let _flush_later settle

        asyncio.run(run())
        self.assertEqual(json.loads((self.root / "theme.json").read_text())["theme"], "classic")
        state = json.loads((self.root / "state.json").read_text())
        self.assertEqual(state["theme"], "classic")
        self.assertFalse(state["connected"])

    def test_snapshot_shape(self):
        self.adapter.windows = [{"id": "w1", "active": True}, {"id": "w2"}]
        self.adapter.workspaces = [{"id": "ws1", "active": True}]
        snap = self.adapter.snapshot()
        self.assertEqual(snap["type"], "state")
        self.assertEqual(snap["version"], ma.STATE_VERSION)
        self.assertEqual(snap["focused_window"]["id"], "w1")
        self.assertEqual(snap["active_workspace"]["id"], "ws1")
        self.assertEqual(snap["adapter_pid"], os.getpid())

    def test_ipc_events_replace_lists_and_ignore_junk(self):
        async def run():
            self.adapter._handle_ipc_line(json.dumps({"event": "windows", "data": [{"id": "a"}]}).encode())
            self.assertEqual(self.adapter.windows, [{"id": "a"}])
            self.adapter._handle_ipc_line(b"not json")
            self.adapter._handle_ipc_line(json.dumps({"event": "windows", "data": "bad"}).encode())
            self.assertEqual(self.adapter.windows, [{"id": "a"}])
            self.adapter._handle_ipc_line(json.dumps({"event": "theme", "data": {"accent": "x"}}).encode())
            self.assertEqual(self.adapter.compositor_theme, {"accent": "x"})
            await asyncio.sleep(0.05)
        asyncio.run(run())

    def test_known_window_uses_string_ids(self):
        self.adapter.windows = [{"id": "123"}]
        self.assertTrue(self.adapter._known_window("123"))
        self.assertFalse(self.adapter._known_window("456"))

    def test_run_action_rejects_bad_requests_before_ipc(self):
        self.adapter.windows = [{"id": "w1"}]

        async def run():
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "rm-rf"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "workspace-switch", "workspace": 0})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "workspace-switch", "workspace": True})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "window-focus", "window": "missing"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "workspace-set-layout", "layout": "nope"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "spawn", "command": "  "})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "output-sdr-white", "nits": 0})

        asyncio.run(run())

    def test_run_action_spawn_and_workspace_request(self):
        sent = []

        async def fake_request(req, timeout=ma.IPC_TIMEOUT):
            sent.append(req)
            return {"ok": True}

        self.adapter._request = fake_request

        async def run():
            await self.adapter._run_action({"action": "spawn", "command": " foot "})
            await self.adapter._run_action({"action": "workspace-switch", "workspace": "2"})
            await self.adapter._run_action({"action": "workspace-switch", "workspace": "work"})
            await self.adapter._run_action({"action": "window-set-pinned", "window": "w1", "pinned": True})

        self.adapter.windows = [{"id": "w1", "pinned": False}]
        asyncio.run(run())
        self.assertEqual(sent[0], {"cmd": "action", "action": "spawn", "command": "foot"})
        self.assertEqual(sent[1]["workspace"], 2)
        self.assertEqual(sent[2]["workspace"], "work")
        # set-pinned focuses first, then toggles
        self.assertEqual(sent[3], {"cmd": "action", "action": "window-focus", "window": "w1"})
        self.assertEqual(sent[4], {"cmd": "action", "action": "window-toggle-pinned"})

    def test_allowed_actions_cover_core_flows(self):
        for action in ("workspace-switch", "window-focus", "window-close", "spawn",
                       "window-set-pinned", "session-quit"):
            self.assertIn(action, ma.ALLOWED_ACTIONS)


if __name__ == "__main__":
    unittest.main()
