#!/usr/bin/env python3
"""services/GameList.js: the library's order, Mosaic's wall, the steps of the scenes, which window is the game."""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import unittest
from pathlib import Path

LIST = Path(__file__).resolve().parents[1] / "services/GameList.js"


def game(key, **more):
    return {"id": key, "source": "steam", "name": key, "installed": True, "minutes": 0, "twoWeeks": 0, "last": 0, "cover": "", "hero": "",
            "coverUrl": "", "heroUrl": "", "dir": "", "store": "", "run": ["x"], "steamId": "", **more}


@unittest.skipUnless(shutil.which("node"), "needs node")
class GameList(unittest.TestCase):
    def js(self, expr):
        src = re.sub(r"^\.pragma library", "", LIST.read_text(encoding="utf-8"), flags=re.M)
        r = subprocess.run(["node", "-e", f"{src}\nconsole.log(JSON.stringify({expr}))"], capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        return json.loads(r.stdout)

    def order(self, games, cfg=None, frames=None, played="null"):
        return self.js(f"order({json.dumps(games)},{json.dumps(cfg)},{json.dumps(frames)},{played})")

    def test_pinned_then_last_then_by_name_and_what_can_be_installed_after(self):
        games = [game("b"), game("free", installed=False, last=99), game("old", last=5), game("new", last=9), game("a"), game("p2"), game("p1")]
        got = self.order(games, {"pinned": ["p1", "p2"]})
        self.assertEqual([g["id"] for g in got], ["p1", "p2", "new", "old", "a", "b", "free"])
        self.assertEqual(self.js(f"ready({json.dumps(got)})"), 6)

    def test_hidden_own_pictures_and_a_store_listed_twice(self):
        got = self.order([game("a", coverUrl="u"), game("a"), game("h")],
                         {"hidden": ["h"], "pictures": {"a": "/p.png"}, "own": [{"id": "own:x", "name": "X", "command": ["x"]}, {"id": "own:broken"}, None]})
        self.assertEqual([g["id"] for g in got], ["a", "own:x"])
        self.assertEqual((got[0]["cover"], got[0]["coverUrl"]), ("/p.png", ""))

    def test_time_and_frames_come_by_the_window(self):
        got = self.order([game("steam:7", steamId="7", last=3), game("epic:z", last=2), game("t", minutes=5, last=1)],
                         {"windows": {"epic:z": "Z.EXE", "t": "t"}}, {"steam_app_7": {"fps": 120, "low": 90}, "z.exe": {"fps": 60, "low": 40}},
                         "a => ({s: 7200, last: 1})")
        by = {g["id"]: g for g in got}
        self.assertEqual((by["steam:7"]["fps"], by["steam:7"]["low"]), (120, 90))
        self.assertEqual((by["epic:z"]["fps"], by["epic:z"]["minutes"], by["epic:z"]["last"]), (60, 120, 2))
        self.assertEqual(by["t"]["minutes"], 5)

    def test_the_wall_has_no_overlaps(self):
        for installed in range(0, 15):
            for free in (0, 1, 30):
                for stats in (True, False):
                    w = self.js(f"wall({installed},{free},{json.dumps(stats)})")
                    self.assertEqual(len(w["rects"]), installed + free)
                    self.assertEqual(bool(w["stats"]), stats and installed > 0)
                    all_ = w["rects"] + ([w["stats"]] if w["stats"] else [])
                    for i, a in enumerate(all_):
                        self.assertLessEqual(a["x"] + a["w"], w["width"])
                        self.assertLessEqual(a["y"] + a["h"], w["height"])
                        for b in all_[:i]:
                            apart = a["x"] >= b["x"] + b["w"] or b["x"] >= a["x"] + a["w"] or a["y"] >= b["y"] + b["h"] or b["y"] >= a["y"] + a["h"]
                            self.assertTrue(apart, (installed, free, a, b))

    def test_every_tile_can_be_reached(self):
        for installed, free in ((4, 30), (9, 13), (1, 0), (0, 14), (6, 1)):
            reached = self.js("(() => { const r = wall(%d,%d,true).rects, seen = new Set([0]), todo = [0]; while (todo.length) { const i = todo.pop();"
                              " for (const w of ['left','right','up','down']) { const k = beside(r, i, w); if (!seen.has(k)) { seen.add(k); todo.push(k); } } }"
                              " return seen.size; })()" % (installed, free))
            self.assertEqual(reached, installed + free)

    def test_steps_on_the_wall(self):
        step = lambda i, way: self.js(f"beside(wall(4,30,true).rects,{i},'{way}')")
        self.assertEqual(step(0, "right"), 1)
        self.assertEqual(step(1, "right"), 2)
        self.assertEqual(step(1, "down"), 3)
        self.assertEqual(step(0, "down"), 6)      # under its middle
        self.assertEqual(step(4, "up"), 0)
        self.assertEqual(step(4, "down"), 16)
        self.assertEqual(step(0, "left"), 0)
        self.assertEqual(step(33, "down"), 33)
        self.assertEqual(step(15, "right"), 16)

    def test_steps_along_the_line(self):
        step = lambda i, way, n=4, all_=40: self.js(f"along({i},'{way}',{n},{all_})")
        self.assertEqual([step(0, "left"), step(0, "right"), step(39, "right")], [0, 1, 39])
        self.assertEqual([step(2, "down"), step(4, "down"), step(36, "down")], [4, 12, 39])
        self.assertEqual([step(20, "up"), step(9, "up"), step(4, "up"), step(2, "up")], [12, 4, 0, 0])
        self.assertEqual([step(0, "down", 0, 0), step(0, "down", 40, 40)], [0, 8])

    def test_slots_hold_neighbours_and_change_one_at_a_time(self):
        for base in (-5, 0, 3, 100):
            got = self.js(f"[...Array(13).keys()].map(s => held(s,{base},13))")
            self.assertEqual(sorted(got), list(range(base, base + 13)))
            after = self.js(f"[...Array(13).keys()].map(s => held(s,{base + 1},13))")
            self.assertEqual(sum(a != b for a, b in zip(got, after)), 1)

    def test_the_window_of_the_game(self):
        def started(windows, **g):
            w = self.js(f"started({json.dumps(windows)},['old'],{json.dumps(game('g', **g))},w => w.game,w => w.app_id)")
            return w and w["raw_id"]
        old, steam, play = {"raw_id": "old", "app_id": "other", "game": True}, {"raw_id": "1", "app_id": "steam"}, {"raw_id": "2", "app_id": "steam_app_7", "game": True}
        self.assertIsNone(started([old, steam], steamId="7"))
        self.assertEqual(started([old, steam, play], steamId="7"), "2")
        self.assertEqual(started([{**play, "raw_id": "old"}], steamId="7"), "old")
        self.assertEqual(started([steam, {"raw_id": "3", "app_id": "mygame"}], source="own"), "3")
        self.assertIsNone(started([steam, {"raw_id": "3", "app_id": "mygame"}], source="epic"))


if __name__ == "__main__":
    unittest.main()
