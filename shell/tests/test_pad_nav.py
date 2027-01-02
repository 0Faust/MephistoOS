"""The gamepad in the shell's screens: what a press, a held stick and the centre button say."""
from __future__ import annotations

import os
import subprocess
import sys
import time
import unittest
from importlib.util import module_from_spec, spec_from_file_location
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/pad-nav.py"
spec = spec_from_file_location("pad_nav", SCRIPT)
pn = module_from_spec(spec)
spec.loader.exec_module(pn)


class Words(unittest.TestCase):
    def setUp(self):
        self.n = pn.Nav()
        self.n.listen(True)

    def test_a_press_says_it_once(self):
        self.assertEqual(self.n.event("BTN_SOUTH", 1, 0), ["ok"])
        self.assertEqual(self.n.event("BTN_SOUTH", 0, 0.1), [])
        self.assertEqual(self.n.event("BTN_EAST", 1, 0.2), ["back"])

    def test_left_and_upper_buttons_by_place(self):
        # xpad: BTN_X is called BTN_NORTH and sits on the left
        self.assertEqual((self.n.event("BTN_NORTH", 1, 0), self.n.event("BTN_WEST", 1, 0)), (["x"], ["y"]))
        self.n.by_place = True
        self.assertEqual((self.n.event("BTN_WEST", 1, 0), self.n.event("BTN_NORTH", 1, 0)), (["x"], ["y"]))

    def test_a_held_stick_repeats_and_stops(self):
        self.assertEqual(self.n.event("ABS_X", 0.9, 0), ["right"])
        self.assertEqual(self.n.event("ABS_X", 1.0, 0.1), [])
        self.assertEqual(self.n.tick(0.2), [])
        self.assertEqual(self.n.tick(0.4), ["right"])
        self.assertEqual(self.n.tick(0.52), ["right"])
        self.assertEqual(self.n.event("ABS_X", 0.1, 0.6), [])
        self.assertEqual(self.n.tick(2), [])

    def test_a_trembling_stick_is_one_push(self):
        said = [w for t, v in enumerate((0.7, 0.6, 0.7, 0.5, 0.66)) for w in self.n.event("ABS_X", v, t / 100)]
        self.assertEqual(said, ["right"])

    def test_the_stick_and_the_cross_together_are_one_way(self):
        self.assertEqual(self.n.event("ABS_HAT0X", 1, 0) + self.n.event("ABS_X", 1, 0), ["right"])

    def test_silent_while_off_but_for_home(self):
        self.n.listen(False)
        self.assertEqual(self.n.event("BTN_SOUTH", 1, 0) + self.n.event("ABS_X", 1, 0) + self.n.tick(5), [])
        self.n.event("BTN_MODE", 1, 10)
        self.assertEqual((self.n.tick(10.5), self.n.tick(11.1), self.n.tick(13)), ([], ["home"], []))

    def test_a_short_press_or_switched_off_is_no_home(self):
        self.n.event("BTN_MODE", 1, 0)
        self.n.event("BTN_MODE", 0, 0.5)
        self.assertEqual(self.n.tick(2), [])
        self.n.home = False
        self.n.event("BTN_MODE", 1, 3)
        self.assertEqual(self.n.tick(5), [])

    def test_held_when_it_opens_says_nothing(self):
        self.n.listen(False)
        self.n.event("ABS_X", 1, 0)
        self.n.listen(True)
        self.assertEqual(self.n.tick(5), [])

    def test_unplugged_while_held(self):
        self.n.event("ABS_X", 1, 0)
        self.n.lost()
        self.assertEqual(self.n.tick(5), [])


@unittest.skipUnless(os.access("/dev/uinput", os.W_OK), "no /dev/uinput here")
class Device(unittest.TestCase):
    def test_a_virtual_pad(self):
        from evdev import AbsInfo, UInput, ecodes as e
        stick = AbsInfo(0, -32768, 32767, 16, 128, 0)
        pad = UInput({e.EV_KEY: [e.BTN_SOUTH, e.BTN_EAST, e.BTN_MODE], e.EV_ABS: [(e.ABS_X, stick), (e.ABS_Y, stick)]}, name="MephistoOS test pad", vendor=0x054C)
        time.sleep(0.4)
        p = subprocess.Popen([sys.executable, str(SCRIPT)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        try:
            self.assertEqual(p.stdout.readline(), "pad sony\n")
            p.stdin.write("on\n")
            p.stdin.flush()
            time.sleep(0.3)
            for kind, code, value in ((e.EV_KEY, e.BTN_SOUTH, 1), (e.EV_KEY, e.BTN_SOUTH, 0), (e.EV_ABS, e.ABS_Y, 32000), (e.EV_ABS, e.ABS_Y, 0), (e.EV_KEY, e.BTN_EAST, 1)):
                pad.write(kind, code, value)
                pad.syn()
                time.sleep(0.05)
            self.assertEqual([p.stdout.readline().strip() for _ in range(3)], ["ok", "down", "back"])
            pad.close()
            self.assertEqual(p.stdout.readline(), "pad none\n")
        finally:
            p.kill()
            p.communicate()


if __name__ == "__main__":
    unittest.main()
