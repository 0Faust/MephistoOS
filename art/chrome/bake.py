#!/usr/bin/env python3
"""The frames, keys, wells and switches of Classic, Relic and Mephisto: nine-slice plates in
shell/assets/chrome/<theme>/<plate>.png, drawn by widgets/SkinPlate.qml (the slices are in
widgets/Plates.js, written here too).

  bake.py [out dir]
Classic's plates are see-through (bevels, brass and shade over the palette's own colour: it
follows the wallpaper); Relic's and Mephisto's are their own enamel and iron.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]


def rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in range(0, len(h), 2)] + ([255] if len(h) == 6 else [])


class Plate:
    def __init__(self, w, h, slice_=None, tile=False):
        self.a = np.zeros((h, w, 4), float)
        self.w, self.h = w, h
        self.slice = slice_ or [w // 2 - 1, h // 2 - 1] * 2   # left top right bottom
        self.tile = tile

    def px(self, x, y, c):
        """One pixel, `c` (hex, with alpha) laid over what is there."""
        if not (0 <= x < self.w and 0 <= y < self.h):
            return
        c = rgb(c) if isinstance(c, str) else c
        s, d = c[3] / 255, self.a[y, x, 3] / 255
        o = s + d * (1 - s)
        if o:
            self.a[y, x, :3] = [(c[i] * s + self.a[y, x, i] * d * (1 - s)) / o for i in range(3)]
        self.a[y, x, 3] = o * 255

    def fill(self, x, y, w, h, c):
        c = rgb(c) if isinstance(c, str) else c
        for j in range(y, y + h):
            for i in range(x, x + w):
                self.px(i, j, c)

    def grad(self, x, y, w, h, top, low):
        a, b = rgb(top), rgb(low)
        for j in range(h):
            t = j / max(1, h - 1)
            self.fill(x, y + j, w, 1, [a[i] * (1 - t) + b[i] * t for i in range(4)])

    def ring(self, i, top, low=None, cut=0):
        """A one-pixel frame `i` in from the edge: lit on top and left, `low` below and right;
        `cut` pixels of each corner left out."""
        low = low or top
        x1, y1 = self.w - 1 - i, self.h - 1 - i
        for x in range(i + cut, x1 + 1 - cut):
            self.px(x, i, top)
            self.px(x, y1, low)
        for y in range(i + max(cut, 1), y1 + 1 - max(cut, 1)):
            self.px(i, y, top)
            self.px(x1, y, low)

    def corners(self, rows, pal, at=0, sides="nwse"):
        """ASCII art for the top-left corner, mirrored to the others (darker at the bottom right)."""
        for y, r in enumerate(rows):
            for x, ch in enumerate(r):
                if ch not in pal:
                    continue
                c = rgb(pal[ch])
                for fx in (0, 1):
                    for fy in (0, 1):
                        k = 1 - .16 * (fx + fy)
                        q = [c[0] * k, c[1] * k, c[2] * k, c[3]]
                        X = self.w - 1 - x - at if fx else x + at
                        Y = self.h - 1 - y - at if fy else y + at
                        if c[3] == 0:
                            self.a[Y, X] = 0
                        else:
                            self.px(X, Y, q)

    def clear(self, x, y):
        for X in (x, self.w - 1 - x):
            for Y in (y, self.h - 1 - y):
                self.a[Y, X] = 0

    def save(self, f):
        Image.fromarray(self.a.round().clip(0, 255).astype(np.uint8), "RGBA").save(f, optimize=True)


def noise(w, h, seed, cell=1):
    r = np.random.default_rng(seed).random((h // cell + 1, w // cell + 1))
    return np.kron(r, np.ones((cell, cell)))[:h, :w]


# ---------------------------------------------------------------- Classic: lacquer, brass, walnut
def classic():
    p = {}
    B = ["ffe9a8", "f0bd62", "cf8d3e", "96592a", "5a3022"]      # brass, light to deep
    L = "0c0913"
    BR = {"#": L, "1": B[0], "2": B[1], "3": B[2], "4": B[3], "5": B[4], "k": "1c1420"}
    w = Plate(40, 40, [14] * 4)
    w.ring(0, L)
    w.ring(1, B[3], B[4])
    w.ring(2, L + "d0")
    w.ring(3, "fff2d820", "00000040")
    w.corners([
        "############",
        "#1222222223#",
        "#2333333334#",
        "#2315#######",
        "#235########",
        "#23#........",
        "#23#........",
        "#23#........",
        "#23#........",
        "#23#........",
        "#34#........",
        "####........",
    ], BR)
    w.corners(["12", "24"], BR, 4)
    p["window"] = w

    # the title strip: walnut with a brass rule under it
    t = Plate(96, 32, [0, 2, 0, 4], True)
    g = noise(96, 32, 7)
    for y in range(32):
        for x in range(96):
            wave = np.sin((y + 1.6 * np.sin(x * 2 * np.pi / 96) + .8 * np.sin(x * 4 * np.pi / 96 + 1)) * 1.15) * .5 + .5
            v = .42 + .34 * wave + .12 * (g[y, x] - .5) + (.16 if y < 2 else 0) - .012 * y
            d, l = rgb("37201d"), rgb("7c4a33")
            t.px(x, y, [d[i] + (l[i] - d[i]) * min(1, max(0, v)) for i in range(3)] + [255])
    t.fill(0, 0, 96, 1, "ffd9a04c")
    t.fill(0, 29, 96, 1, "00000080")
    t.fill(0, 30, 96, 1, B[1])
    t.fill(0, 31, 96, 1, B[3])
    p["title"] = t
    q = Plate(96, 32, [0, 2, 0, 4], True)
    q.a = t.a.copy()
    grey = q.a[..., :3].mean(-1, keepdims=True)
    q.a[..., :3] = (q.a[..., :3] * .35 + grey * .65) * .72
    p["titleOff"] = q

    c = Plate(24, 24, [8] * 4)          # a panel sunk into the lacquer
    c.fill(1, 1, 22, 22, "06040c30")
    c.ring(0, "00000078", "ffffff1c", 1)
    c.ring(1, "0000004a", "ffffff08")
    p["card"] = c
    f = Plate(24, 24, [6] * 4)          # a field: deeper, a thin brass rim
    f.fill(1, 1, 22, 22, "05030aa0")
    f.ring(0, "000000c0", "ffe9c026", 1)
    f.ring(1, "00000090", "00000020")
    f.fill(2, 2, 20, 1, "00000050")
    p["field"] = f
    f = Plate(24, 24, [6] * 4)
    f.fill(1, 1, 22, 22, "05030aa0")
    f.ring(0, L, L, 1)
    f.ring(1, B[1], B[2])
    f.fill(2, 2, 20, 1, "00000050")
    p["fieldOn"] = f

    def key(top, low, hi, rim=None, glow=None, down=False):
        k = Plate(24, 24, [7] * 4)
        k.grad(1, 1, 22, 21 if not down else 22, top, low)
        k.ring(0, L, L, 1)
        if rim:
            k.ring(1, *rim, 1)
        else:
            k.ring(1, hi, "00000050", 1)
        if not down:
            k.fill(2, 21, 20, 1, "00000060")
            k.fill(1, 22, 22, 1, "000000a0" if not rim else rim[1])
        if glow:
            k.fill(3, 2, 18, 1, glow)
        k.a[1, 1] = k.a[1, 22] = k.a[22, 1] = k.a[22, 22] = rgb(L)
        return k
    p["key"] = key("ffffff26", "ffffff08", "fff4e040")
    p["keyHover"] = key("fff0d03c", "ffe0b018", "", (B[1], B[3]), "ffffff38")
    p["keyDown"] = key("00000060", "0000002a", "", (B[3], B[4]), None, True)
    k = key("ffffff52", "00000030", "", (B[0], B[3]), "ffffff70")       # over the accent
    p["keyLit"] = k
    k = key("0000004c", "ffffff14", "", (B[1], B[3]), None, True)       # picked: pressed in, a lamp under it
    k.fill(6, 21, 12, 1, "ffe9a8")
    k.fill(5, 20, 14, 1, "ffb84870")
    k.slice = [7, 7, 7, 7]
    p["keyOn"] = k

    m = Plate(32, 32, [12] * 4)
    m.ring(0, L)
    m.ring(1, B[3], B[4])
    m.ring(2, L + "b0")
    m.ring(3, "fff2d818", "00000030")
    m.corners(["######", "#1223#", "#2314#", "#234##", "#34#..", "####.."], BR)
    p["menu"] = m
    r = Plate(24, 20, [8, 6, 8, 6])     # the lit row of a menu
    r.grad(1, 1, 22, 18, "ffd68a42", "ffae5222")
    r.ring(0, B[2], B[3], 1)
    r.fill(1, 1, 3, 18, B[1])
    r.fill(1, 1, 1, 18, B[0])
    r.fill(3, 1, 1, 18, B[3])
    p["row"] = r

    b = Plate(96, 48, [0, 8, 0, 2], True)   # the taskbar: dark lacquer under a brass edge
    b.grad(0, 0, 96, 48, "ffffff14", "00000050")
    b.fill(0, 0, 96, 1, L)
    b.fill(0, 1, 96, 1, B[1])
    b.fill(0, 2, 96, 1, B[3])
    b.fill(0, 3, 96, 1, "000000a0")
    b.fill(0, 4, 96, 1, "ffffff12")
    p["bar"] = b
    b = Plate(24, 32, [7] * 4)              # a bay in it
    b.fill(1, 1, 22, 30, "06040c70")
    b.ring(0, "000000b0", "ffe9c030", 1)
    b.ring(1, "00000060", "00000018")
    p["bay"] = b

    def switch(on):
        s = Plate(40, 20, [0, 0, 0, 0])
        s.fill(1, 1, 38, 18, "0b0812")
        s.ring(0, L, L, 2)
        s.ring(1, B[1], B[3], 1)
        for c in ((0, 0), (1, 0), (0, 1)):
            s.clear(*c)
        if on:
            s.grad(3, 3, 17, 14, "ffb64eff", "c25a24ff")
            s.fill(3, 3, 17, 1, "ffe9a8")
            for i in range(3):
                s.fill(6 + i * 4, 7, 2, 6, "fff3c8c0")
        else:
            s.fill(20, 3, 17, 14, "191226")
            for i in range(3):
                s.fill(24 + i * 4, 7, 2, 6, "ffffff1c")
        x = 20 if on else 3
        s.grad(x, 2, 17, 16, "fff6e0", "c7a98a")
        s.fill(x, 2, 17, 1, "ffffff")
        s.fill(x, 17, 17, 1, "7a5c50")
        s.fill(x, 2, 1, 16, "fffaf0")
        s.fill(x + 16, 2, 1, 16, "9c7c68")
        for i in range(3):
            s.fill(x + 5 + i * 3, 6, 1, 8, "8d6e60")
            s.fill(x + 6 + i * 3, 6, 1, 8, "fffdf4")
        return s
    p["switchOff"], p["switchOn"] = switch(False), switch(True)

    g = Plate(24, 12, [5, 5, 5, 5])
    g.fill(1, 1, 22, 10, "06040cd8")
    g.ring(0, "000000d0", "ffe9c038", 1)
    g.ring(1, "000000a0", "00000030")
    p["groove"] = g
    s = Plate(6, 8, [0, 0, 0, 0], True)     # the level: lamps in a row
    s.grad(0, 0, 5, 8, "ffffff58", "00000038")
    s.fill(0, 0, 5, 1, "ffffff78")
    s.fill(5, 0, 1, 8, "000000c0")
    p["level"] = s
    for n, lit in (("thumb", 0), ("thumbHover", 1)):
        s = Plate(18, 24, [0, 0, 0, 0])
        s.ring(0, L, L, 1)
        s.grad(1, 1, 16, 22, "fff8e6" if lit else "efdcc0", "c9a886" if lit else "a98a72")
        s.fill(1, 1, 16, 1, "ffffff")
        s.fill(1, 1, 1, 22, "fffdf4")
        s.fill(16, 2, 1, 21, "8a6a5a")
        s.fill(1, 22, 16, 1, "6c4f48")
        for y in (5, 7, 16, 18):
            s.fill(4, y, 10, 1, "8d6e60")
            s.fill(4, y + 1, 10, 1, "fffdf4")
        s.fill(2, 10, 14, 4, B[2])
        s.fill(2, 10, 14, 1, B[0])
        s.fill(2, 13, 14, 1, B[4])
        p[n] = s
    glyphs(p, lambda hot, close: key("ffffff26", "ffffff08", "fff4e040") if not hot else key("ff7a6aff" if close else "fff0d060", "a8243cff" if close else "ffe0b020", "", (B[0], B[3]), "ffffff60"), "f6e6cc", "ffffff", 24)
    rims(p, (L + "d0", L + "b0"), ("fff2d828", "00000058"), (B[1], B[3]), ("000000c8", "ffe9c02c"), None, None)
    legacy(p, L, B, BR)
    vial(p, L, B[:4], ("fff6d8", "ffb648", "8a4a24"), ("fff3c0", "ffc558", "f0913a", "b95a2a"), "0c0812")
    start(p, [(rgb("5a342a"), rgb("38201f")), (rgb("7c4a33"), rgb("4c2a24")), (rgb("3a2220"), rgb("5c3426"))], L, [(B[2], B[4]), (B[1], B[3]), (B[0], B[2])], B[1], 1)
    return p


def vial(p, L, cap, bead, fill, glass):
    """The battery: a glass tube between two caps (slices keep the caps), and what stands in it."""
    v = Plate(48, 18, [9, 7, 9, 7])
    v.fill(7, 3, 34, 12, glass)
    for y in (2, 15):
        v.fill(7, y, 34, 1, L)
    v.fill(8, 4, 32, 1, "ffffff30")
    v.fill(8, 3, 32, 1, "00000060")
    v.fill(8, 14, 32, 1, "ffffff14")
    for x0, flip in ((0, False), (39, True)):
        for i in range(9):
            x = x0 + (8 - i if flip else i)
            top = (4, 2, 1, 0, 0, 0, 0, 1, 1)[i]
            for y in range(top, 18 - top):
                edge = y in (top, 17 - top) or i == 0 or i == 8
                q = (y - top) / max(1, 17 - 2 * top)
                v.px(x, y, L if edge else cap[0 if q < .2 else 1 if q < .45 else 2 if q < .75 else 3])
        for y, c in ((7, bead[0]), (8, bead[1]), (9, bead[1]), (10, bead[2])):
            for i in (3, 4, 5):
                v.px(x0 + (8 - i if flip else i), y, c)
    p["vial"] = v
    f = Plate(24, 10, [0, 0, 0, 0], True)
    for y in range(10):
        for x in range(24):
            h = .5 + .2 * np.sin(x * 2 * np.pi / 24) * np.cos(y * .7) + (.34 if y in (1, 2) else -.06 * abs(y - 3))
            f.px(x, y, fill[0 if h > .8 else 1 if h > .5 else 2 if h > .22 else 3])
    for x, y in ((5, 6), (13, 4), (19, 7), (10, 8)):
        f.px(x, y, fill[0])
    p["vialFill"] = f


def start(p, faces, edge, rims_, lamp, cut):
    """The Start button: idle, under the pointer, open (a lamp under the word)."""
    for name, (a, b), r in zip(("start", "startHover", "startOn"), faces, rims_):
        k = Plate(36, 32, [9] * 4)
        for j in range(30):
            q = j / 29
            k.fill(1, 1 + j, 34, 1, [a[i] * (1 - q) + b[i] * q for i in range(3)] + [255])
        k.ring(0, edge, edge, cut)
        k.ring(1, *r, cut)
        k.ring(2, edge + "a0", edge + "60", cut)
        k.ring(3, "ffffff26" if name != "startOn" else "00000050", "00000030", cut)
        for X in (4, 31):
            for Y in (4, 27):
                k.px(X, Y, r[0])
                k.px(X + 1, Y + 1, "00000090")
        if name == "startOn":
            k.fill(8, 28, 20, 1, "ffffff")
            k.fill(8, 27, 20, 1, lamp)
            k.fill(8, 26, 20, 1, lamp + "50")
        p[name] = k


def legacy(p, L, B, BR):
    """The names the older parts of Classic draw directly (QML: BorderImage with fixed slices)."""
    def box(n, top, low, edge=L, cut=1, shade=None):
        k = Plate(n, n)
        if shade:
            k.grad(1, 1, n - 2, n - 2, *shade)
        k.ring(0, edge, edge, cut)
        k.ring(1, top, low, cut)
        return k
    w = Plate(32, 32)
    w.ring(0, L)
    w.ring(1, B[3], B[4])
    w.ring(2, L + "b0")
    w.ring(3, "fff2d81c", "00000034")
    w.corners(["#######", "#12223#", "#2331##", "#23#...", "#23#...", "#3##...", "##....."], BR)
    p["../../classic/window_frame"] = w
    m = Plate(24, 24)
    m.ring(0, L)
    m.ring(1, B[3], B[4])
    m.ring(2, L + "a0")
    m.corners(["#####", "#123#", "#23##", "#3#..", "##..."], BR)
    p["../../classic/menu_frame"] = m
    c = box(24, "fff2d81e", "00000050", L + "d0")
    c.corners(["###", "#3#", "##."], BR)
    p["../../classic/card_frame"] = c
    f = Plate(16, 16)
    f.ring(0, "000000d0", "ffe9c034", 1)
    f.ring(1, "00000078", "00000018")
    p["../../classic/input_frame"] = f
    f = Plate(16, 16)
    f.ring(0, L, L, 1)
    f.ring(1, B[4], B[3], 1)
    p["../../classic/progress_frame"] = f
    for name, rim, shade in (("idle", ("fff4e040", "00000060"), ("ffffff24", "00000018")), ("hover", (B[1], B[3]), ("fff0d03c", "ffe0b010")), ("pressed", (B[3], B[4]), ("00000060", "0000002a"))):
        k = box(16, *rim, L, 1, shade)
        p["../../classic/keycap_" + name] = k
    for name, rim, shade in (("idle", ("fff4e028", "00000050"), ("ffffff16", "00000018")), ("hover", (B[2], B[3]), ("fff0d030", "ffe0b010")), ("active", (B[1], B[3]), ("00000048", "ffc06a2c"))):
        k = box(24, *rim, L, 1, shade)
        if name == "active":
            k.fill(6, 21, 12, 1, "ffe9a8")
            k.fill(5, 20, 14, 1, "ffb84870")
        p["../../classic/task_" + name] = k


def rims(p, edge, soft, lit, well, studs, litstuds):
    """Frames over a box's own colour (widgets/PxBox): at rest, lit, sunken, sunken and lit."""
    for name, r, st in (("rim", soft, studs), ("rimOn", lit, litstuds), ("fieldRim", well, None), ("fieldRimOn", lit, None)):
        k = Plate(20, 20, [7] * 4)
        k.ring(0, *edge, 1)
        k.ring(1, *r, 1)
        if name.startswith("field"):
            k.fill(2, 2, 16, 1, "00000070")
            k.fill(2, 3, 16, 1, "00000030")
        if st:
            k.corners(["..##", ".#12", "#1#3", "#23#"], dict(zip("#123", (edge[0], *st))))
            k.clear(0, 0)
            k.clear(1, 0)
            k.clear(0, 1)
        p[name] = k


CROSS = ["1......1", "11....11", ".11..11.", "..1111..", "..1111..", ".11..11.", "11....11", "1......1"]
SQUARE = ["11111111", "11111111", "1......1", "1......1", "1......1", "1......1", "1......1", "11111111"]
DASH = ["........", "........", "........", "........", "........", "........", "11111111", "11111111"]


def glyphs(p, base, ink, hot, n):
    """The window's keys: close, max, min and the same under the pointer."""
    for name, art in (("close", CROSS), ("max", SQUARE), ("min", DASH)):
        for h in (False, True):
            k = base(h, name == "close")
            o = (n - 8) // 2
            for y, r in enumerate(art):
                for x, ch in enumerate(r):
                    if ch == "1":
                        k.px(x + o, y + o + 1, "000000b0")
            for y, r in enumerate(art):
                for x, ch in enumerate(r):
                    if ch == "1":
                        k.px(x + o, y + o, hot if h else ink)
            k.slice = [0, 0, 0, 0]
            p[name + ("Hover" if h else "")] = k


# ---------------------------------------------------------------- Relic: enamel, gold, rubies
def relic():
    p = {}
    G = ["fff3c0", "ffd67a", "e0aa44", "a06a2c", "5c3519"]
    L = "0c0406"
    PAL = {"#": L, "1": G[0], "2": G[1], "3": G[2], "4": G[3], "5": G[4], "r": "d8323f", "R": "ffa08c", "q": "7d1222", "e": "3a0d17"}
    w = Plate(56, 56, [22] * 4)
    w.ring(0, L)
    w.ring(1, G[2], G[3])
    w.ring(2, G[3], G[4])
    w.ring(3, "4a101c")
    w.ring(4, "2c0a12")
    w.ring(5, G[3], G[4])
    w.ring(6, L + "a0")
    # a corner: a ruby in a gold quatrefoil, a leaf along each side
    w.corners([
        "..###########.......",
        ".#223#22222334#.....",
        "#22223#1111223344#..",
        "#22R23#555555553344#",
        "#223344eeeeeeee#####",
        "#3#3412#3333333.....",
        "###4123334555#......",
        "#21e#3Rr34#.........",
        "#21e33rrq34#........",
        "#21e3#3q34#.........",
        "#21e35#33#..........",
        "#21e35.##...........",
        "#31e35..............",
        "#3354#..............",
        "#4354#..............",
        ".#435#..............",
        ".#435#..............",
        "..#43#..............",
        "..#43#..............",
        "...###..............",
    ], PAL)
    p["window"] = w

    def velvet(a, b, arch, rule):
        t = Plate(48, 32, [0, 2, 0, 4], True)
        t.grad(0, 0, 48, 32, a, b)
        for cx in (12, 36):                 # an arcade of pointed arches woven into the cloth
            for y in range(4, 29):
                r = 11 if y > 17 else 11 - ((17 - y) / 13) ** 2 * 11
                for s in (-1, 1):
                    t.px(int(round(cx + s * r - (s > 0))), y, arch)
            for y in range(13, 29):
                r = 6 if y > 20 else 6 - ((20 - y) / 7) ** 2 * 6
                for s in (-1, 1):
                    t.px(int(round(cx + s * r - (s > 0))), y, arch)
            for x, y in ((cx - 1, 9), (cx, 9), (cx - 1, 10), (cx, 10), (cx - 2, 10), (cx + 1, 10), (cx - 1, 11), (cx, 11)):
                t.px(x, y, arch)
        t.fill(0, 0, 48, 1, "ffffff20")
        t.fill(0, 28, 48, 1, "00000090")
        t.fill(0, 29, 48, 1, rule[0])
        t.fill(0, 30, 48, 1, rule[1])
        t.fill(0, 31, 48, 1, rule[2])
        return t
    p["title"] = velvet("7a1526", "3f0b17", "ffb06028", (G[1], G[2], G[4]))
    p["titleOff"] = velvet("35131b", "210b11", "ffb06014", (G[3], G[4], "2a1410"))

    def enamel(a, b, rim, shine, studs=True, n=28, sl=9):
        k = Plate(n, n, [sl] * 4)
        k.grad(1, 1, n - 2, n - 2, a, b)
        k.ring(0, L, L, 2)
        k.ring(1, rim[0], rim[1], 1)
        k.ring(2, L + "90", L + "60", 2)
        if shine:
            k.fill(5, 3, n - 10, 1, shine)
        k.corners(["..##", ".#12", "#1#3", "#23#"] if studs else ["..##", ".#22", "#2..", "#2.."],
                  {"#": L, "1": rim[2], "2": rim[0], "3": rim[1]})
        k.clear(0, 0)
        k.clear(1, 0)
        k.clear(0, 1)
        return k
    dim, lit, hot = (G[3], G[4], G[2]), (G[1], G[3], G[0]), (G[0], G[2], "ffffff")
    p["card"] = enamel("180a0e", "1f0d12", ("5a3420", "3a2016", G[3]), None)
    p["field"] = enamel("0c0507", "150a0d", ("4a2a1c", "6a4226", G[3]), None, False, 24, 7)
    p["fieldOn"] = enamel("120709", "1c0c10", lit, None, False, 24, 7)
    p["key"] = enamel("43141f", "270d14", dim, "ffc0a024")
    p["keyHover"] = enamel("641a28", "381019", lit, "ffd0b04c")
    p["keyDown"] = enamel("1d090e", "300f18", dim, None)
    p["keyOn"] = enamel("8a1628", "5c0f1e", lit, "ffb0a050")
    p["keyLit"] = enamel("d33a42", "8d1526", hot, "ffe0d090")
    m = Plate(40, 40, [14] * 4)
    m.ring(0, L)
    m.ring(1, G[2], G[3])
    m.ring(2, G[4], "3a2016")
    m.ring(3, L + "80")
    m.corners(["..######", ".#1222##", "#1#3334#", "#23rR4##", "#23Rq#..", "#234#...", "##4##...", "###....."], PAL)
    m.clear(0, 0)
    m.clear(1, 0)
    m.clear(0, 1)
    p["menu"] = m
    r = Plate(32, 20, [12, 6, 12, 6])
    r.grad(1, 1, 30, 18, "a01c2e", "650f1f")
    r.ring(0, G[2], G[3], 2)
    r.fill(4, 1, 24, 1, "ffb0a060")
    r.corners(["..3", ".3.", "3.."], PAL)
    for y in range(20):                     # a gold point at each end
        d = abs(y - 9.5)
        for i in range(max(0, int(4 - d))):
            r.px(3 + i, y, G[1])
            r.px(28 - i, y, G[3])
    p["row"] = r
    b = Plate(48, 48, [0, 12, 0, 2], True)  # the taskbar: a gilded frieze over dark cloth
    b.grad(0, 0, 48, 48, "2c0d15", "12060a")
    b.fill(0, 0, 48, 1, L)
    b.fill(0, 1, 48, 1, G[1])
    b.fill(0, 2, 48, 1, G[3])
    b.fill(0, 3, 48, 1, "1a070c")
    for cx in range(0, 48, 12):             # little arches hanging under the edge
        for i, h in enumerate((5, 3, 2, 1, 1, 0, 0, 1, 1, 2, 3, 5)):
            b.fill(cx + i, 4, 1, h, "5c3519")
            b.px(cx + i, 4 + h, "a06a2c")
        b.px(cx + 5, 7, "d8323f")
        b.px(cx + 6, 7, "7d1222")
    p["bar"] = b
    p["bay"] = enamel("0e0508b0", "170a0eb0", ("6a4226", "3a2016", G[3]), None, False, 24, 7)

    def switch(on):
        s = Plate(40, 20, [0, 0, 0, 0])
        for y in range(20):
            d = abs(y - 9.5)
            inset = 0 if d < 5 else 1 if d < 7 else 2 if d < 8 else 3 if d < 9 else 5
            for x in range(inset, 40 - inset):
                edge = x in (inset, 39 - inset) or y in (0, 19)
                rim = x in (inset + 1, 38 - inset) or y in (1, 18)
                t = y / 19
                face = [0x96 - 60 * t, 0x18, 0x2a, 255] if on else [0x1a, 0x0a, 0x0e, 255]
                s.px(x, y, rgb(L) if edge else rgb(G[1 if y < 9 else 3] if on else G[3 if y < 9 else 4]) if rim else face)
        x0 = 21 if on else 3
        gem = {"#": L, "1": G[0], "2": G[1], "3": G[2], "4": G[3], "a": "ffd0c0", "b": "f0505a", "c": "b81e32", "d": "6d0f20"} if on else \
              {"#": L, "1": G[2], "2": G[3], "3": G[3], "4": G[4], "a": "c8b0a0", "b": "84605c", "c": "59383a", "d": "331c20"}
        art = ["....########....", "..##11222223##..", ".#112######233#.", ".#12#aabbbb#33#.", "#12#aabbbbcc#34#", "#12#abbbbccc#34#", "#12#bbbbcccd#34#", "#12#bbbccccd#34#",
               "#22#bbccccdd#44#", "#23#bccccddd#44#", "#23#ccccdddd#44#", ".#33#cccddd#44#.", ".#334######444#.", "..##33344444##..", "....########...."]
        for y, r_ in enumerate(art):
            for x, ch in enumerate(r_):
                if ch in gem:
                    s.px(x0 + x, y + 2, gem[ch])
        if on:
            for x, y in ((9, 7), (9, 8), (9, 9), (9, 10), (9, 11), (9, 12), (10, 7), (10, 8), (10, 9), (10, 10), (10, 11), (10, 12), (7, 9), (8, 9), (11, 9), (12, 9)):
                s.px(x, y, G[1])
        return s
    p["switchOff"], p["switchOn"] = switch(False), switch(True)
    g = Plate(24, 12, [6, 5, 6, 5])
    g.fill(1, 1, 22, 10, "0c0507")
    g.ring(0, L, L, 2)
    g.ring(1, G[3], G[4], 1)
    g.clear(0, 0)
    p["groove"] = g
    s = Plate(8, 8, [0, 0, 0, 0], True)     # the level: a string of ruby beads
    for y, r_ in enumerate(["44444444", ".abbbc.g", "aabbbccg", "abbbbccg", "bbbbccdg", "bbbccddg", ".ccddd.g", "55555555"]):
        for x, ch in enumerate(r_):
            s.px(x, y, {"4": G[3], "5": G[4], "a": "ff9a8c", "b": "dc3a46", "c": "a51c2e", "d": "6d0f20", "g": G[2], ".": "3a0d17"}[ch])
    p["level"] = s
    for n, k in (("thumb", 0), ("thumbHover", 1)):   # a cross with a stone in it
        s = Plate(18, 24, [0, 0, 0, 0])
        art = ["......######......", "......#1223#......", ".....#122233#.....", ".....#122233#.....", "......#1223#......", "......#1223#......", ".####.#1223#.####.", "#1223##1223##1223#",
               "#122222233222333##", "#1222223##3222334#", "#122223#ab#322334#", "#22223#abbc#33344#", "#22223#bbcc#33344#", "#222233#cd#333344#", "#3333333##3333444#", "#3344##2334##3444#",
               ".####.#2334#.####.", "......#2334#......", "......#2334#......", "......#2334#......", ".....#223344#.....", ".....#233344#.....", "......#3344#......", "......######......"]
        o = k
        pal = {"#": L, "1": G[0], "2": G[max(0, 1 - o)], "3": G[2 - o], "4": G[3 - o], "a": "ffd0c0", "b": "f0505a", "c": "b81e32", "d": "6d0f20"}
        for y, r_ in enumerate(art):
            for x, ch in enumerate(r_):
                if ch in pal:
                    s.px(x, y, pal[ch])
        p[n] = s
    glyphs(p, lambda hot_, close: enamel(*(("e04a50", "98182a") if close else ("641a28", "381019")), hot, "ffe0d070", False, 24, 7) if hot_ else enamel(*(("8a1628", "5c0f1e") if close else ("35121b", "210b11")), dim, None, False, 24, 7), "ffe6b0", "ffffff", 24)
    rims(p, (L, L), (G[3], G[4]), (G[1], G[3]), (G[4], "6a4226"), (G[3], G[3], G[4]), (G[0], G[1], G[3]))
    vial(p, L, G[:4], ("ffb0a0", "d8323f", "6d0f20"), ("ff9c8c", "e03a46", "ab1c2f", "6d0f20"), "14060a")
    start(p, [(rgb("8a1628"), rgb("4e0d19")), (rgb("b02236"), rgb("6d1222")), (rgb("5c0f1e"), rgb("9a1c30"))], L, [(G[2], G[3]), (G[1], G[2]), (G[0], G[1])], G[1], 2)
    # the desks: a rose window for each: unlit, with windows on it, under the pointer, the one shown
    for name, rim, petal, eye in (("rose", (G[3], G[4]), ("2c0c14", "1d070d"), G[4]), ("roseFull", (G[2], G[3]), ("7d1222", "4f0b17"), G[2]),
                                  ("roseHover", (G[1], G[2]), ("b02236", "7d1222"), G[1]), ("roseOn", (G[0], G[1]), ("ff6a5e", "d8323f"), "ffffff")):
        k = Plate(26, 26, [0, 0, 0, 0])
        for y in range(26):
            for x in range(26):
                dx, dy = x - 12.5, y - 12.5
                r, a = np.hypot(dx, dy), np.arctan2(dy, dx)
                lit = dx + dy < 0
                lobe = 6.2 + 2.6 * abs(np.cos(3 * a))       # six petals
                c = None
                if r < 12.9:
                    c = L
                if r < 11.9:
                    c = rim[0] if lit else rim[1]
                if r < 10.1:
                    c = L
                if r < lobe:
                    c = petal[0] if r > 4 and lit or r > 6.5 else petal[1]
                if 2.9 < r < 8.4 and abs(np.cos(3 * a)) < .2:
                    c = rim[1]                              # the lead between them
                if r < 2.9:
                    c = L
                if r < 2:
                    c = eye
                if c:
                    k.px(x, y, c)
        p[name] = k
    return p


# ---------------------------------------------------------------- Mephisto: iron and lava
def mephisto():
    p = {}
    S = ["a79dae", "776d80", "544a59", "393140", "241e2a", "15101a"]    # iron
    F = ["fff0a0", "ffb63e", "f4742a", "b53a1c", "6b1c16"]              # lava
    L = "080406"
    PAL = {"#": L, "0": S[0], "1": S[1], "2": S[2], "3": S[3], "4": S[4], "5": S[5], "a": F[0], "b": F[1], "c": F[2], "d": F[3], "e": F[4]}

    def frame(live):
        w = Plate(56, 56, [22] * 4)
        w.ring(0, L)
        w.ring(1, S[1], S[3])
        w.ring(2, S[2], S[4])
        w.ring(3, S[3], S[5])
        w.ring(4, L)
        w.ring(5, F[3] + "ff" if live else S[4], F[4] if live else S[5])
        w.ring(6, (F[4] if live else L) + "70")
        q = dict(PAL) if live else {**PAL, "a": S[0], "b": S[1], "c": S[2], "d": S[3], "e": S[4]}
        w.corners([              # a hooked claw of iron over the corner, a coal in its palm
            "####..............",
            "#012####..........",
            "#1001123######....",
            "##10112222233###..",
            ".#11#4444443333##.",
            ".#124####55554433#",
            ".#124#dcd#########",
            ".##24#cbac#45#....",
            "..#24#dbcd#5#.....",
            "..#24##dd##4#.....",
            "..#234####44#.....",
            "..#2345#5454#.....",
            "..#2345##44#......",
            "..##345#.##.......",
            "...#345#..........",
            "...##34#..........",
            "....#34#..........",
            ".....##...........",
        ], q)
        # a rivet on each beam
        for x in (28,):
            for X, Y in ((x, 2), (x, 53), (2, x), (53, x)):
                w.px(X, Y, S[0])
                w.px(min(55, X + 1), Y, L)
        w.tile = False
        return w
    p["window"], p["windowOff"] = frame(True), frame(False)

    def slab(live):
        t = Plate(96, 32, [0, 2, 0, 4], True)
        g, g2 = noise(96, 32, 3), noise(96, 32, 5, 4)
        for y in range(32):
            for x in range(96):
                v = .5 + .22 * (g2[y, x] - .5) + .14 * (g[y, x] - .5) - .011 * y
                a, b = rgb("1a1319"), rgb("4a3d47" if live else "352c33")
                t.px(x, y, [a[i] + (b[i] - a[i]) * max(0, min(1, v)) for i in range(3)] + [255])
        t.fill(0, 0, 96, 1, "ffffff2c")
        t.fill(0, 27, 96, 1, L)
        # the seam it is welded with: a thread of lava, hotter here and there
        for x in range(96):
            h = .5 + .5 * np.sin(x * 2 * np.pi / 48) * np.cos(x * 2 * np.pi / 32 + 1)
            c = F[1] if h > .74 else F[2] if h > .42 else F[3]
            if not live:
                c = S[4] if h > .5 else S[5]
            t.px(x, 28, F[4] if live else S[5])
            t.px(x, 29, c)
            t.px(x, 30, F[3] if live and h > .5 else F[4] if live else L)
        t.fill(0, 31, 96, 1, L)
        return t
    p["title"], p["titleOff"] = slab(True), slab(False)

    def iron(a, b, hi, low, rivets=S[1], hot=None, n=28, sl=9):
        k = Plate(n, n, [sl] * 4)
        k.grad(1, 1, n - 2, n - 2, a, b)
        k.ring(0, L, L, 1)
        k.ring(1, hi, low, 1)
        k.fill(2, n - 3, n - 4, 1, "00000060")
        k.px(1, 1, hi)
        if rivets:
            for X in (4, n - 5):
                for Y in (4, n - 5):
                    k.px(X, Y, rivets)
                    k.px(X + 1, Y + 1, "00000090")
        if hot:
            k.fill(3, n - 2, n - 6, 1, hot)
        # a chipped corner
        k.clear(0, 0)
        k.px(n - 2, 1, L)
        k.px(1, n - 2, L)
        return k
    c = iron("100b0d", "0c0809", "00000000", "3a2e36", "3a2e36")
    c.ring(1, "050203", "3a2e36")
    p["card"] = c
    f = iron("070405", "0c0708", "020101", "4a3a40", None, None, 24, 7)
    p["field"] = f
    p["fieldOn"] = iron("0c0505", "1a0908", F[3], F[2], None, None, 24, 7)
    p["key"] = iron("40363f", "292129", "6b5f6a", "1a131a")
    p["keyHover"] = iron("4d3d40", "3a2322", "9a7a70", "b53a1c", "c87a4a", F[2])
    p["keyDown"] = iron("1a1216", "2a1a1b", "0c0709", "6b1c16")
    p["keyOn"] = iron("4a1712", "8e2d17", "c8542a", "ffb63e", F[1], F[0])
    p["keyLit"] = iron("c04a1c", "f08a30", "ffd070", "fff0a0", F[0], "ffffff")
    m = Plate(40, 40, [14] * 4)
    m.ring(0, L)
    m.ring(1, S[1], S[3])
    m.ring(2, S[3], S[4])
    m.ring(3, L)
    m.ring(4, F[4] + "90")
    m.corners(["###.......", "#01####...", "#1012233##", "##1#444433", ".#14#dc###", ".#24dbc#..", ".#24#d#...", ".#234##...", "..#34#....", "..#34#...."], PAL)
    p["menu"] = m
    r = Plate(32, 20, [10, 6, 10, 6])
    r.grad(1, 1, 30, 18, "5c1c12", "9c3417")
    r.ring(0, L, L, 1)
    r.ring(1, "c8542a", F[1], 1)
    r.fill(1, 2, 3, 16, F[2])
    r.fill(1, 2, 1, 16, F[0])
    p["row"] = r
    b = Plate(96, 48, [0, 10, 0, 2], True)
    g, g2 = noise(96, 48, 11), noise(96, 48, 13, 6)
    for y in range(48):
        for x in range(96):
            v = .45 + .3 * (g2[y, x] - .5) + .16 * (g[y, x] - .5) - .006 * y
            a_, b_ = rgb("120c10"), rgb("3c3139")
            b.px(x, y, [a_[i] + (b_[i] - a_[i]) * max(0, min(1, v)) for i in range(3)] + [255])
    b.fill(0, 0, 96, 1, L)
    b.fill(0, 1, 96, 1, S[1])
    b.fill(0, 2, 96, 1, S[2])
    b.fill(0, 3, 96, 2, S[4])
    b.fill(0, 5, 96, 1, L)
    for x in range(96):
        h = .5 + .5 * np.sin(x * 2 * np.pi / 48 + 2) * np.cos(x * 2 * np.pi / 32)
        b.px(x, 6, F[2] if h > .72 else F[3] if h > .45 else F[4])
    for x in range(8, 96, 24):
        b.px(x, 3, S[0])
        b.px(x + 1, 3, S[2])
        b.px(x + 1, 4, L)
    p["bar"] = b
    p["bay"] = iron("0a0507c0", "100a0cc0", "020101", "4a3a44", "4a3a44", None, 24, 7)

    def switch(on):
        s = Plate(40, 20, [0, 0, 0, 0])
        s.fill(1, 1, 38, 18, "0b0708")
        s.ring(0, L, L, 1)
        s.ring(1, S[1], S[3], 1)
        s.ring(2, S[3], S[4])
        g_ = noise(40, 20, 21, 2)
        for y in range(4, 16):
            for x in range(4, 36):
                if on:
                    h = .25 + .5 * g_[y, x] + .28 * (y - 4) / 12
                    s.px(x, y, F[0] if h > .9 else F[1] if h > .68 else F[2] if h > .42 else F[3])
                else:
                    s.px(x, y, "150e11" if g_[y, x] > .4 else "1d1518")
        x0 = 21 if on else 3
        s.grad(x0, 2, 16, 16, S[1], S[3])
        s.fill(x0, 2, 16, 1, S[0])
        s.fill(x0, 2, 1, 16, S[0])
        s.fill(x0 + 15, 2, 1, 16, S[5])
        s.fill(x0, 17, 16, 1, L)
        if on:
            s.fill(x0 - 1, 3, 1, 14, F[4])
        for y, r_ in enumerate(["1....1", "11..11", "111111", "1.11.1", "111111", ".1111.", "..11.."]):   # an imp on the lever
            for x, ch in enumerate(r_):
                if ch == "1":
                    s.px(x0 + 5 + x, 6 + y, (F[1] if y < 3 else F[2]) if on else S[5])
        return s
    p["switchOff"], p["switchOn"] = switch(False), switch(True)
    g = Plate(24, 12, [6, 5, 6, 5])
    g.fill(1, 1, 22, 10, "070405")
    g.ring(0, L, L, 1)
    g.ring(1, S[3], S[2], 1)
    g.ring(2, L)
    p["groove"] = g
    s = Plate(48, 8, [0, 0, 0, 0], True)
    for y in range(8):
        for x in range(48):
            h = .5 + .28 * np.sin(x * 2 * np.pi / 24 + y * .9) + .24 * np.sin(x * 2 * np.pi / 16 - y * 1.3 + 1) - .07 * abs(y - 3.5)
            s.px(x, y, F[0] if h > .82 else F[1] if h > .58 else F[2] if h > .3 else F[3])
    p["level"] = s
    for n, k in (("thumb", 0), ("thumbHover", 1)):
        s = Plate(18, 24, [0, 0, 0, 0])
        pal = dict(PAL)
        if k:
            pal.update({"c": F[1], "d": F[2], "b": F[0]})
        # a simpler, symmetric mask: horns, a brow, two burning eyes, a chin
        m_ = np.full((24, 18), "", object)
        half = ["#........", "##.......", "#0#......", "#01#..###", ".#01##011", ".#0111111", "..#011111", "..#01####", ".#01#abc#", ".#01##bc1", ".#0111#11",
                ".#0111111", ".#01111#1", "..#0111#1", "..#01#111", "...#1#c#c", "...#01#b#", "....#0111", "....#0111", ".....#011", "......#01", ".......#0", "........#", "........."]
        for y, r_ in enumerate(half):
            for x, ch in enumerate(r_):
                if ch != ".":
                    m_[y, x] = ch
                    m_[y, 17 - x] = {"0": "2", "1": "2"}.get(ch, ch)
        for y in range(24):
            for x in range(18):
                if m_[y, x]:
                    s.px(x, y, pal[m_[y, x]])
        p[n] = s
    glyphs(p, lambda hot, close: iron(*(("e0481e", "8e1f14") if close else ("5a4038", "3a2322")), F[1], F[2], None, None, 24, 7) if hot else iron("3a3038", "221a20", "6b5f6a", "1a131a", None, F[4] if close else None, 24, 7), "e8dfe4", "fff6dc", 24)
    rims(p, (L, L), (S[2], S[4]), (F[2], F[1]), ("050203", S[3]), None, None)
    for n in ("rim", "rimOn"):              # a rivet in each corner
        for X in (3, 15):
            for Y in (3, 15):
                p[n].px(X, Y, S[1] if n == "rim" else F[1])
                p[n].px(X + 1, Y + 1, "00000090")
    vial(p, L, S[:4], ("fff0a0", "f4742a", "6b1c16"), F[:4], "0c0507")
    start(p, [(rgb("463b45"), rgb("241d24")), (rgb("5a3e38"), rgb("3a2020")), (rgb("3a1510"), rgb("8e2d17"))], L, [(S[1], S[3]), (F[2], F[3]), (F[1], F[2])], F[1], 1)
    return p


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "shell" / "assets" / "chrome"
    table = []
    for theme, make in (("classic", classic), ("relic", relic), ("mephisto", mephisto)):
        d = out / theme
        d.mkdir(parents=True, exist_ok=True)
        rows = []
        for name, plate in make().items():
            f = (d / f"{name}.png").resolve()
            f.parent.mkdir(parents=True, exist_ok=True)
            plate.save(f)
            if "/" in name:
                continue
            rows.append(f'        "{name}": {{ "w": {plate.w}, "h": {plate.h}, "s": {plate.slice}, "tile": {str(plate.tile).lower()} }}')
        table.append(f'    "{theme}": {{\n' + ",\n".join(rows) + "\n    }")
    (ROOT / "shell" / "widgets" / "Plates.js").write_text(
        ".pragma library\n\n// Written by art/chrome/bake.py: each plate's size and its slices (left, top, right, bottom).\nvar plates = {\n"
        + ",\n".join(table) + "\n};\n")


if __name__ == "__main__":
    main()
