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
from unittest import mock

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

    def test_accent_checked_and_kept(self):
        for bad in ("red", "#fff", '#112233"', "#1122334"):
            with self.assertRaises(ValueError):
                self.adapter.set_accent(bad)
        self.adapter.set_accent("#a1b2c3")
        again = ma.Adapter(self.root, self.root / "sock")
        self.assertEqual(again.accent, "#A1B2C3")
        self.assertEqual(again.theme, "classic")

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
            self.assertEqual(self.adapter.theme, "mosaic")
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

    def test_blur_requests_are_heard_for_mosaic_alone(self):
        sent = []

        async def fake_request(req, *a, **k):
            sent.append(req)
            return {"ok": True}

        self.adapter._request = fake_request
        key = "appearance.blur.client_requests"
        for theme, want in (("mosaic", {"cmd": "config-set", "args": [key, "true"]}), ("serp", {"cmd": "config-unset", "args": [key]})):
            sent.clear()
            self.adapter.theme = theme
            asyncio.run(ma.Adapter._apply_borders(self.adapter))
            self.assertEqual([r for r in sent if key in r["args"]], [want])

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
        self.assertIn({"cmd": "action", "action": "column-set-display", "display": "tabbed"}, sent)
        self.assertIn({"cmd": "action", "action": "scratchpad-window-cycle", "scratchpad": "term"}, sent)
        self.assertIn({"cmd": "action", "action": "window-move-by", "dx": 10, "dy": -20, "window": "w1"}, sent)
        self.assertIn({"cmd": "action", "action": "workspace-move-to-output", "destination": "HDMI-A-1", "workspace": 2}, sent)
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


class PrimaryExtent(unittest.TestCase):
    def test_named_window_is_focused_first(self):
        with tempfile.TemporaryDirectory() as tmp:
            adapter = ma.Adapter(Path(tmp), Path(tmp) / "s")
            adapter.windows = [{"id": "w1"}]
            sent = []

            async def request(message, timeout=0):
                sent.append(message)
                return True
            adapter._request = request
            message = {"action": "window-set-primary-extent", "window": "w1", "fraction": 0.5}
            asyncio.run(adapter._run_action(message))
            self.assertEqual([m["action"] for m in sent], ["window-focus", "window-set-primary-extent"])
            self.assertEqual(sent[1]["fraction"], 0.5)
            with self.assertRaises(ValueError):
                asyncio.run(adapter._run_action({**message, "window": "gone"}))


class IpcAndBroadcastTests(unittest.TestCase):
    """A fake compositor socket: what the adapter does with what it really receives."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.old_env = {k: os.environ.get(k) for k in ("UMBRIEL_SOCKET", "MEPHISTO_STATE_DIR")}
        self.sock = self.root / "u.sock"
        os.environ["UMBRIEL_SOCKET"] = str(self.sock)
        os.environ["MEPHISTO_STATE_DIR"] = str(self.root / "st")
        self.adapter = ma.Adapter(self.root / "a", self.root / "a" / "control.sock")

        async def noop():
            return None
        self.adapter._apply_borders = noop

    def tearDown(self):
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def _run_ipc(self, lines, until):
        """Serve lines[n] to the n-th connection; return the number of connections made."""
        connections = 0

        async def run():
            async def handle(reader, writer):
                nonlocal connections
                line = lines[min(connections, len(lines) - 1)]
                connections += 1
                await reader.readline()
                try:
                    writer.write(line)
                    await writer.drain()
                    await reader.read()
                except ConnectionError:
                    pass
                finally:
                    writer.close()

            server = await asyncio.start_unix_server(handle, str(self.sock))
            task = asyncio.create_task(self.adapter._ipc_loop())
            for _ in range(300):
                if until() or task.done():
                    break
                await asyncio.sleep(0.01)
            died = task.done()
            self.adapter.stop_event.set()
            task.cancel()
            await asyncio.gather(task, return_exceptions=True)
            server.close()
            self.assertFalse(died, "the IPC task died")

        asyncio.run(run())
        return connections

    @staticmethod
    def _windows(count, title=200):
        data = [{"id": f"w{i}", "title": "x" * title, "app_id": "firefox"} for i in range(count)]
        return (json.dumps({"event": "windows", "data": data}) + "\n").encode()

    def test_large_window_list_is_received(self):
        self._run_ipc([self._windows(400)], lambda: len(self.adapter.windows) == 400)
        self.assertEqual(len(self.adapter.windows), 400)

    def test_oversized_line_reconnects(self):
        with mock.patch.object(ma, "IPC_LINE_LIMIT", 4096):
            made = self._run_ipc([self._windows(200), self._windows(2)], lambda: len(self.adapter.windows) == 2)
        self.assertEqual(len(self.adapter.windows), 2)
        self.assertGreaterEqual(made, 2)

    def test_change_during_publish_is_sent(self):
        sent = []

        class SlowClient:
            def write(self, payload):
                sent.append(json.loads(payload)["submap"])

            async def drain(self):
                await asyncio.sleep(0.05)

            def close(self):
                pass

        async def run():
            self.adapter.clients.add(SlowClient())
            self.adapter.submap = "first"
            self.adapter._mark_dirty()
            await asyncio.sleep(0.03)
            self.assertEqual(sent, ["first"])
            self.adapter.submap = "second"
            self.adapter._mark_dirty()
            await asyncio.sleep(0.25)

        asyncio.run(run())
        self.assertEqual(sent[-1], "second")


class ScreenTimeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.old = os.environ.get("MEPHISTO_STATE_DIR")
        os.environ["MEPHISTO_STATE_DIR"] = self.tmp.name
        root = Path(self.tmp.name)
        self.adapter = ma.Adapter(root / "a", root / "a" / "control.sock")
        self.adapter._tick_screentime({"app_id": "kitty"}, now=0.0)

    def tearDown(self):
        if self.old is None:
            os.environ.pop("MEPHISTO_STATE_DIR", None)
        else:
            os.environ["MEPHISTO_STATE_DIR"] = self.old
        self.tmp.cleanup()

    def _total(self):
        return sum(day.get("kitty", 0) for day in self.adapter._st_days.values())

    def test_quiet_hour_is_counted_by_the_periodic_tick(self):
        for minute in range(1, 61):
            self.adapter._tick_screentime({"app_id": "kitty"}, now=minute * 60.0)
        self.assertEqual(self._total(), 3600)

    def test_sub_second_events_add_up(self):
        for i in range(1, 1201):
            self.adapter._tick_screentime({"app_id": "kitty"}, now=i * 0.5)
        self.assertEqual(self._total(), 600)

    def test_suspend_gap_is_not_counted(self):
        self.adapter._tick_screentime({"app_id": "kitty"}, now=7200.0)
        self.assertEqual(self._total(), 0)

    def test_carry_does_not_leak_into_the_next_app(self):
        self.adapter._tick_screentime({"app_id": "foot"}, now=0.9)
        self.adapter._tick_screentime({"app_id": "foot"}, now=1.0)
        self.assertEqual(self.adapter._st_days, {})

    def test_forced_save_writes_the_file(self):
        self.adapter._tick_screentime({"app_id": "kitty"}, force_save=True, now=42.0)
        data = json.loads(self.adapter.screentime_file.read_text())
        self.assertEqual(sum(d.get("kitty", 0) for d in data["days"].values()), 42)


class WindowCorners(unittest.TestCase):
    def test_the_users_own_corners_are_read(self):
        with tempfile.TemporaryDirectory() as d, mock.patch.dict(os.environ, {"MEPHISTO_CONFIG_DIR": d}):
            self.assertEqual(ma.configured_corners(), 0)
            path = Path(d) / "umbriel-desktop.toml"
            path.write_text("[appearance]\ncorner_radius = 7\n")
            self.assertEqual(ma.configured_corners(), 7)
            path.write_text("[appearance\n")
            self.assertEqual(ma.configured_corners(), 0)


if __name__ == "__main__":
    unittest.main()
