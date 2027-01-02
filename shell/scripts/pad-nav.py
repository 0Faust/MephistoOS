#!/usr/bin/env python3
"""The gamepad for the shell's own screens (the game library): a worker of mephistoos-daemon.py.

stdout: one word a line
    pad xbox|sony|nintendo|none      which one is there (its letters in the hints)
    left right up down ok back x y menu      while told `on`; a held direction repeats
    home                              the centre button held for a second
stdin:  on | off | home on | home off

Read, never grabbed: a game sees its gamepad as before, so nothing is said while it is `off`,
but for `home`. With no gamepad the worker sleeps till something appears in /dev/input. `ok` is the lower
button and `back` the right one on every make, as their places are the same.
"""
from __future__ import annotations

import ctypes
import os
import select
import sys
import time

HOLD, FIRST, NEXT = 1.0, 0.38, 0.11
OPPOSITE = 0.45                     # a stick pushed further than PUSH counts till it is back at this
PUSH = 0.65


class Nav:
    """events in, words out; no devices here"""

    BUTTONS = {"BTN_SOUTH": "ok", "BTN_EAST": "back", "BTN_START": "menu",
               "BTN_DPAD_LEFT": "left", "BTN_DPAD_RIGHT": "right", "BTN_DPAD_UP": "up", "BTN_DPAD_DOWN": "down"}
    AXES = {"ABS_X": ("left", "right"), "ABS_Y": ("up", "down"), "ABS_HAT0X": ("left", "right"), "ABS_HAT0Y": ("up", "down")}
    WAYS = ("left", "right", "up", "down")

    def __init__(self):
        self.on, self.home = False, True
        self.by_place = False        # Sony's and Nintendo's drivers name X and Y by place, the others by letter
        self.held = {}               # what pushes -> the way
        self.again = {}              # the way -> when it repeats
        self.pressed = None          # when the centre button went down

    def listen(self, on: bool):
        """a button held since before is not meant for us"""
        self.on = on
        self.again.clear()

    def _way(self, by, way, now) -> list[str]:
        old = self.held.pop(by, None)
        if old and old not in self.held.values():
            self.again.pop(old, None)
        if not way:
            return []
        fresh = way not in self.held.values()
        self.held[by] = way
        if not self.on or not fresh and way in self.again:
            return []
        self.again[way] = now + FIRST
        return [way]

    def event(self, code: str, value: float, now: float) -> list[str]:
        if code in self.AXES:
            old = self.held.get(code)
            edge = OPPOSITE if old else PUSH
            way = self.AXES[code][0] if value < -edge else self.AXES[code][1] if value > edge else None
            return [] if way == old else self._way(code, way, now)
        if code == "BTN_MODE":
            self.pressed = now if value else None
            return []
        # the left and the upper one
        word = {"BTN_WEST": "x" if self.by_place else "y", "BTN_NORTH": "y" if self.by_place else "x"}.get(code) or self.BUTTONS.get(code)
        if word in self.WAYS:
            return self._way(code, word if value else None, now)
        return [word] if word and value == 1 and self.on else []

    def tick(self, now: float) -> list[str]:
        out = []
        if self.pressed is not None and now - self.pressed >= HOLD:
            self.pressed = None
            if self.home:
                out.append("home")
        for way, due in list(self.again.items()):
            if self.on and now >= due:
                self.again[way] = now + NEXT
                out.append(way)
        return out

    def lost(self):
        self.held.clear()
        self.again.clear()
        self.pressed = None

    def wait(self) -> float | None:
        """seconds till something is due by itself"""
        return 0.04 if self.pressed is not None or self.on and self.again else None


def make(vendor: int) -> str:
    return {0x054C: "sony", 0x057E: "nintendo"}.get(vendor, "xbox")


def watch(folder: str) -> int:
    """a descriptor that wakes when a device comes, goes or becomes readable"""
    libc = ctypes.CDLL(None, use_errno=True)
    fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
    libc.inotify_add_watch(fd, folder.encode(), 0x4 | 0x100 | 0x200)      # IN_ATTRIB | IN_CREATE | IN_DELETE
    return fd


def main(argv=(), stdin_fd=None) -> None:
    import evdev
    from evdev import ecodes
    from importlib.util import module_from_spec, spec_from_file_location
    from pathlib import Path
    spec = spec_from_file_location("mephisto_gamepad", Path(__file__).with_name("gamepad.py"))
    pads = module_from_spec(spec)
    spec.loader.exec_module(pads)

    fd = sys.stdin.fileno() if stdin_fd is None else stdin_fd
    nav, open_, seen, told, look, buf = Nav(), {}, set(), "", True, b""
    news = watch("/dev/input")

    def say(words):
        for w in words:
            print(w, flush=True)

    def drop(path):
        try:
            open_.pop(path)[0].close()
        except OSError:
            pass
        nav.lost()

    while True:
        if look:
            look = False
            paths = set(evdev.list_devices())
            for p in [p for p in open_ if p not in paths]:
                drop(p)
            for p in paths - seen:              # every device is asked once what it is
                try:
                    dev = evdev.InputDevice(p)
                    caps = dev.capabilities(absinfo=True)
                    if ecodes.BTN_SOUTH in caps.get(ecodes.EV_KEY, []) and caps.get(ecodes.EV_ABS):
                        open_[p] = dev, dict(caps[ecodes.EV_ABS])
                    else:
                        dev.close()
                    seen.add(p)
                except OSError:             # not ours to read yet: the change of rights wakes us again
                    continue
            seen &= paths
            kind = make(next(iter(open_.values()))[0].info.vendor) if open_ else "none"
            nav.by_place = kind in ("sony", "nintendo")
            if kind != told:
                told = kind
                say(["pad " + kind])
        ready = select.select([fd, news, *(d.fd for d, _ in open_.values())], [], [], nav.wait())[0]
        now = time.monotonic()
        if news in ready:
            try:
                os.read(news, 65536)
            except OSError:
                pass
            look = True
        if fd in ready:
            data = os.read(fd, 4096)
            if not data:
                return
            buf += data
            *lines, buf = buf.split(b"\n")
            for line in lines:
                word = line.decode("utf-8", "replace").strip()
                if word in ("on", "off"):
                    nav.listen(word == "on")
                elif word.startswith("home "):
                    nav.home = word == "home on"
        for path, (dev, info) in list(open_.items()):
            if dev.fd not in ready:
                continue
            try:
                for e in dev.read():
                    if e.type == ecodes.EV_KEY:
                        say(nav.event(pads.code_name(ecodes.EV_KEY, e.code), e.value, now))
                    elif e.type == ecodes.EV_ABS and e.code in info:
                        say(nav.event(pads.code_name(ecodes.EV_ABS, e.code), pads.normalize(info[e.code], e.value), now))
            except BlockingIOError:
                pass
            except OSError:
                drop(path)
                seen.discard(path)
                look = True
        say(nav.tick(now))


if __name__ == "__main__":
    main()
