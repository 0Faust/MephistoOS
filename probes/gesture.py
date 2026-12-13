#!/usr/bin/env python3
"""Gesture surface inside the nested compositor; emit relative motion and release."""
import json
import time
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk, GLib

Gtk.init()
loop = GLib.MainLoop()
win = Gtk.Window(title="MephistoOS · drag/throw")
win.set_default_size(360, 150)
win.set_child(Gtk.Label(label="Потяните вправо и отпустите кнопку, не останавливаясь"))


def emit(kind, gesture, x, y):
    print(json.dumps({"kind": kind, "t": time.monotonic(),
                      "gtk_ms": gesture.get_current_event_time(), "x": x, "y": y}),
          flush=True)


def release(gesture, x, y):
    emit("release", gesture, x, y)
    loop.quit()


gesture = Gtk.GestureDrag()
gesture.connect("drag-begin", lambda g, x, y: emit("begin", g, 0, 0))
gesture.connect("drag-update", lambda g, x, y: emit("update", g, x, y))
gesture.connect("drag-end", release)
win.add_controller(gesture)
win.connect("close-request", lambda *_: loop.quit())
win.present()
loop.run()
