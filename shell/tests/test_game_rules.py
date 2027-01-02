#!/usr/bin/env python3
"""services/GameRules.js: what counts as a game, what is a call, the card after a game."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import unittest
from pathlib import Path

RULES = Path(__file__).resolve().parents[1] / "services/GameRules.js"


@unittest.skipUnless(shutil.which("node"), "needs node")
class Rules(unittest.TestCase):
    def run_js(self, expr):
        src = re.sub(r"^\.pragma library", "", RULES.read_text(encoding="utf-8"), flags=re.M)
        r = subprocess.run(["node", "-e", f"{src}\nconsole.log(JSON.stringify({expr}))"],
                           capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def verdicts(self, cases):
        got = self.run_js("[" + ",".join(f"verdict({json.dumps(a)},{json.dumps(o)})" for a, o, _ in cases) + "]")
        for (app, opts, want), is_game in zip(cases, got):
            self.assertEqual(is_game, want, f"{app} {opts}")

    def test_the_users_word_comes_first(self):
        self.verdicts([
            ("firefox", {"choice": "game"}, True),
            ("steam_app_730", {"choice": "not"}, False),
        ])

    def test_launchers_and_programs_are_not_games(self):
        self.verdicts([(a, {"big": True, "origin": "steam"}, False) for a in (
            "", "steam", "heroic", "faugus-launcher", "io.github.Faugus.faugus-launcher", "net.lutris.Lutris",
            "EpicGamesLauncher.exe", "GalaxyClient.exe", "Battle.net.exe", "upc.exe", "EADesktop.exe", "Launcher.exe",
            "steam_app_431960", "firefox", "org.telegram.desktop", "kitty", "explorer.exe", "winecfg.exe", "org.quickshell")])

    def test_known_games(self):
        self.verdicts([(a, {}, True) for a in (
            "steam_app_292030", "gamescope", "cs2", "Terraria.bin.x86_64", "factorio", "org.xonotic.Xonotic")])

    def test_a_launcher_under_proton_is_known_by_its_title(self):
        self.verdicts([("steam_app_default", {"title": t, "big": True}, want) for t, want in (
            ("Epic Games Launcher", False), ("Battle.net", False), ("The Callisto Protocol", True))])

    def test_short_names_do_not_swallow_programs(self):
        self.verdicts([(a, {"big": True}, False) for a in ("rustdesk", "rust-analyzer-ui", "apexcharts", "osu-beats-editor", "isaac-sim")])

    def test_started_by_a_launcher(self):
        self.verdicts([("some-native-game", {"origin": o}, bool(o)) for o in ("steam", "heroic", "faugus", "lutris", "")])

    def test_an_unknown_exe_only_when_big(self):
        self.verdicts([("TheGame.exe", {"big": True}, True), ("setup.exe", {"big": False}, False), ("TheGame.exe", {"origin": "faugus"}, True)])

    def test_whose_sound_it_is(self):
        streams = [
            {"id": 1, "app": "Discord", "binary": "Discord", "pid": 5}, {"id": 2, "app": "TheGame.exe", "binary": "wine64-preloader", "pid": 77},
            {"id": 3, "app": "Firefox", "binary": "firefox", "pid": 6}, {"id": 4, "app": "WEBRTC VoiceEngine", "binary": "vesktop.bin", "pid": 8},
            {"id": 5, "app": "Spotify", "binary": "spotify", "pid": 9}]
        js = json.dumps(streams)
        got = self.run_js(f'[voiceStreams({js}).map(s=>s.id), gameStreams({js},[77],"steam_app_1").map(s=>s.id), gameStreams({js},[],"steam_app_1").map(s=>s.id), gameStreams({js},[],"spotify").map(s=>s.id), gameStreams({js}.slice(0,1),[5],"x").map(s=>s.id)]')
        self.assertEqual(got, [[1, 4], [2], [2], [5], []])
        sdl = json.dumps([{"app": "celeste", "binary": "", "pid": 0, "role": "Game"}, {"app": "mpv", "binary": "mpv", "pid": 4, "role": "Movie"}])
        self.assertEqual(self.run_js(f'gameStreams({sdl},[7],"steam_app_1").map(s=>s.app)'), ["celeste"])

    def test_calls(self):
        got = self.run_js('[isCall({category:"call.incoming"},[]), isCall({},["answer","decline"]), isCall({category:"im.received"},["default"]), isCall(null,null)]')
        self.assertEqual(got, [True, True, False, False])

    def test_the_card_after(self):
        got = self.run_js('[missedCount(1,true),missedCount(3,true),missedCount(5,true),missedCount(11,true),missedCount(21,true),missedCount(1,false),missedCount(4,false),missedApps(["A","B","A"]),missedApps(["A","B","C","D","E"])]')
        self.assertEqual(got, ["1 уведомление", "3 уведомления", "5 уведомлений", "11 уведомлений", "21 уведомление",
                               "1 notification", "4 notifications", "A (2), B", "A, B, C, +2"])


if __name__ == "__main__":
    unittest.main()
