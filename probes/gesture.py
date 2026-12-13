#!/usr/bin/env python3
"""Gesture surface inside the nested compositor; emit relative motion and release."""
import json
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk, GLib

Gtk.init()
loop = GLib.MainLoop()
win = Gtk.Window(title="MephistoOS · drag/throw")
win.set_default_size(360, 150)
win.set_child(Gtk.Label(label="Потяните здесь вправо и отпустите кнопку"))
previous = (0, 0)


def update(gesture, x, y):
    global previous
    point = round(x), round(y)
    if point != previous:
        print(json.dumps([point[0]-previous[0], point[1]-previous[1]]), flush=True)
        previous = point


def release(gesture, x, y):
    update(gesture, x, y)
    print(json.dumps("release"), flush=True)
    loop.quit()


gesture = Gtk.GestureDrag()
gesture.connect("drag-update", update)
gesture.connect("drag-end", release)
win.add_controller(gesture)
win.connect("close-request", lambda *_: loop.quit())
win.present()
loop.run()
