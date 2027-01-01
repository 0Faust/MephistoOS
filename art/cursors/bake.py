"""Bake the themes' pointers: python3 art/cursors/bake.py [theme | theme-dark …]

Ordinary cursors: the same clean shapes in every theme, smooth at every size. A theme only gives
its colours and how round the corners are (STYLES). One unit is a pixel of a 24 px cursor, the
canvas is 32×32 units.

Writes shell/assets/cursors/<theme>/<size>.png (the frames in a grid, left to right) and
cursors.json. For the themes that take the wallpaper's colour <size>-tint.png says where it goes
(red: how light, green: how much of the pixel it is) and is left out of <size>.png.
scripts/cursors.py turns them into an Xcursor theme.
"""
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "shell/assets/cursors"
SIZES = (24, 32, 36, 48, 64, 72, 96)
COLS = 8
FRAMES, MS = 30, 33
RED = "#e5484d"

# fill: top, bottom (a colour, or how light the wallpaper's colour is there); mark: what turns in the ring
STYLES = {
    "classic": dict(fill=("#fffaf0", "#f1dfc0"), line="#4a2c18", mark="#d08a2a", round=.5),
    "relic": dict(fill=("#fff8de", "#ecc05c"), line="#3b220c", mark="#c62f48", round=.3),
    "mephisto": dict(fill=("#fff1e8", "#f08c5c"), line="#2c0f0d", mark="#8f1620", round=.3),
    "serp": dict(fill=(.97, .74), line=.13, mark=.5, round=.8),
    "mosaic": dict(fill=(.92, .92), line=.14, mark=.55, round=.6),
    # the dark ones: nearly black, with a light line to be seen on black
    "classic-dark": dict(fill=("#3d2c21", "#1c120c"), line="#f0dfc0", mark="#e09a36", round=.5),
    "relic-dark": dict(fill=("#35281a", "#160f08"), line="#e9c264", mark="#e0435c", round=.3),
    "mephisto-dark": dict(fill=("#36262a", "#140b0e"), line="#f28b60", mark="#ff6a3a", round=.3),
    "serp-dark": dict(fill=(.24, .08), line=.8, mark=.66, round=.8),
    "mosaic-dark": dict(fill=(.12, .12), line=.88, mark=.62, round=.6),
}


# ---- outlines: distances to them, negative inside ----
def segment(p, a, b, r):
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.clip(((p - a) @ (b - a)) / max((b - a) @ (b - a), 1e-9), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * (b - a), axis=-1) - r


def rounded(p, c, half, r):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def melt(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def polygon(p, pts, r=0.0):
    """A polygon with its outer corners rounded by r, no bigger than it was."""
    v = np.asarray(pts, float)
    if r:
        e = np.roll(v, -1, 0) - v
        turn = np.sign(np.sum(v[:, 0] * np.roll(v, -1, 0)[:, 1] - np.roll(v, -1, 0)[:, 0] * v[:, 1]))
        n = np.stack([-e[:, 1], e[:, 0]], -1) / np.linalg.norm(e, axis=-1, keepdims=True) * turn
        n0 = np.roll(n, 1, 0)
        v = v + r * (n + n0) / (1 + np.sum(n * n0, -1, keepdims=True))
    d, sign = np.full(len(p), np.inf), np.ones(len(p))
    for a, b in zip(v, np.roll(v, 1, 0)):
        d = np.minimum(d, segment(p, a, b, 0))
        up = np.stack([p[:, 1] >= a[1], p[:, 1] < b[1], (b - a)[0] * (p - a)[:, 1] > (b - a)[1] * (p - a)[:, 0]])
        sign = np.where(up.all(0) | (~up).all(0), -sign, sign)
    return d * sign - r


def spin(p, degrees, c=(16, 16)):
    a = np.radians(degrees)
    x, y = (p - c).T
    return np.stack([c[0] + x * np.cos(a) + y * np.sin(a), c[1] - x * np.sin(a) + y * np.cos(a)], -1)


def mirrored(pts, c=16):
    return pts + [(x, 2 * c - y) for x, y in reversed(pts) if y != c]


# ---- the cursors ----
def arrow(p, r):
    """The usual arrow: its left side upright, the same on both sides of its middle line."""
    a = np.radians(22.5)
    half = [(0, 0), (18.6 * np.cos(a), 18.6 * np.sin(a)), (13.9, 2.15), (21.2, 2.15)]
    pts = half + [(u, -v) for u, v in reversed(half[1:])]
    return polygon(p, [(4 + u * np.sin(a) + v * np.cos(a), 4 + u * np.cos(a) - v * np.sin(a)) for u, v in pts], r)


def hand(fingers, thumb, top):
    def shape(p, r):
        d = np.minimum.reduce([segment(p, (x, y), (x, 19), w) for x, y, w in fingers])
        left, right = fingers[0][0] - fingers[0][2], fingers[-1][0] + fingers[-1][2]
        mid, half = (left + right) / 2, (right - left) / 2
        d = np.minimum(d, rounded(p, (mid, (top + 27) / 2), (half, (27 - top) / 2), 4.6))
        return melt(d, segment(p, *thumb), 1.6)

    def creases(p):
        xs = [(a[0] + a[2] + b[0] - b[2]) / 2 for a, b in zip(fingers, fingers[1:])]
        return np.minimum.reduce([segment(p, (x, top - 2), (x, top + 2.6), .42) for x in xs])
    return shape, creases


POINT = hand([(13, 5.9, 1.9), (16.8, 13.1, 1.9), (20.6, 13.7, 1.9), (24.2, 15, 1.7)], ((8.6, 17.4), (13, 22.6), 1.9), 15.6)
OPEN = hand([(12.4, 8, 1.85), (16.1, 6.2, 1.85), (19.8, 7, 1.85), (23.3, 9.6, 1.65)], ((7.6, 16.6), (13, 22.4), 1.85), 15.2)
FIST = hand([(12.4, 13.6, 1.85), (16.1, 12.9, 1.85), (19.8, 13.3, 1.85), (23.3, 14.6, 1.65)], ((9.4, 18.4), (13, 21.6), 1.85), 15.6)


def beam(p, r):
    return np.minimum.reduce([rounded(p, (16, 16), (.9, 9), .2), rounded(p, (16, 7), (3.4, .9), .4), rounded(p, (16, 25), (3.4, .9), .4)])


def double(p, r):
    return polygon(p, mirrored([(4.6, 16), (10.4, 10.2), (10.4, 14.6), (21.6, 14.6), (21.6, 10.2), (27.4, 16)]), r * .7)


def four(p, r):
    one = mirrored([(4, 16), (8.6, 11.4), (8.6, 14.8), (23.4, 14.8), (23.4, 11.4), (28, 16)])
    return np.minimum(polygon(p, one, r * .6), polygon(spin(p, 90), one, r * .6))


def cross(p, r):
    return np.minimum(rounded(p, (16, 16), (10, .9), .3), rounded(p, (16, 16), (.9, 10), .3))


def forbidden(p, r):
    q = np.hypot(*(p - 16).T)
    return np.minimum(np.abs(q - 8.6) - 1.5, np.maximum(np.abs(spin(p, 45)[:, 1] - 16) - 1.4, q - 8.6))


def lens(p, r):
    return np.minimum(np.abs(np.hypot(*(p - 13).T) - 7.3) - 1.15, segment(p, (19, 19), (25.4, 25.4), 1.6))


def plus(p, r):
    return np.minimum(rounded(p, (16, 16), (4.2, 1.15), .3), rounded(p, (16, 16), (1.15, 4.2), .3))


def minus(p, r):
    return rounded(p, (16, 16), (4.2, 1.15), .3)


def rows(p, r):
    return np.minimum.reduce([rounded(p, (16, y), (4.6, .95), .4) for y in (12.2, 16, 19.8)])


def question(p, r):
    x, y = (p - (16, 12.9)).T
    bow = np.where((x > 0) | (y < 0), np.abs(np.hypot(x, y) - 3.1), np.hypot(x, y - 3.1))
    bow = np.where((x < 0) & (y < 0) | (x >= 0) | (y > 2), bow, np.hypot(x + 3.1, y)) - 1.1
    return np.minimum(np.minimum(bow, segment(p, (16, 16), (16, 17.6), 1.1)), np.hypot(p[:, 0] - 16, p[:, 1] - 21.2) - 1.35)


def at(shape, to, size):
    return lambda p, r: shape((p - to) / size + 16, r) * size


def ring(t, c=(16, 16), size=1.0):
    """The usual wait: a ring, and a piece of it going round."""
    def track(p, r):
        return (np.abs(np.hypot(*(p - c).T) / size - 9) - 1.75) * size

    def piece(p, r):
        x, y = ((p - c) / size).T
        a = 2 * np.pi * t - np.pi / 2
        u, v = x * np.cos(a) + y * np.sin(a), np.abs(-x * np.sin(a) + y * np.cos(a))
        w = np.radians(52)
        end = np.hypot(u - 9 * np.cos(w), v - 9 * np.sin(w))
        return (np.where(np.arctan2(v, u) < w, np.abs(np.hypot(u, v) - 9), end) - 1.75) * size
    return [(track, "fill"), (piece, "mark")]


def cursors():
    """name → (hot spot, frames); a frame is [(shape, what it is filled with)]."""
    tip, mid = (4, 4), (16, 16)
    solid = lambda f: [(f, "fill")]
    badge = lambda f: [[(arrow, "fill"), (at(f, (22.6, 22.8), .9), "fill")]]
    turned = lambda f, a: lambda p, r: f(spin(p, a), r)
    hold = lambda h: [[(h[0], "fill"), (lambda p, r: np.maximum(h[1](p), h[0](p, r)), "line")]]
    return {
        "default": (tip, [solid(arrow)]),
        "pointer": ((13, 4), hold(POINT)),
        "grab": ((17, 15), hold(OPEN)),
        "grabbing": ((17, 15), hold(FIST)),
        "text": (mid, [solid(beam)]),
        "vertical-text": (mid, [solid(turned(beam, 90))]),
        "crosshair": (mid, [solid(cross)]),
        "move": (mid, [solid(four)]),
        "ew-resize": (mid, [solid(double)]),
        "ns-resize": (mid, [solid(turned(double, 90))]),
        "nwse-resize": (mid, [solid(turned(double, 45))]),
        "nesw-resize": (mid, [solid(turned(double, -45))]),
        "not-allowed": (mid, [[(forbidden, "red")]]),
        "zoom-in": ((13, 13), [solid(lens) + [(at(plus, 13, .8), "fill")]]),
        "zoom-out": ((13, 13), [solid(lens) + [(at(minus, 13, .8), "fill")]]),
        "help": (tip, badge(question)),
        "copy": (tip, badge(plus)),
        "context-menu": (tip, badge(rows)),
        "wait": (mid, [ring(i / FRAMES) for i in range(FRAMES)]),
        "progress": (tip, [solid(arrow) + ring(i / FRAMES, (22.8, 22.6), .56) for i in range(FRAMES)]),
    }


# ---- painting ----
def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def blur(a, r):
    k = np.exp(-np.arange(-3 * r, 3 * r + 1) ** 2 / (2 * r * r))
    k /= k.sum()
    for axis in (0, 1):
        a = np.apply_along_axis(lambda m: np.convolve(m, k, "same"), axis, a)
    return a


def paint(job):
    """One frame: the picture without what is to be tinted, and where that goes. 0–1."""
    name, cursor, frame, size = job
    style, k, w, ss = STYLES[name], size / 24, round(size * 4 / 3), 6 if size < 64 else 4
    parts = cursors()[cursor][1][frame]
    ys, xs = np.mgrid[0:w * ss, 0:w * ss]
    p = (np.stack([xs.ravel(), ys.ravel()], -1) + .5) / ss / k
    n = len(p)
    # colour (premultiplied), alpha, the tint's share and its lightness × share
    c, a, share, light = np.zeros((n, 3)), np.zeros(n), np.zeros(n), np.zeros(n)

    def lay(d, fill, lift=0.0):
        nonlocal c, a, share, light
        on = np.clip(.5 - (d - lift) * k * ss, 0, 1)
        keep = 1 - on
        c, a, share, light = c * keep[:, None], a * keep + on, share * keep, light * keep
        down = np.clip((p[:, 1] - 4) / 22, 0, 1)
        first, last = fill if isinstance(fill, tuple) else (fill, fill)
        if isinstance(first, str):
            c = c + on[:, None] * (rgb(first) * (1 - down[:, None]) + rgb(last) * down[:, None])
        else:
            share, light = share + on, light + on * (first * (1 - down) + last * down)

    colours = {"fill": style["fill"], "line": style["line"], "mark": style["mark"], "red": RED}
    shapes = [(f(p, style["round"]), kind) for f, kind in parts]
    lay(np.minimum.reduce([d for d, _ in shapes]), "#ffffff" if shapes[0][1] == "red" else style["line"], 1.2)
    for d, kind in shapes:
        lay(d, colours[kind])
    down = lambda v: v.reshape(w, ss, w, ss, -1).mean((1, 3))
    c, a, share, light = down(c), down(a)[..., 0], down(share)[..., 0], down(light)[..., 0]
    # a light shadow under it
    drop = max(1, round(.8 * k))
    shadow = np.roll(blur(a, max(1, round(.9 * k))), drop, 0) * .32
    shadow[:drop] = 0
    full = a + shadow * (1 - a)
    safe = np.maximum(full, 1e-6)
    im = np.concatenate([c / safe[..., None], full[..., None]], -1)
    lightness = np.where(share > 1e-4, light / np.maximum(share, 1e-4), 0)
    return im, np.stack([lightness, share / safe, 0 * a], -1)


def sheet(frames, mode):
    h, w = frames[0].shape[:2]
    out = np.zeros((-(-len(frames) // COLS) * h, COLS * w, frames[0].shape[2]))
    for i, f in enumerate(frames):
        y, x = i // COLS * h, i % COLS * w
        out[y:y + h, x:x + w] = f
    return Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype("uint8"), mode)


def main():
    plan = cursors()
    at_, entry = 0, {}
    for c, (hot, frames) in plan.items():
        entry[c] = {"at": at_, "frames": len(frames), "hot": list(hot), "ms": MS if len(frames) > 1 else 0}
        at_ += len(frames)
    index = {name: {"sizes": list(SIZES), "tint": not isinstance(s["mark"], str), "columns": COLS, "cursors": entry} for name, s in STYLES.items()}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "cursors.json").write_text(json.dumps(index, indent=1) + "\n")
    order = [(c, i) for c, (_hot, frames) in plan.items() for i in range(len(frames))]
    with ProcessPoolExecutor(7) as pool:
        for name in sys.argv[1:] or STYLES:
            (OUT / name).mkdir(exist_ok=True)
            done = {s: pool.map(paint, [(name, c, i, s) for c, i in order], chunksize=4) for s in SIZES}
            for s in SIZES:
                got = list(done[s])
                sheet([g[0] for g in got], "RGBA").save(OUT / name / f"{s}.png", optimize=True)
                if index[name]["tint"]:
                    sheet([g[1] for g in got], "RGB").save(OUT / name / f"{s}-tint.png", optimize=True)
            print(name, len(order), "frames", flush=True)


if __name__ == "__main__":
    main()
