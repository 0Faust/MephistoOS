"""Programs asking to keep the screen on (scripts/screensaver-inhibit.py), on a bus of their own."""
import json
import os
import select
import shutil
import subprocess
import sys
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/screensaver-inhibit.py"
NAME = "org.freedesktop.ScreenSaver"
# a program of its own: does what a line on its stdin says, prints the answer
CLIENT = """
import sys
from gi.repository import Gio, GLib
bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
for line in sys.stdin:
    path, method, kind, *args = eval(line)
    try:
        r = bus.call_sync("org.freedesktop.ScreenSaver", path, "org.freedesktop.ScreenSaver", method,
                          GLib.Variant(kind, tuple(args)) if kind else None, None, 0, 3000, None)
        print(repr(r.unpack()), flush=True)
    except GLib.Error as e:
        print("error", flush=True)
"""


@unittest.skipUnless(shutil.which("dbus-daemon"), "no dbus-daemon")
class ScreenSaverInhibit(unittest.TestCase):
    def setUp(self):
        try:
            import gi  # noqa: F401
        except ImportError:
            self.skipTest("no python-gobject")
        self.procs = []
        bus = self.start(["dbus-daemon", "--session", "--nofork", "--print-address"])
        self.env = dict(os.environ, DBUS_SESSION_BUS_ADDRESS=self.line(bus).strip())
        self.service = self.start([sys.executable, str(SCRIPT)])
        self.assertEqual(self.apps(), [])

    def tearDown(self):
        for p in reversed(self.procs):
            p.kill()
            p.communicate()

    def start(self, argv):
        p = subprocess.Popen(argv, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                             text=True, bufsize=1, env=getattr(self, "env", None))
        self.procs.append(p)
        return p

    def line(self, p, wait=4):
        self.assertTrue(select.select([p.stdout], [], [], wait)[0], "no answer")
        return p.stdout.readline()

    def apps(self):
        return [a["app"] for a in json.loads(self.line(self.service))["apps"]]

    def client(self):
        return self.start([sys.executable, "-c", CLIENT])

    def ask(self, client, *call):
        client.stdin.write(repr(call) + "\n")
        answer = self.line(client).strip()
        return answer if answer == "error" else eval(answer)

    def inhibit(self, client, app="Player", reason="video", path="/org/freedesktop/ScreenSaver"):
        return self.ask(client, path, "Inhibit", "(ss)", app, reason)[0]

    def quiet(self):
        self.assertFalse(select.select([self.service.stdout], [], [], 0.4)[0])

    def test_inhibit_and_release(self):
        c = self.client()
        cookie = self.inhibit(c)
        self.assertEqual(self.apps(), ["Player"])
        self.assertGreater(cookie, 0)
        self.assertEqual(self.ask(c, "/org/freedesktop/ScreenSaver", "GetActive", ""), (False,))
        self.ask(c, "/org/freedesktop/ScreenSaver", "UnInhibit", "(u)", cookie)
        self.assertEqual(self.apps(), [])

    def test_old_path_and_two_requests(self):
        c = self.client()
        first = self.inhibit(c, "Old", path="/ScreenSaver")
        self.assertEqual(self.apps(), ["Old"])
        second = self.inhibit(c, "New")
        self.assertEqual(self.apps(), ["Old", "New"])
        self.assertNotEqual(first, second)
        self.ask(c, "/ScreenSaver", "UnInhibit", "(u)", first)
        self.assertEqual(self.apps(), ["New"])

    def test_client_gone_releases(self):
        c = self.client()
        self.inhibit(c)
        self.assertEqual(self.apps(), ["Player"])
        began = time.monotonic()
        c.kill()
        self.assertEqual(self.apps(), [])
        self.assertLess(time.monotonic() - began, 2)

    def test_wrong_cookie_ignored(self):
        c = self.client()
        self.inhibit(c)
        self.apps()
        self.ask(c, "/org/freedesktop/ScreenSaver", "UnInhibit", "(u)", 99999)
        self.quiet()

    def test_foreign_cookie_refused(self):
        a, b = self.client(), self.client()
        cookie = self.inhibit(a)
        self.apps()
        self.ask(b, "/org/freedesktop/ScreenSaver", "UnInhibit", "(u)", cookie)
        self.quiet()

    def test_music_alone_does_not_hold_the_screen(self):
        c = self.client()
        cookie = self.inhibit(c, "firefox", "audio-playing")
        self.assertGreater(cookie, 0)
        self.quiet()

    def test_name_taken_exits_quietly(self):
        bus = self.procs[0]
        self.service.kill()
        self.service.wait()
        owner = self.start([sys.executable, "-c", "from gi.repository import Gio, GLib\n"
                            "Gio.bus_own_name(Gio.BusType.SESSION, '" + NAME + "', 0, None, "
                            "lambda *a: print('mine', flush=True), None)\nGLib.MainLoop().run()"])
        self.assertEqual(self.line(owner).strip(), "mine")
        late = self.start([sys.executable, str(SCRIPT)])
        self.assertEqual(late.wait(4), 0)
        self.assertIsNone(owner.poll())
        self.assertIsNone(bus.poll())

    def test_a_restarted_shell_takes_over(self):
        again = self.start([sys.executable, str(SCRIPT)])
        self.assertEqual(json.loads(self.line(again)), {"apps": []})
        self.assertEqual(self.service.wait(4), 0)


if __name__ == "__main__":
    unittest.main()
