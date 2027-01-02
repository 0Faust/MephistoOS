"""The game library's list: every store from samples, a broken one never takes the others along."""
from __future__ import annotations

import json
import os
import sqlite3
import struct
import tempfile
import unittest
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/game-library.py"


def load(home: Path):
    """the script in a home of its own; the caller keeps the environment (Base.at)"""
    spec = spec_from_file_location("game_library", SCRIPT)
    m = module_from_spec(spec)
    spec.loader.exec_module(m)
    assert m.HOME == home
    return m


def put(path: Path, text) -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(text, bytes):
        path.write_bytes(text)
    else:
        path.write_text(text if isinstance(text, str) else json.dumps(text), encoding="utf-8")
    return path


def shard(apps: dict[int, tuple[str, str]]) -> bytes:
    """Steam's appcache/appinfo/appinfo_XX.vdf: a table, the key names, then the records"""
    keys = ["appinfo", "appid", "common", "name", "type"]
    strings = b"\0".join(k.encode() for k in keys) + b"\0"
    def key(k):
        return struct.pack("<I", keys.index(k))
    table, data = b"", b""
    for appid, (name, kind) in apps.items():
        rec = bytes(20) + b"\x00" + key("appinfo") + b"\x02" + key("appid") + struct.pack("<I", appid) + b"\x00" + key("common")
        rec += b"\x01" + key("name") + name.encode() + b"\0" + b"\x01" + key("type") + kind.encode() + b"\0" + b"\x08\x08\x08"
        table += struct.pack("<4I", appid, len(data), len(rec), 0x40) + bytes(64)
        data += rec
    return struct.pack("<11I", 0x0756442A, 1, 0, 256, len(apps), len(table), len(keys), len(strings), len(data), 0, 0) + table + strings + data


def manifest(appid, name):
    return '"AppState"\n{\n"appid" "%s"\n"name" "%s"\n"StateFlags" "4"\n"installdir" "%s"\n}\n' % (appid, name, name)


class Base(unittest.TestCase):
    def at(self, home):
        """only this home for the rest of the test: the real one must not show through"""
        p = mock.patch.dict(os.environ, {"HOME": str(home), "STEAM_ROOT": str(home / "steam")})
        p.start()
        self.addCleanup(p.stop)
        for k in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "MEPHISTO_STATE_DIR"):
            os.environ.pop(k, None)
        return home

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = self.at(Path(tmp.name))
        self.steam = self.home / "steam"
        put(self.steam / "steamapps/appmanifest_10.acf", manifest(10, "Ten"))
        put(self.steam / "steamapps/appmanifest_11.acf", manifest(11, "Proton Experimental"))
        put(self.steam / "steamapps/appmanifest_431960.acf", manifest(431960, "Wallpaper Engine"))
        put(self.steam / "userdata/5/config/localconfig.vdf", '''"UserLocalConfigStore" { "Software" { "Valve" { "Steam" { "apps" {
            "10" { "LastPlayed" "1000" "Playtime" "125" "Playtime2wks" "30" }
            "20" { "LastPlayed" "900" "Playtime" "60" }
            "21" { "LastPlayed" "900" "Playtime" "60" }
            "22" { "LastPlayed" "900" "Playtime" "60" }
            "23" { "LastPlayed" "0" } } } } } }''')
        put(self.steam / "appcache/appinfo/appinfo_00.vdf", shard({20: ("Twenty: Игра", "Game"), 21: ("A Tool", "Tool"), 23: ("Never played", "Game")}))
        cache = self.steam / "appcache/librarycache"
        put(cache / "10/aa/library_capsule.jpg", b"c")
        put(cache / "10/bb/library_hero.jpg", b"h")
        put(cache / "10/bb/library_hero_blur.jpg", b"h")
        put(cache / "20/library_600x900.jpg", b"c")
        self.heroic = self.home / ".config/heroic"

    def epic(self, *extra):
        return {"library": [
            {"app_name": "aaa", "title": "Epic One", "is_installed": False, "runner": "legendary", "install": {"is_dlc": False},
             "art_square": "https://cdn1.epicgames.com/item/one-square", "art_cover": "https://cdn1.epicgames.com/item/one-wide", "store_url": "https://www.epicgames.com/one"},
            {"app_name": "bbb", "title": "Epic One Soundtrack", "install": {"is_dlc": True}},
            {"app_name": "ccc", "title": "Epic Two", "is_installed": True, "runner": "legendary", "install": {"is_dlc": False, "install_path": "/games/two"}, "art_square": "http://evil.example/x"},
            *extra]}

    def games(self, m=None):
        out = (m or load(self.home)).listing()
        self.out = out
        return {g["id"]: g for g in out["games"]}


class Steam(Base):
    def test_installed_with_time_and_art(self):
        g = self.games()["steam:10"]
        self.assertEqual((g["name"], g["installed"], g["minutes"], g["twoWeeks"], g["last"], g["steamId"]), ("Ten", True, 125, 30, 1000, "10"))
        self.assertTrue(g["cover"].endswith("library_capsule.jpg") and g["hero"].endswith("library_hero.jpg"))
        self.assertEqual(g["run"], ["steam", "steam://rungameid/10"])

    def test_tools_are_not_games(self):
        self.assertEqual([i for i in self.games() if i in ("steam:11", "steam:431960", "steam:21")], [])

    def test_played_once_and_gone_keeps_its_name(self):
        g = self.games()["steam:20"]
        self.assertEqual((g["name"], g["installed"], g["run"]), ("Twenty: Игра", False, ["steam", "steam://install/20"]))

    def test_no_name_or_never_played_is_left_out(self):
        self.assertFalse({"steam:22", "steam:23"} & set(self.games()))

    def test_a_cut_shard_is_skipped(self):
        put(self.steam / "appcache/appinfo/appinfo_00.vdf", shard({20: ("Twenty", "Game")})[:90])
        self.assertIn("steam:10", self.games())


class Heroic(Base):
    def test_the_library(self):
        put(self.heroic / "store_cache/legendary_library.json", self.epic())
        put(self.heroic / "store/timestamp.json", {"aaa": {"lastPlayed": "2026-12-23T08:58:58.925Z", "totalPlayed": 105}})
        g = self.games()
        self.assertEqual((g["epic:aaa"]["installed"], g["epic:aaa"]["minutes"]), (False, 105))
        self.assertEqual(g["epic:aaa"]["last"], 1798016338)
        self.assertEqual(g["epic:aaa"]["run"], ["heroic", "heroic://launch/legendary/aaa"])
        self.assertTrue(g["epic:aaa"]["coverUrl"].startswith("https://cdn1.epicgames.com/item/one-square"))
        self.assertEqual((g["epic:ccc"]["installed"], g["epic:ccc"]["dir"]), (True, "/games/two"))
        self.assertNotIn("epic:bbb", g)

    def test_soundtracks_and_playtests_sold_as_games(self):
        names = ["Q.U.B.E. 2 Soundtrack", "Off The Grid - Pioneers Playtest", "Chivalry 2 - Public Testing", "Death Stranding Content", "Contented Cat"]
        put(self.heroic / "store_cache/legendary_library.json", {"library": [{"app_name": str(i), "title": n} for i, n in enumerate(names)]})
        self.assertEqual([g["name"] for g in self.games().values() if g["source"] == "epic"], ["Contented Cat"])

    def test_only_epics_own_pictures(self):
        put(self.heroic / "store_cache/legendary_library.json", self.epic())
        self.assertEqual(self.games()["epic:ccc"]["coverUrl"], "")
        m = load(self.home)
        self.assertFalse(m.allowed("https://cdn1.epicgames.com.evil.example/a"))
        self.assertFalse(m.allowed("http://cdn1.epicgames.com/a"))
        self.assertTrue(m.allowed("https://cdn1.epicgames.com/a"))

    def test_gog_shows_too_and_its_art_stays_offline(self):
        put(self.heroic / "store_cache/gog_library.json", {"games": [{"app_name": "7", "title": "Gog", "runner": "gog", "is_installed": True, "art_square": "https://images.gog.com/a"}]})
        g = self.games()["gog:7"]
        self.assertEqual((g["coverUrl"], g["run"]), ("", ["heroic", "heroic://launch/gog/7"]))

    def test_broken_files_leave_the_rest(self):
        for bad in ("{", "[]", '{"library": 5}', '{"library": [5, {"title": null}, {"app_name": "x"}]}'):
            put(self.heroic / "store_cache/legendary_library.json", bad)
            self.assertIn("steam:10", self.games(), bad)


class Others(Base):
    def test_faugus(self):
        put(self.home / ".local/share/faugus-launcher/games.json", [{"gameid": "f1", "title": "Faugus One", "playtime": 120, "path": "/g/one/a.bin"}, {"gameid": ""}])
        put(self.home / ".local/share/faugus-launcher/covers/f1.png", b"c")
        g = self.games()["faugus:f1"]
        self.assertEqual((g["name"], g["dir"], g["run"]), ("Faugus One", "/g/one", ["faugus-launcher", "--game", "f1"]))
        self.assertTrue(g["cover"].endswith("f1.png"))

    def test_lutris(self):
        db = self.home / ".local/share/lutris/pga.db"
        db.parent.mkdir(parents=True)
        con = sqlite3.connect(db)
        con.execute("create table games (id integer, name text, slug text, installed integer, lastplayed integer, playtime real, directory text)")
        con.executemany("insert into games values (?,?,?,?,?,?,?)", [(1, "Epic Games Store", "epic-games-store", 1, 0, 0, ""), (2, "Lut", "lut", 1, 500, 1.5, "/g/lut"), (3, "Gone", "gone", 0, 0, 0, "")])
        con.commit()
        con.close()
        g = self.games()
        self.assertEqual((g["lutris:2"]["minutes"], g["lutris:2"]["run"]), (90, ["lutris", "lutris:rungameid/2"]))
        self.assertFalse({"lutris:1", "lutris:3"} & set(g))

    def test_nothing_at_all(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(load(self.at(Path(d))).listing()["games"], [])

    def test_the_frames_are_the_median(self):
        put(self.home / ".local/state/mephistoos/game-frames.json", {"steam_app_10": [[1, 100, 60], [2, 120, 80], [3, 10, 5]], "bad": 4})
        self.games()
        self.assertEqual(self.out["frames"], {"steam_app_10": {"fps": 100, "low": 60}})


if __name__ == "__main__":
    unittest.main()
