#!/usr/bin/env python3
"""What takes the room on the disks, by kinds of files (scripts/disk-kinds.py)."""
from __future__ import annotations

import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path

SHELL = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("disk_kinds", SHELL / "scripts/disk-kinds.py")
dk = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dk)

K = 1024


class Kinds(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.top = Path(self.tmp.name) / "disk"
        self.top.mkdir()
        self.state = Path(self.tmp.name) / "state.json"

    def put(self, name, kb):
        p = self.top / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_bytes(os.urandom(kb * K))
        return p

    def walk(self, games=(), stops=(), **more):
        c = dk.Count([("/dev/a", str(self.top))], {str(self.top / g) for g in games}, {str(self.top / s) for s in stops},
                     {str(self.top / "usr")}, self.state)
        self.assertTrue(c.run(**more))
        return c.sums["/dev/a"]

    def near(self, got, kb):
        self.assertAlmostEqual(got, kb * K, delta=40 * K)

    def test_files_go_by_their_kind(self):
        self.put("home/a/Videos/film.MKV", 300)
        self.put("home/a/p/photo.jpg", 200)
        self.put("home/a/m/song.flac", 150)
        self.put("home/a/d/book.pdf", 100)
        self.put("home/a/x.bin", 120)
        self.put("usr/lib/big.so", 250)
        self.put("usr/share/intro.mp4", 50)       # the system's own film is the system
        s = self.walk()
        for kind, kb in (("video", 300), ("photo", 200), ("music", 150), ("docs", 100), ("rest", 120), ("system", 300)):
            self.near(s[kind], kb)

    def test_a_game_is_all_its_folder(self):
        self.put("games/one/intro.mp4", 200)
        self.put("games/one/data.pak", 200)
        self.put("lib/steamapps/common/two/a.jpg", 100)
        s = self.walk(games=["games/one"])
        self.near(s["games"], 500)
        self.assertNotIn("video", s)

    def test_links_count_once_and_are_not_followed(self):
        a = self.put("a.mp4", 200)
        os.link(a, self.top / "b.mp4")
        outside = Path(self.tmp.name) / "outside"
        outside.mkdir()
        (outside / "c.mp4").write_bytes(os.urandom(300 * K))
        (self.top / "out").symlink_to(outside)
        self.near(self.walk()["video"], 200)

    def test_other_disks_and_snapshots_stay_out(self):
        self.put("mnt/usb/film.mp4", 300)
        self.put(".snapshots/1/film.mp4", 300)
        self.put("film.mp4", 100)
        self.near(self.walk(stops=["mnt/usb"])["video"], 100)

    def test_a_broken_off_count_goes_on(self):
        for i in range(30):
            self.put(f"d{i}/f.mp4", 20)
        c = dk.Count([("/dev/a", str(self.top))], set(), set(), set(), self.state)
        seen = []
        self.assertFalse(c.run(stop=lambda: seen.append(1) or len(seen) > 12))
        saved = json.loads(self.state.read_text())
        self.assertTrue(saved["left"])
        self.near(self.walk()["video"], 600)
        self.assertFalse(self.state.exists())

    def test_a_spoiled_state_starts_over(self):
        self.put("film.mp4", 100)
        for bad in ("{", "[]", '{"left": 5}', '{"left": [["x"]], "sums": {}, "links": [], "at": 9e18, "key": "?"}'):
            self.state.write_text(bad)
            self.near(self.walk()["video"], 100)

    def test_a_part_of_the_system_mounted_apart_is_the_system(self):
        self.put("usr/log/a.txt", 100)
        c = dk.Count([("/dev/a", str(self.top / "usr/log"))], set(), set(), {str(self.top / "usr")}, self.state)
        c.run()
        self.near(c.sums["/dev/a"]["system"], 100)

    def test_mounts(self):
        text = "\n".join([
            "1 0 0:35 /@ / rw - btrfs /dev/n2 rw",
            "2 0 0:35 /@home /home rw - btrfs /dev/n2 rw",
            "3 0 0:35 / /mnt/all rw - btrfs /dev/n2 rw",              # the whole volume once more
            "4 0 0:35 /@home/x /srv/bind rw - btrfs /dev/n2 rw",       # a part of it bound elsewhere
            "5 0 8:1 / /run/media/me/My\\040Disk rw - ext4 /dev/sdb1 rw",
            "6 0 0:5 / /proc rw - proc proc rw",
            "7 0 8:9 / /boot rw - vfat /dev/n1 rw",
            "8 0 0:50 / /net rw - nfs4 host:/x rw"])
        roots, stops = dk.mounts(text)
        self.assertEqual(roots, [("/dev/n2", "/"), ("/dev/n2", "/home"), ("/dev/sdb1", "/run/media/me/My Disk")])
        self.assertIn("/mnt/all", stops)
        self.assertIn("/proc", stops)


if __name__ == "__main__":
    unittest.main()
