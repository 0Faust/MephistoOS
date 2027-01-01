"""The pointers of the five themes, as shapes. One unit is one pixel of a 24 px cursor; the
canvas is 32×32 units, so a bigger cursor is the same shape looked at closer."""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "halo"))
from sculpt import Material, ball, box, carve, chain, curve, limb, polygon, ring, union  # noqa: E402

R2 = 2 ** .5


# ---- a flat outline made solid ----
def plate(p, d, thick=1.6, soft=.9, z=0.0):
    """A plate with rounded edges."""
    a = np.stack([d + soft, np.abs(p[:, 2] - z) - thick + soft], -1)
    return np.linalg.norm(np.maximum(a, 0), axis=-1) + np.minimum(a.max(-1), 0) - soft


def blade(p, d, slope=.7, top=9.0):
    """Ground to a ridge, like a blade or a cut stone."""
    return np.maximum(d, (np.abs(p[:, 2]) - np.minimum(-d * slope, top)) / (1 + slope * slope) ** .5)


def turned(p, angle, c=(16, 16)):
    a = np.radians(angle)
    q = p.copy()
    x, y = p[:, 0] - c[0], p[:, 1] - c[1]
    q[:, 0], q[:, 1] = c[0] + x * np.cos(a) + y * np.sin(a), c[1] - x * np.sin(a) + y * np.cos(a)
    return q


def moved(p, to, size=1.0, c=(16, 16)):
    """The same shape, `size` as big, its middle `c` at `to`. Distances come back in its own units."""
    q = p.copy()
    q[:, 0], q[:, 1], q[:, 2] = (p[:, 0] - to[0]) / size + c[0], (p[:, 1] - to[1]) / size + c[1], p[:, 2] / size
    return q


def placed(parts, to, size=1.0, c=(16, 16)):
    return [((lambda p, f=f: f(moved(p, to, size, c)) * size), *m) for f, *m in parts]


def rotated(parts, angle, c=(16, 16)):
    return [((lambda p, f=f: f(turned(p, angle, c))), *m) for f, *m in parts]


def along(p, tip=(4, 4)):
    """(along, across, z) of a pointer that looks up and to the left."""
    x, y = p[:, 0] - tip[0], p[:, 1] - tip[1]
    return np.stack([(x + y) / R2, (x - y) / R2, p[:, 2]], -1)


def mirrored(pts):
    return pts + [(u, -v) for u, v in reversed(pts) if v]


# ---- outlines every theme shares ----
ARROW = [(4, 4), (4, 22.2), (8.5, 18.1), (11.6, 25), (15.2, 23.4), (12.1, 16.7), (18, 16.4)]
DOUBLE = [(4.5, 16), (10.6, 9.9), (10.6, 14), (21.4, 14), (21.4, 9.9), (27.5, 16), (21.4, 22.1), (21.4, 18), (10.6, 18), (10.6, 22.1)]
HEAD4 = [(4, 16), (8.6, 11.4), (8.6, 14.5), (23.4, 14.5), (23.4, 11.4), (28, 16), (23.4, 20.6), (23.4, 17.5), (8.6, 17.5), (8.6, 20.6)]


def double(p):
    return polygon(p, DOUBLE)


def four(p):
    return np.minimum(polygon(p, HEAD4), polygon(turned(p, 90), HEAD4))


def flat(p, z=0.0):
    q = p.copy()
    q[:, 2] = z
    return q


def beam(p):
    """The text pointer's outline: a thin stem with two curved feet."""
    q = flat(p)
    d = limb(q, (16, 7.6, 0), (16, 24.4, 0), 1.05)
    for y, s in ((5.9, 1), (26.1, -1)):
        for side in (-1, 1):
            d = union(d, limb(q, (16, y + 1.9 * s, 0), (16 + 3.9 * side, y, 0), 1.1, .8), .8)
    return d


def cross(p):
    x, y = np.abs(p[:, 0] - 16), np.abs(p[:, 1] - 16)
    r = np.hypot(x, y)
    a, b = np.maximum(x, y), np.minimum(x, y)
    ticks = np.maximum(b - .95, np.maximum(4.2 - a, a - 11.6))
    return np.minimum(np.minimum(np.abs(r - 7.6) - .95, ticks), r - 1.1)


def no(p):
    q = turned(p, 45)
    r = np.hypot(p[:, 0] - 16, p[:, 1] - 16)
    bar = np.maximum(np.abs(q[:, 1] - 16) - 1.55, r - 9)
    return np.minimum(np.abs(r - 8.8) - 1.75, bar)


def plus(p, r=4.0, w=1.25):
    x, y = np.abs(p[:, 0] - 16), np.abs(p[:, 1] - 16)
    return np.minimum(np.maximum(x - r, y - w), np.maximum(x - w, y - r))


def minus(p, r=4.0, w=1.25):
    return np.maximum(np.abs(p[:, 0] - 16) - r, np.abs(p[:, 1] - 16) - w)


def question(p):
    q = flat(p)
    hook = curve([(13, 13.4, 0), (14, 11, 0), (16.4, 10.4, 0), (18.7, 12.2, 0), (17.8, 14.8, 0), (16, 16.6, 0), (16, 18.4, 0)], 12)
    return np.minimum(chain(q, hook, [1.25] * 12, .3), np.hypot(q[:, 0] - 16, q[:, 1] - 21.6) - 1.45)


def rows(p):
    return np.minimum.reduce([np.maximum(np.abs(p[:, 0] - 16) - 4.4, np.abs(p[:, 1] - y) - .95) for y in (12.4, 16, 19.6)])


def lens(p):
    return np.minimum(np.abs(np.hypot(p[:, 0] - 13, p[:, 1] - 13) - 7.2) - 1.35, limb(flat(p), (18.6, 18.6, 0), (25.4, 25.4, 0), 1.7, 2.1))


# ---- hands: (fingers, palm) as limbs ----
POINT = dict(index=((13, 5.7), (13, 16), 1.85), rest=[((16.9, 12.9), (16.9, 18), 1.85), ((20.5, 13.7), (20.5, 18.4), 1.8), ((23.8, 15.2), (23.8, 19), 1.6)],
             thumb=((8.3, 17.2), (12, 21.4), 1.75))
OPEN = dict(index=((11.4, 7), (12.6, 16), 1.8), rest=[((15.6, 5.4), (15.9, 16), 1.85), ((19.9, 6.4), (19.4, 16), 1.8), ((24, 9.6), (22.6, 17), 1.6)],
            thumb=((6.4, 15.6), (11.6, 21), 1.75))
CLOSED = dict(index=((12.2, 12.4), (12.2, 16), 1.95), rest=[((15.8, 11.6), (15.8, 16), 1.95), ((19.4, 12), (19.4, 16), 1.9), ((22.8, 13.3), (22.8, 17), 1.7)],
              thumb=((9.6, 17.6), (12.6, 20.6), 1.75))


def fingers(pose):
    return [pose["index"]] + pose["rest"] + [pose["thumb"]]


def finger(p, f, z=0.0, tip=None):
    (x, y), (u, v), r = f
    return limb(p, (x, y, z), (u, v, 0), r if tip is None else tip, r)


def palm(p, r=2.4):
    return box(p, (17.6, 20.6, 0), (6.6, 4.9, 2.4), r)


def knuckles(p, pose, k=.35):
    d = palm(p)
    for i, f in enumerate(fingers(pose)):
        d = union(d, finger(p, f, .9 if i == 0 else .4), k)
    return d
