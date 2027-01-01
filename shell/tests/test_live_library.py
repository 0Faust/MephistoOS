#!/usr/bin/env python3
"""scripts/live_library.py: the list of live wallpapers, their stills, the Frame Rust handover."""
from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import live_library as lib  # noqa: E402


class Library(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        env = mock.patch.dict(os.environ, {"HOME": tmp.name, "XDG_CONFIG_HOME": tmp.name + "/.config"})
        env.start()
        self.addCleanup(env.stop)
        self.shop = self.home / ".local/share/Steam/steamapps/workshop/content/431960"
        self.shop.mkdir(parents=True)

    def wall(self, wid, project, root=None, **files):
        d = (root or self.shop) / wid
        d.mkdir(parents=True)
        (d / "project.json").write_text(project if isinstance(project, str) else json.dumps(project))
        for name, text in files.items():
            (d / name.replace("_", ".")).write_text(text)
        return d

    def items(self):
        return {i["id"]: i for i in lib.library()}

    def test_types_and_titles(self):
        self.wall("1", {"type": "scene", "title": "A"})
        self.wall("2", {"type": "Scene", "title": "B\n\x07 b"})
        self.wall("3", {"type": "video", "file": "v.mp4", "title": ""})
        self.wall("4", {"type": "web", "title": "W"})
        self.wall("5", {"type": "application", "title": "X"})
        got = self.items()
        self.assertEqual(set(got), {"1", "2", "3", "4"})
        self.assertEqual(got["2"]["type"], "scene")
        self.assertEqual(got["2"]["title"], "B b")
        self.assertEqual(got["3"]["title"], "3")

    def test_broken_projects_do_not_hide_the_others(self):
        self.wall("1", "{not json")
        self.wall("2", "[1, 2]")
        self.wall("3", "[" * 200000)
        (self.shop / "4").mkdir()
        self.wall("5", {"type": "scene", "title": 7, "preview": {"a": 1}})
        self.assertEqual(set(self.items()), {"5"})

    def test_preset_with_and_without_its_base(self):
        self.wall("10", {"type": "web", "title": "base"})
        self.wall("11", {"dependency": "10", "preset": {}, "title": "p"})
        self.wall("12", {"dependency": "99", "preset": {}, "title": "q"})
        got = self.items()
        self.assertEqual((got["11"]["type"], got["11"]["playable"]), ("web", True))
        self.assertEqual((got["12"]["playable"], got["12"]["reason"]), (False, "base"))

    def test_preview_stays_inside_the_folder(self):
        (self.home / "secret.png").write_text("x")
        self.wall("1", {"type": "scene", "preview": "../../../../../../../../secret.png"})
        self.assertEqual(self.items()["1"]["preview"], "")

    def test_other_steam_libraries(self):
        other = self.home / "disk"
        (self.shop.parents[2] / "libraryfolders.vdf").write_text(f'"libraryfolders" {{ "1" {{ "path" "{other}" }} }}')
        self.wall("7", {"type": "scene"}, root=other / "steamapps/workshop/content/431960")
        self.assertIn("7", self.items())

    def test_scene_still_is_rendered_by_the_engine(self):
        d = self.wall("1", {"type": "scene", "title": "A"})
        engine = self.home / ".local/opt/frame-rust"
        (engine / "lib").mkdir(parents=True)
        (engine / "lib/libmpv.so.2").write_text("")
        (engine / "frame-tools").write_text("#!/bin/sh\n")
        (engine / "frame-tools").chmod(0o755)
        calls = []

        def run(cmd, env=None, timeout=0):
            calls.append((cmd, env))
            Path(cmd[cmd.index("--out") + 1]).write_bytes(b"png")
            return True
        item = lib.prepare(d, "1920x1080", run)
        own = self.home / ".local/share/mephistoos/live-engine/3.9.0"
        self.assertEqual(calls[0][0][:2], [str(own / "frame-tools"), "render-scene"])
        self.assertEqual(calls[0][0][-2:], ["--size", "1920x1080"])
        self.assertEqual(calls[0][1]["FRAME_MPV_DLL"], str(own / "lib/libmpv.so.2"))
        self.assertEqual(Path(item["still"]).read_bytes(), b"png")
        meta = json.loads(Path(item["still"]).with_name("live.json").read_text())
        self.assertEqual((meta["source"], meta["type"], meta["title"]), (str(d), "scene", "A"))
        self.assertEqual([p.name for p in Path(item["still"]).parent.glob("*.tmp*")], [])

    def test_still_falls_back_to_the_preview(self):
        d = self.wall("1", {"type": "web", "preview": "p.jpg"}, p_jpg="x")

        def run(cmd, env=None, timeout=0):
            self.assertIn(str((d / "p.jpg").resolve()), cmd)
            Path(cmd[-1]).write_bytes(b"png")
            return True
        self.assertTrue(Path(lib.prepare(d, "800x600", run)["still"]).is_file())

    def test_own_video_is_listed_after_it_was_put_up_and_marked_when_gone(self):
        v = self.home / "моё видео.MP4"
        v.write_text("v")

        def run(cmd, env=None, timeout=0):
            Path(cmd[-1]).write_bytes(b"png")
            return True
        item = lib.prepare(v, "800x600", run)
        self.assertTrue(item["id"].startswith("file-"))
        self.assertTrue(self.items()[item["id"]]["playable"])
        v.unlink()
        got = self.items()[item["id"]]
        self.assertEqual((got["playable"], got["reason"], got["still"]), (False, "gone", item["still"]))

    def test_a_lost_still_is_made_again(self):
        def run(cmd, env=None, timeout=0):
            Path(cmd[-1]).write_bytes(b"png")
            return True
        d = self.wall("1", {"type": "web", "preview": "p.jpg"}, p_jpg="x")
        still = Path(lib.prepare(d, "800x600", run)["still"])
        still.unlink()
        self.assertTrue(Path(lib.remake(still, "800x600", run)["still"]).is_file())
        still.unlink()
        still.with_name("live.json").unlink()
        self.assertTrue(Path(lib.remake(still, "800x600", run)["still"]).is_file())
        with self.assertRaises(ValueError):
            lib.remake(self.home / "x/still.png", "800x600", run)

    def test_remove(self):
        ran = []

        def run(cmd, env=None, timeout=0):
            if cmd[0] == "gio":
                ran.append(cmd[3:])
                for f in cmd[3:]:
                    Path(f).unlink()
            else:
                Path(cmd[-1]).write_bytes(b"png")
            return True
        # a downloaded one: the video and its picture go to the trash, the still is forgotten
        down = lib.live_dir() / "downloads"
        down.mkdir(parents=True)
        (down / "a.mp4").write_text("v")
        (down / "a.jpg").write_text("p")
        got = lib.prepare(down / "a.mp4", "800x600", run)
        lib.remove(got["id"], run)
        self.assertEqual(ran, [[str(down / "a.mp4"), str(down / "a.jpg")]])
        self.assertNotIn(got["id"], self.items())
        self.assertFalse(Path(got["still"]).parent.exists())
        # one's own video only leaves the list
        own = self.home / "own.mp4"
        own.write_text("v")
        got = lib.prepare(own, "800x600", run)
        lib.remove(got["id"], run)
        self.assertTrue(own.is_file())
        self.assertNotIn(got["id"], self.items())
        # Steam's stays while it is subscribed to, and can be forgotten once it is gone
        d = self.wall("7", {"type": "video", "file": "v.mp4"}, v_mp4="v")
        lib.prepare(d, "800x600", run)
        with self.assertRaises(ValueError):
            lib.remove("7", run)
        self.assertTrue((d / "v.mp4").is_file())
        (d / "v.mp4").unlink()
        (d / "project.json").unlink()
        d.rmdir()
        lib.remove("7", run)
        self.assertEqual(self.items(), {})
        self.assertEqual(len(ran), 1)
        for bad in ("../x", "nope"):
            with self.assertRaises(ValueError):
                lib.remove(bad, run)

    def test_a_failed_trash_keeps_everything(self):
        down = lib.live_dir() / "downloads"
        down.mkdir(parents=True)
        (down / "a.mp4").write_text("v")
        wid = next(iter(self.items()))
        with self.assertRaises(ValueError):
            lib.remove(wid, lambda *a, **k: False)
        self.assertIn(wid, self.items())

    def test_no_still_at_all_is_an_error(self):
        d = self.wall("1", {"type": "scene"})
        with self.assertRaises(ValueError):
            lib.prepare(d, "800x600", lambda *a, **k: False)
        with self.assertRaises(ValueError):
            lib.prepare(d, "800x600; rm", lambda *a, **k: True)

    def test_release_takes_the_app_out_of_the_login_start(self):
        entry = self.home / ".config/autostart" / lib.AUTOSTART_ID
        entry.parent.mkdir(parents=True)
        entry.write_text("[Desktop Entry]\nType=Application\nName=f\nExec=frame-rust\n")
        with mock.patch.object(lib, "foreign_pids", return_value=[]):
            self.assertEqual(lib.foreign(), {"running": False, "autostart": True})
            self.assertEqual(lib.release(), {"running": False, "autostart": False})
        self.assertIn("Exec=frame-rust", entry.read_text())


    def test_what_hears_music(self):
        self.wall("1", {"type": "scene", "general": {"supportsaudioprocessing": True}})
        self.wall("2", {"type": "scene", "general": {"supportsaudioprocessing": False}})
        self.wall("3", {"type": "scene", "general": [1]})
        self.wall("4", {"dependency": "1", "title": "preset"})
        self.assertEqual({k: i["music"] for k, i in self.items().items()}, {"1": True, "2": False, "3": False, "4": True})

    def test_what_is_playing_is_there_with_the_engine(self):
        self.assertNotIn("music", self.items())
        d = self.home / ".local/opt/frame-rust"
        d.mkdir(parents=True)
        (d / "frame-tools").write_text("")
        (d / "frame-tools").chmod(0o755)
        self.assertEqual(lib.library()[0]["id"], "music")
        self.assertTrue(lib.MUSIC_PICTURE.is_file())

        def run(cmd, env=None):
            Path(cmd[-1]).write_bytes(b"png")
            return True
        made = lib.prepare(Path("music:"), "1920x1080", run)
        self.assertTrue(made["still"].endswith("/live/music/still.png"))
        self.assertEqual(json.loads(Path(made["still"]).with_name("live.json").read_text())["source"], "music:")
        self.assertEqual([i["id"] for i in lib.library()], ["music"])
        self.assertEqual(lib.remake(Path(made["still"]), "1920x1080", run)["id"], "music")
        with self.assertRaises(ValueError):
            lib.remove("music")

    def test_a_youtube_id_stays_out_of_the_title(self):
        d = self.home / ".local/share/mephistoos/live/downloads"
        d.mkdir(parents=True)
        (d / "Night city [abcdefghi-_].mp4").write_text("x")
        self.assertEqual([i["title"] for i in lib.library()], ["Night city"])


if __name__ == "__main__":
    unittest.main()
