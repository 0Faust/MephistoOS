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
import mephisto_adapter as ma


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

    def test_run_action_umbriel_actions(self):
        sent = []

        async def fake_request(req, timeout=ma.IPC_TIMEOUT):
            sent.append(req)
            return {"ok": True}

        self.adapter._request = fake_request
        self.adapter.windows = [{"id": "w1"}]

        async def run():
            await self.adapter._run_action({"action": "submap", "name": "resize"})
            await self.adapter._run_action({"action": "submap"})
            await self.adapter._run_action({"action": "window-set-region", "region": "top_left"})
            await self.adapter._run_action({"action": "screencast-set-window", "window": "w1"})
            await self.adapter._run_action({"action": "screencast-set-output", "output": " HDMI-A-1 "})
            await self.adapter._run_action({"action": "screencast-clear"})
            await self.adapter._run_action({"action": "screencast-follow-window", "window": "w1"})
            await self.adapter._run_action({"action": "effect-screen-set", "name": "mephisto_night"})
            await self.adapter._run_action({"action": "effect-screen-cycle", "pool": "screen_fx"})
            await self.adapter._run_action({"action": "effect-border-set", "name": "mephisto_border", "window": "w1"})
            await self.adapter._run_action({"action": "output-sdr-white", "nits": 203, "output": "eDP-1"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "window-set-region", "region": "middle"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "screencast-set-window", "window": "missing"})

        asyncio.run(run())
        self.assertEqual(sent[0], {"cmd": "action", "action": "submap", "submap": "resize"})
        self.assertEqual(sent[1], {"cmd": "action", "action": "submap", "submap": "reset"})
        self.assertEqual(sent[2], {"cmd": "action", "action": "window-set-region", "region": "top_left"})
        self.assertEqual(sent[3], {"cmd": "action", "action": "screencast-set-window", "window": "w1"})
        self.assertEqual(sent[4], {"cmd": "action", "action": "screencast-set-output", "output": "HDMI-A-1"})
        self.assertEqual(sent[5], {"cmd": "action", "action": "screencast-clear"})
        self.assertEqual(sent[6], {"cmd": "action", "action": "screencast-follow-window"})
        self.assertEqual(sent[7], {"cmd": "action", "action": "effect-screen-set", "effect": "mephisto_night"})
        self.assertEqual(sent[8], {"cmd": "action", "action": "effect-screen-cycle", "pool": "screen_fx"})
        self.assertEqual(sent[9], {"cmd": "action", "action": "effect-border-set", "effect": "mephisto_border", "window": "w1"})
        self.assertEqual(sent[10], {"cmd": "action", "action": "output-sdr-white", "nits": 203, "output": "eDP-1"})

    def test_control_config_and_output_handlers(self):
        class FakeWriter:
            def __init__(self):
                self.messages = []

            def write(self, data):
                self.messages.extend(json.loads(line) for line in data.decode().splitlines())

            async def drain(self):
                pass

        sent = []

        async def fake_request(req, timeout=ma.IPC_TIMEOUT):
            sent.append(req)
            if req["args"][0] == "boom":
                raise RuntimeError("compositor refused")
            return {"ok": True}

        self.adapter._request = fake_request

        async def control(message):
            writer = FakeWriter()
            await self.adapter._handle_control(message, writer)
            return writer.messages

        async def run():
            msgs = await control({"type": "config-set", "key": "appearance.gap", "value": "12"})
            self.assertEqual(msgs, [{"type": "ack", "request": "config-set", "key": "appearance.gap"}])
            msgs = await control({"type": "config-set", "key": "appearance.gap", "value": " "})
            self.assertEqual(msgs[0]["type"], "error")
            msgs = await control({"type": "config-set", "key": "boom", "value": "1"})
            self.assertEqual(msgs, [{"type": "error", "request": "config-set", "error": "compositor refused"}])
            msgs = await control({"type": "config-unset", "key": "appearance.gap"})
            self.assertEqual(msgs, [{"type": "ack", "request": "config-unset", "key": "appearance.gap"}])
            msgs = await control({"type": "output-create", "name": "VIRTUAL-1", "mode": "1920x1080"})
            self.assertEqual(msgs, [{"type": "ack", "request": "output-create", "name": "VIRTUAL-1"}])
            msgs = await control({"type": "output-create", "name": "VIRTUAL-2"})
            self.assertEqual(msgs[0]["type"], "ack")
            msgs = await control({"type": "output-create", "name": " "})
            self.assertEqual(msgs[0]["type"], "error")
            msgs = await control({"type": "output-destroy", "name": "VIRTUAL-1"})
            self.assertEqual(msgs, [{"type": "ack", "request": "output-destroy", "name": "VIRTUAL-1"}])
            msgs = await control({"type": "output-destroy"})
            self.assertEqual(msgs[0]["type"], "error")
            self.assertEqual(await control({"type": "nope"}), [{"type": "error", "error": "unknown message type: nope"}])

        asyncio.run(run())
        self.assertEqual(sent[0], {"cmd": "config-set", "args": ["appearance.gap", "12"]})
        self.assertEqual(sent[1], {"cmd": "config-set", "args": ["boom", "1"]})
        self.assertEqual(sent[2], {"cmd": "config-unset", "args": ["appearance.gap"]})
        self.assertEqual(sent[3], {"cmd": "output-create", "args": ["VIRTUAL-1", "1920x1080"]})
        self.assertEqual(sent[4], {"cmd": "output-create", "args": ["VIRTUAL-2"]})
        self.assertEqual(sent[5], {"cmd": "output-destroy", "args": ["VIRTUAL-1"]})
        self.assertEqual(len(sent), 6)

    def test_umbriel_1_1_full_parity_actions_and_inspect(self):
        class FakeWriter:
            def __init__(self):
                self.messages = []

            def write(self, data):
                self.messages.extend(json.loads(line) for line in data.decode().splitlines())

            async def drain(self):
                pass

        sent = []

        async def fake_request(req, timeout=ma.IPC_TIMEOUT):
            sent.append(req)
            if req.get("cmd") == "focused-window":
                return {"id": "w1"}
            return {"status": "ok"}

        self.adapter._request = fake_request
        self.adapter.windows = [{"id": "w1"}]

        async def control(message):
            writer = FakeWriter()
            await self.adapter._handle_control(message, writer)
            return writer.messages

        async def run():
            await self.adapter._run_action({"action": "window-focus-warp", "window": "w1"})
            await self.adapter._run_action({"action": "window-move-to-workspace-silent", "workspace": "3", "window": "w1"})
            await self.adapter._run_action({"action": "column-set-display", "display": "tabbed"})
            await self.adapter._run_action({"action": "scratchpad-window-cycle", "scratchpad": "term"})
            await self.adapter._run_action({"action": "window-set-primary-extent", "fraction": 0.5})
            await self.adapter._run_action({"action": "window-move-by", "dx": 10, "dy": -20, "window": "w1"})
            await self.adapter._run_action({"action": "workspace-move-to-output", "destination": "HDMI-A-1", "workspace": 2})
            await self.adapter._run_action({"action": "config-reload"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "column-set-display", "display": "grid"})
            with self.assertRaises(ValueError):
                await self.adapter._run_action({"action": "window-set-primary-extent", "fraction": 2.5})

            self.assertEqual((await control({"type": "config-get", "key": "appearance.gap"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "color-status"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "tearing-status"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "effects-status"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "global-shortcuts"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "global-shortcuts-revoke", "target": "all"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "input-capture-permissions"}))[0]["type"], "ack")
            self.assertEqual((await control({"type": "input-capture-revoke", "target": "all"}))[0]["type"], "ack")

        asyncio.run(run())
        self.assertIn({"cmd": "action", "action": "window-focus-warp", "window": "w1"}, sent)
        self.assertIn({"cmd": "action", "action": "window-move-to-workspace-silent", "workspace": 3}, sent)
        self.assertIn({"cmd": "action", "action": "column-set-display", "args": ["tabbed"]}, sent)
        self.assertIn({"cmd": "action", "action": "scratchpad-window-cycle", "scratchpad": "term"}, sent)
        self.assertIn({"cmd": "action", "action": "window-move-by", "args": ["10", "-20", "--window", "w1"]}, sent)
        self.assertIn({"cmd": "action", "action": "workspace-move-to-output", "args": ["HDMI-A-1", "--index", "2"]}, sent)
        self.assertIn({"cmd": "color"}, sent)
        self.assertIn({"cmd": "tearing"}, sent)
        self.assertIn({"cmd": "effects"}, sent)
        self.assertIn({"cmd": "global-shortcuts-revoke", "args": ["all"]}, sent)
        self.assertIn({"cmd": "input-capture-revoke", "args": ["all"]}, sent)

    def test_submap_and_screencast_events(self):
        async def run():
            self.adapter._handle_ipc_line(json.dumps({"event": "submap", "data": "resize"}).encode())
            self.assertEqual(self.adapter.submap, "resize")
            self.adapter._handle_ipc_line(json.dumps({"event": "submap", "data": "default"}).encode())
            self.assertEqual(self.adapter.submap, "")
            self.adapter._handle_ipc_line(json.dumps({"event": "screencast", "data": {"kind": "window", "identifier": "w1"}}).encode())
            snap = self.adapter.snapshot()
            self.assertEqual(snap["screencast"], {"kind": "window", "identifier": "w1"})
            self.adapter._handle_ipc_line(json.dumps({"event": "screencast", "data": "bad"}).encode())
            self.assertIsNone(self.adapter.snapshot()["screencast"])
            await asyncio.sleep(0.05)

        asyncio.run(run())


if __name__ == "__main__":
    unittest.main()
