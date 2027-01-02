#!/usr/bin/env python3
"""Programs asking not to blank the screen: org.freedesktop.ScreenSaver for the shell.

Browsers, players, launchers and xdg-desktop-portal-gtk ask this name to keep the screen on;
without an owner the question fails and a video in an ordinary window ends in the lock.
services/Awake runs this while Settings → Lock screen → «Programs may keep the screen on» is on.

One JSON line on stdout at the start and whenever the list changes:
    {"apps": [{"app": "firefox", "reason": "video-playing"}]}
A request goes with its UnInhibit or with the program that made it (its bus name vanishing).
Sound alone is answered but not listed: music in the background must not keep the screen on.
Another program owning the name keeps it, and this one ends; a newer copy of this one takes over.
"""
import json
import os
import re
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

NAME = "org.freedesktop.ScreenSaver"
PATHS = ("/org/freedesktop/ScreenSaver", "/ScreenSaver")
SOUND_ONLY = re.compile(r"^(audio-playing|playing audio)$", re.I)
LIMIT = 64          # requests one program may hold
XML = f"""<node><interface name="{NAME}">
<method name="Inhibit"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="u" direction="out"/></method>
<method name="UnInhibit"><arg type="u" direction="in"/></method>
<method name="GetActive"><arg type="b" direction="out"/></method>
</interface></node>"""


class Inhibitor:
    def __init__(self, loop):
        self.loop = loop
        self.held = {}          # cookie -> (sender, app, reason)
        self.watches = {}       # sender -> watch id
        self.next = 1
        self.shown = None

    def show(self):
        apps = [{"app": a, "reason": r} for _, a, r in self.held.values() if not SOUND_ONLY.match(r)]
        if apps != self.shown:
            self.shown = apps
            try:
                print(json.dumps({"apps": apps}, ensure_ascii=False), flush=True)
            except BrokenPipeError:
                os._exit(0)

    def drop(self, sender):
        self.held = {c: h for c, h in self.held.items() if h[0] != sender}
        watch = self.watches.pop(sender, 0)
        if watch:
            Gio.bus_unwatch_name(watch)
        self.show()

    def call(self, bus, sender, _path, _iface, method, args, reply):
        if method == "GetActive":
            reply.return_value(GLib.Variant("(b)", (False,)))
        elif method == "Inhibit":
            if sum(h[0] == sender for h in self.held.values()) >= LIMIT:
                reply.return_dbus_error("org.freedesktop.DBus.Error.LimitsExceeded", "too many requests")
                return
            app, reason = (" ".join(s.split())[:120] for s in args.unpack())
            cookie, self.next = self.next, self.next % 0xFFFFFFFF + 1
            self.held[cookie] = (sender, app, reason)
            if sender not in self.watches:
                self.watches[sender] = Gio.bus_watch_name_on_connection(
                    bus, sender, Gio.BusNameWatcherFlags.NONE, None, lambda _b, name: self.drop(name))
            reply.return_value(GLib.Variant("(u)", (cookie,)))
            self.show()
        else:
            cookie = args.unpack()[0]
            if self.held.get(cookie, (None,))[0] == sender:
                del self.held[cookie]
                self.show()
                if not any(h[0] == sender for h in self.held.values()):
                    self.drop(sender)
            reply.return_value(None)


def main():
    loop = GLib.MainLoop()
    service = Inhibitor(loop)
    iface = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]

    def ready(bus, _name):
        for path in PATHS:
            bus.register_object(path, iface, service.call, None, None)

    flags = Gio.BusNameOwnerFlags
    Gio.bus_own_name(Gio.BusType.SESSION, NAME, flags.ALLOW_REPLACEMENT | flags.REPLACE | flags.DO_NOT_QUEUE,
                     ready, lambda *_: service.show(), lambda *_: loop.quit())
    try:
        loop.run()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
