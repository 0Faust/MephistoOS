"""Mosaic's pointers: flat, thin dark edge, white inside, one tile in the wallpaper's colour."""
import numpy as np
from shapes import *  # noqa: F401,F403
from themes import HAND, HOT, MID, PALM, Look

INK, PAPER = "#171922", "#fbfbfe"


def c(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def tile(p, at, half, r=.9):
    q = np.abs(p[:, :2] - np.asarray(at, float)) - (half - r)
    return np.hypot(*np.maximum(q, 0).T) + np.minimum(q.max(-1), 0) - r


class Mosaic(Look):
    smooth = True
    wait_frames, wait_ms = 16, 75
    badge, badge_size = (21, 23.6), .95

    # a part: (distance in units, colour or None for the accent, strength)
    def body(self, f, colour=PAPER):
        return [(lambda p: f(p) - 1.25, INK, 1), (f, colour, 1)]

    def cut(self, f, kind):
        thin = lambda p: f(p) + (.25 if kind else .15)
        if kind == 2:
            return self.body(thin, "#f0596a")
        out = self.body(thin)
        if kind == 1:
            out += [(lambda p: tile(p, (16, 16), 2.1, .6), None, 1)]
        return out

    def head(self, p):
        return polygon(p, [(4.9, 5.8), (4.9, 20.4), (9, 16.6), (15.5, 16.6)]) - .8

    def bare(self):
        return self.body(self.head)

    def arrow(self, i=0):
        head = self.head
        box_ = lambda p: tile(p, (15.6, 21.9), 2.9, .9)
        return [(lambda p: np.minimum(head(p), box_(p)) - 1.25, INK, 1), (head, PAPER, 1), (box_, None, 1)]

    def hand(self, pose):
        def solid(p):
            q = flat(p)
            d = tile(p, (17.6, 20.8), 5.6, 2.6)
            d = np.minimum(d, np.minimum.reduce([limb(q, (*a, 0), (*b, 0), r * .86) for a, b, r in fingers(pose)]))
            return d

        def gaps(p):
            q = flat(p)
            lines = [limb(q, ((a[0] + b[0]) / 2, 14.2, 0), ((a[0] + b[0]) / 2, 17.4, 0), .38) for (a, *_), (b, *_) in zip([((pose["index"][1][0], 0),)] + [((f[1][0], 0),) for f in pose["rest"][:-1]], [((f[1][0], 0),) for f in pose["rest"]])]
            return np.maximum(np.minimum.reduce(lines), solid(p) + .2)
        cuff = lambda p: np.maximum(np.abs(p[:, 0] - 17.6) - 4.9, np.abs(p[:, 1] - 28.6) - 1.5) - .4
        return [(lambda p: np.minimum(solid(p), cuff(p)) - 1.25, INK, 1), (solid, PAPER, 1), (gaps, INK, .55), (cuff, None, 1)]

    def point(self):
        return self.hand(POINT)

    def open(self):
        return self.hand(OPEN)

    def closed(self):
        return self.hand(CLOSED)

    def wait(self, t):
        out, spots = [], [(10.6, 10.6), (21.4, 10.6), (21.4, 21.4), (10.6, 21.4)]
        sizes = []
        for i, at in enumerate(spots):
            lit = .5 + .5 * np.cos(2 * np.pi * (t - i / 4))
            lit = lit ** 2
            sizes.append((at, 3.5 + 1.2 * lit, lit))
        out.append((lambda p: np.minimum.reduce([tile(p, a, h, 1.1) for a, h, _ in sizes]) - 1.25, INK, 1))
        for a, h, lit in sizes:
            out.append((lambda p, a=a, h=h: tile(p, a, h, 1.1), PAPER, 1))
            out.append((lambda p, a=a, h=h: tile(p, a, h, 1.1), None, float(lit)))
        return out


def draw(parts, w, k):
    ss = 4
    ys, xs = np.mgrid[0:w * ss, 0:w * ss]
    p = np.stack([(xs.ravel() + .5) / ss / k, (ys.ravel() + .5) / ss / k, np.zeros(xs.size)], -1)
    rgb_, a, m = np.zeros((len(p), 3)), np.zeros(len(p)), np.zeros(len(p))
    for f, colour, much in parts:
        on = np.clip(.5 - f(p) * k * ss, 0, 1) * much
        rgb_ = rgb_ * (1 - on[:, None]) + on[:, None] * (c(colour) if colour else np.array([.62] * 3))
        m = m * (1 - on) + on * (colour is None)
        a = a + on * (1 - a)
    mean = lambda v: v.reshape(w, ss, w, ss, -1).mean((1, 3))
    A, C, M = mean(a), mean(rgb_), mean(m)
    im = np.concatenate([C / np.maximum(A, 1e-6), A], -1)
    return np.clip(im, 0, 1), np.full(A.shape[:2], .62), (M / np.maximum(A, 1e-6))[..., 0]
