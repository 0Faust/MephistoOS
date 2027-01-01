#!/usr/bin/env python3
"""scripts/live_sources.py: what the Workshop and MotionBGS answer, downloads, waiting for Steam."""
from __future__ import annotations

import contextlib
import hashlib
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import live_library as lib  # noqa: E402
import live_sources as src  # noqa: E402


def workshop(results, pages=3):
    query = {"queries": [{"queryKey": ["other"], "state": {"data": None}},
                         {"queryKey": ["workshop_browse", {}], "state": {"data": {"total_pages": pages, "results": results}}}]}
    data = json.dumps({"renderContext": {"queryData": json.dumps(query)}})
    return f'<html><script type="application/json" id="valve-ssr-data" nonce="x">{data}</script>'


def found(wid="1", tags=("Scene",), **more):
    return {"publishedfileid": wid, "title": "T", "tags": [{"tag": t} for t in tags], "file_size": "100",
            "preview_url": "https://x/y", "content_descriptorids": [], **more}


CARD = ('<a title="Blue Car live wallpaper" href=/blue-car> <figure><img src=/i/c/364x205/media/74/blue-car.jpg width=364>'
        '</figure> <span class=ttl>Blue &amp; Car</span> <span class=frm> 4K </span> </a>')


class Base(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        env = mock.patch.dict(os.environ, {"HOME": tmp.name, "MEPHISTO_CACHE_DIR": tmp.name + "/cache"})
        env.start()
        self.addCleanup(env.stop)

    def said(self, run, *args):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            run(*args)
        return [json.loads(line) for line in out.getvalue().splitlines()]


class Steam(Base):
    def ask(self, text, *args):
        with mock.patch.object(src, "page", return_value=(text, "")) as page:
            return src.steam(*args), page.call_args[0][0]

    def test_items_and_pages(self):
        r, url = self.ask(workshop([found(tags=("Wallpaper", "Scene", "1920 x 1080"), children=[{"a": 1}])]), "a b&c", "scene", "2")
        self.assertEqual((r["next"], r["items"][0]["type"], r["items"][0]["picture"], r["items"][0]["needs"]), ("3", "scene", "1920×1080", True))
        for part in ("searchtext=a+b%26c", "p=2", "Scene", "Everyone"):
            self.assertIn(part, url)
        self.assertEqual(self.ask(workshop([found()]), "", "", "3")[0]["next"], "")

    def test_programs_adult_and_banned_are_left_out(self):
        r, _ = self.ask(workshop([found("1", ("Application",)), found("2", content_descriptorids=[1]), found("3", banned=True),
                                  found("../4"), found("5", preview_url="file:///etc/passwd")]), "", "", "")
        self.assertEqual([(i["id"], i["preview"]) for i in r["items"]], [("5", "")])

    def test_another_page_is_an_error_not_an_empty_list(self):
        for text in ("", "<html>sign in</html>", '<script id="valve-ssr-data">{bad</script>', '<script id="valve-ssr-data">{}</script>',
                     workshop([found(file_size="many")])):
            with self.assertRaisesRegex(src.Trouble, "changed"):
                self.ask(text, "", "", "")


class Motion(Base):
    def ask(self, text, *args):
        with mock.patch.object(src, "page", return_value=(text, "")) as page:
            return src.motionbgs(*args), page.call_args[0][0]

    def test_cards_and_next(self):
        r, url = self.ask(f"<title>motionbgs</title>{CARD}{CARD}<a href=/other>x</a><a href=/tag:car/2/>2</a>", "blue car", "", "")
        self.assertEqual(len(r["items"]), 1)
        i = r["items"][0]
        self.assertEqual((i["id"], i["title"], i["slug"], i["picture"], r["next"]), ("mb-74", "Blue & Car", "blue-car", "4K", "/tag:car/2/"))
        self.assertTrue(url.endswith("/search?q=blue+car"))
        r, url = self.ask(f"{CARD}<a href=/tag:car/2/>", "", "", "/tag:car/2/")
        self.assertEqual((r["next"], url), ("", "https://motionbgs.com/tag:car/2/"))

    def test_next_cannot_lead_elsewhere(self):
        for bad in ("//evil.com/2/", "@evil.com/2/", "/../2/", "/2/?x"):
            with self.assertRaises(src.Trouble):
                self.ask(CARD, "", "", bad)


class Download(Base):
    def setUp(self):
        super().setUp()
        test = self

        class H(BaseHTTPRequestHandler):
            def do_GET(self):
                code, kind, size, body = test.answer.get(self.path, (404, "text/html", 0, b""))
                self.send_response(code)
                self.send_header("Content-Type", kind)
                self.send_header("Content-Length", str(size or len(body)))
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_):
                pass
        server = HTTPServer(("127.0.0.1", 0), H)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        motion = mock.patch.object(src, "MOTION", f"http://127.0.0.1:{server.server_port}")
        motion.start()
        self.addCleanup(motion.stop)

    def left(self):
        return sorted(p.name for p in src.downloads().glob("*")) if src.downloads().is_dir() else []

    def test_4k_falls_back_to_hd_and_is_in_the_library(self):
        self.answer = {"/dl/hd/74/": (200, "video/mp4", 0, b"v" * 500000)}
        src.thumb_dir().mkdir(parents=True)
        src.thumb_path("mb-74").write_bytes(b"j")
        done = self.said(src.get, "mb-74", "blue-car", "4k")[-1]
        self.assertEqual(self.left(), ["Blue Car.jpg", "Blue Car.mp4"])
        item = {i["id"]: i for i in lib.library()}[done["id"]]
        self.assertEqual((item["source"], item["title"]), (done["source"], "Blue Car"))
        self.assertTrue(item["preview"].endswith("Blue Car.jpg"))

    def test_nothing_is_left_of_a_failed_one(self):
        for answer, error in (((200, "text/html", 0, b"<html>"), "site"), ((200, "video/mp4", 900, b"short"), "offline"),
                              ((500, "text/html", 0, b""), "site"), ((200, "video/mp4", src.VIDEO_MAX + 1, b"x"), "site")):
            self.answer = {"/dl/hd/74/": answer}
            self.assertEqual(self.said(src.main, ["get", "mb-74", "blue-car", "hd"])[-1], {"event": "error", "error": error})
            self.assertEqual(self.left(), [])

    def test_full_disk(self):
        self.answer = {"/dl/hd/74/": (200, "video/mp4", 0, b"v" * 100)}
        with mock.patch.object(src.shutil, "disk_usage", return_value=mock.Mock(free=10)):
            self.assertEqual(self.said(src.main, ["get", "mb-74", "blue-car", "hd"])[-1]["error"], "disk")

    def test_names_stay_in_the_folder(self):
        self.answer = {}
        for wid, slug in (("mb-74", "../x"), ("mb-74", "a/b"), ("mb-x", "a"), ("mb-74", "")):
            with self.assertRaises(ValueError):
                src.get(wid, slug, "hd")


class Thumbs(Base):
    def test_first_frame_of_a_cut_gif(self):
        from PIL import Image
        frames = [Image.effect_noise((300, 300), 90).convert("P") for _ in range(6)]
        b = io.BytesIO()
        frames[0].save(b, "GIF", save_all=True, append_images=frames[1:])
        out = self.home / "t.jpg"
        self.assertTrue(src.first_frame(b.getvalue()[:len(b.getvalue()) // 3], out))
        self.assertFalse(src.first_frame(b.getvalue()[:900], self.home / "u.jpg"))
        self.assertFalse(src.first_frame(b"<html>", self.home / "u.jpg"))
        self.assertEqual([p.name for p in self.home.iterdir()], ["t.jpg"])


class Wait(Base):
    def test_only_when_steam_says_installed(self):
        apps = self.home / ".local/share/Steam/steamapps"
        folder = apps / "workshop/content/431960/77"
        folder.mkdir(parents=True)
        (folder / "project.json").write_text('{"title": "W", "type": "scene"}')
        acf = apps / "workshop/appworkshop_431960.acf"
        details = '"WorkshopItemDetails"\n{\n"77"\n{\n"manifest" "1"\n}\n}\n'
        acf.write_text('"AppWorkshop"\n{\n"WorkshopItemsInstalled"\n{\n"5"\n{\n"size" "1"\n}\n}\n' + details + "}")
        self.assertEqual(self.said(src.wait, ["77"], 0.01, 0.05), [])
        acf.write_text('"AppWorkshop"\n{\n"WorkshopItemsInstalled"\n{\n"5"\n{\n"size" "1"\n}\n"77"\n{\n"size" "1"\n}\n}\n' + details + "}")
        self.assertEqual(self.said(src.wait, ["77", "bad", "77"], 0.01, 5),
                         [{"event": "arrived", "id": "77", "title": "W", "source": str(folder)}])



FAKE = r'''#!/usr/bin/env python3
import json, os, sys, time
a = sys.argv[1:]
home = os.environ["HOME"]
with open(home + "/calls", "a") as f: f.write(json.dumps(a) + "\n")
mode = open(home + "/mode").read() if os.path.exists(home + "/mode") else ""
if mode == "refused": sys.exit("ERROR: [youtube] Sign in to confirm")
if mode == "offline": sys.exit("ERROR: Failed to resolve www.youtube.com")
v = lambda i, **k: {"id": i, "title": "T/ " + i, "duration": 60, "channel": "C", "filesize_approx": 100, **k}
if "-J" in a:
    q = a[-1]
    print(json.dumps({"entries": [v("a" * 11), v("b" * 11, duration=7200), v("c" * 11, live_status="is_live"), v("short"), None]}
                     if q.startswith("ytsearch") else v(q[-11:], duration=7200 if q.endswith("b") else 60)))
else:
    d = a[a.index("-P") + 1]
    if mode == "slow":
        open(d + "/video.mp4.part", "w").write("x" * 50)
        time.sleep(30)
    open(d + "/video.mp4", "w").write("x")
'''


class YouTube(Base):
    def setUp(self):
        super().setUp()
        self.exe = lib.own_tool()
        self.exe.parent.mkdir(parents=True)
        self.exe.write_text(FAKE)
        self.exe.chmod(0o755)
        which = mock.patch.object(src.shutil, "which", return_value=None)
        which.start()
        self.addCleanup(which.stop)
        room = mock.patch.object(src.shutil, "disk_usage", return_value=mock.Mock(free=10 ** 12))
        room.start()
        self.addCleanup(room.stop)

    def calls(self):
        return [json.loads(line) for line in (self.home / "calls").read_text().splitlines()]

    def test_links(self):
        for link in ("https://www.youtube.com/watch?v=abcdefghi-_&t=3", "youtu.be/abcdefghi-_?si=x", "https://m.youtube.com/shorts/abcdefghi-_",
                     "https://www.youtube.com/watch?app=x&v=abcdefghi-_"):
            self.assertEqual(src.video_id(link), "abcdefghi-_", link)
        for other in ("pixel city", "https://evil.com/watch?v=abcdefghi-_", "https://youtube.com/@name", "https://youtu.be/abcdefghi-_x"):
            self.assertEqual(src.video_id(other), "", other)

    def test_search_leaves_streams_out(self):
        r = src.youtube("city; rm -rf", "", "24")
        self.assertEqual([(i["slug"], i["picture"], i["long"]) for i in r["items"]], [("a" * 11, "1:00", False), ("b" * 11, "2:00:00", True)])
        call = self.calls()[0]
        self.assertEqual(call[-2:], ["--", "ytsearch48:city; rm -rf"])
        self.assertIn("25-48", call)
        self.assertIn("--ignore-config", call)

    def test_download_and_a_piece_of_a_long_one(self):
        self.said(src.get, "yt-" + "a" * 11, "x", "hd")
        self.assertNotIn("--download-sections", self.calls()[-1])
        said = self.said(src.get, "yt-" + "b" * 11, "x", "4k")
        call = self.calls()[-1]
        self.assertEqual(call[call.index("--download-sections") + 1], "*30-210")
        self.assertIn("res:2160", call[call.index("-S") + 1])
        self.assertEqual(Path(said[-1]["source"]).name, f"T {'b' * 11} [{'b' * 11}].mp4")
        before = len(self.calls())
        self.assertEqual(self.said(src.get, "yt-" + "b" * 11, "x", "hd")[-1]["source"], said[-1]["source"])
        self.assertEqual(len(self.calls()), before)     # it is there already
        with self.assertRaises(ValueError):
            src.get("yt-../../etc", "x", "hd")

    def test_troubles(self):
        for mode, word in (("refused", "oldtool"), ("offline", "offline")):
            (self.home / "mode").write_text(mode)
            with self.assertRaisesRegex(src.Trouble, word):
                src.youtube("x", "", "")
            with self.assertRaisesRegex(src.Trouble, word):
                src.get("yt-" + "a" * 11, "x", "hd")
        self.exe.unlink()
        with self.assertRaisesRegex(src.Trouble, "notool"):
            src.youtube("x", "", "")

    def test_cancelled_leaves_nothing(self):
        (self.home / "mode").write_text("slow")
        script = Path(src.__file__)
        p = subprocess.Popen([sys.executable, str(script), "get", "yt-" + "a" * 11, "x", "hd"], stdout=subprocess.PIPE, text=True,
                             env={**os.environ, "PATH": "/nowhere:" + os.path.dirname(sys.executable)})
        line = ""
        while "0.5" not in line:
            line = p.stdout.readline()
            self.assertTrue(line)
        p.terminate()
        p.wait(10)
        p.stdout.close()
        self.assertEqual(list(src.downloads().iterdir()), [])

    def test_the_tool_is_checked(self):
        self.exe.unlink()
        body = b"#!/usr/bin/env python3"
        for digest, ok in ((hashlib.sha256(body).hexdigest(), True), ("0" * 64, False)):
            self.exe.unlink(missing_ok=True)
            sums = f"{'1' * 64}  yt-dlp.exe\n{digest}  yt-dlp\n".encode()
            with mock.patch.object(src, "opened", side_effect=lambda url, *_: io.BytesIO(sums if "SUMS" in url else body)):
                if ok:
                    self.said(src.get_tool)
                else:
                    self.assertRaises(src.Trouble, src.get_tool)
            self.assertEqual(os.access(self.exe, os.X_OK), ok)


if __name__ == "__main__":
    unittest.main()
