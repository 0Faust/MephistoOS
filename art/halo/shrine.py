"""The Relic's bar: a gilded reliquary in enamel, a sun with a cross and a ruby in the middle."""
import numpy as np
from sculpt import *

S = 72
GOLD = Material(("#1c0d06", "#4a260c", "#86521a", "#bd822a", "#e4b04a", "#f8dc8a", "#fffae0"), .55, 30)
PALE = Material(("#3a2010", "#7a5228", "#bc9250", "#e8ca8c", "#fbeec6", "#ffffff"), .6, 34)
RUBY = Material(("#1c0208", "#52060f", "#9a0f1c", "#d8263a", "#ff6a6a", "#ffd0c0"), .9, 60, fill=.1)
ENAMEL = Material(("#14030a", "#360813", "#62101e", "#8f1a2a", "#b8303a"), .35, 40)
NIGHT = Material(("#0c0408", "#1a080f", "#290d17", "#38121e", "#4a1a28"), .12, 40)

CAP, MID, H = 40, 64, 34
W = CAP * 2 + MID


def turned(p, c, step, off=0.0):
    """Around a centre: every ray folded onto the one that points up. Returns (across, out, z)."""
    x, y = p[:, 0] - c, p[:, 1] - c
    a = (np.arctan2(x, -y) - off + step / 2) % step - step / 2
    r = np.hypot(x, y)
    return np.stack([r * np.sin(a), r * np.cos(a), p[:, 2]], -1)


def blade(q, r0, r1, wide, high, z=0.0):
    """A ray: a tapering roof with a ridge."""
    t = np.clip((q[:, 1] - r0) / (r1 - r0), 0, 1)
    w = wide * (1 - t) + .15
    roof = (np.abs(q[:, 0]) / w + np.abs(q[:, 2] - z) / (high * (1 - .7 * t)) - 1) * w * .6
    return np.maximum(roof, np.maximum(r0 - q[:, 1], q[:, 1] - r1))


def sun(shine=None):
    """shine: 0 … 1, a glint on its way across the gold."""
    c = S / 2
    q8 = np.pi / 4

    def rays(p):
        d = blade(turned(p, c, np.pi / 2), 25, 35.6, 3.1, 3.0)
        d = np.minimum(d, blade(turned(p, c, np.pi / 2, q8), 25, 32.5, 2.6, 2.6))
        q = turned(p, c, q8, q8 / 2)
        q[:, 0] += .7 * np.sin((q[:, 1] - 25) * 1.1)            # the small ones are flames
        return np.minimum(d, blade(q, 25, 30.5, 1.7, 2.0))

    def rings(p):
        d = np.minimum(ring(p, (c, c, 1), 25.2, 1.9), ring(p, (c, c, 1.4), 18.6, 1.25))
        return np.minimum(d, ball(turned(p, c, np.pi / 2, q8), (0, 21.9, 1.2), (2.9, 2.5, 1.9)))

    def beads(p):
        return ball(turned(p, c, np.pi / 16, np.pi / 32), (0, 25.2, 2.9), 1.05)

    def band(p):
        q = p - np.array([c, c, 0.0])
        return np.maximum(np.hypot(q[:, 0], q[:, 1]) - 25, np.abs(q[:, 2] + .6) - 1.0)

    def dish(p):
        return np.maximum(ball(p, (c, c, -22), 25.2 + 2), np.hypot(p[:, 0] - c, p[:, 1] - c) - 18)

    def cross(p):
        q = p - np.array([c, c, 0.0])
        x, y = np.abs(q[:, 0]), q[:, 1]
        up = np.abs(y)
        pole = 1.35 + .11 * np.clip(up - 5, 0, 20) ** 1.25         # the arms widen to their ends
        beam = 1.35 + .11 * np.clip(x - 5, 0, 20) ** 1.25
        v = np.maximum(x - pole, up - 14.0)
        h = np.maximum(up - beam, x - 11.5)
        flat = np.minimum(v, h)
        return np.maximum((flat + np.abs(q[:, 2] - 5.2) * .9) * .7 - .3, np.abs(q[:, 2] - 5) - 3)

    def halo(p):
        return ring(p, (c, c, 5.2), 7.6, .85)

    def stones(p):
        return ball(turned(p, c, np.pi / 2, q8), (0, 21.9, 2.9), (1.7, 1.5, 1.6))

    def heart(p):
        return ball(p, (c, c, 7.4), (2.7, 2.7, 2.3))

    def bump(q, mat):
        x, y = q[:, 0] - c, q[:, 1] - c
        r, a = np.hypot(x, y), np.arctan2(y, x)
        cut = np.cos(a * 24) * .22 * (r > 7) * np.isin(mat, (3, 4))       # guilloche under the enamel
        g = np.stack([-np.sin(a) * cut, np.cos(a) * cut, 0 * a], -1)
        return g + (np.stack([x, y, 0 * x], -1) / np.maximum(r, 1)[:, None]) * (np.sin(r * 2.6) * .16 * (mat == 4))[:, None]

    parts = [(rays, GOLD), (rings, GOLD), (beads, PALE), (band, ENAMEL), (dish, ENAMEL),
             (cross, PALE), (halo, GOLD), (stones, RUBY), (heart, RUBY)]
    im = crisp(render(parts, S, S, bump=bump), edge="#140705")
    if shine is not None:
        yy, xx = np.mgrid[0:S, 0:S] + .5
        d = (xx + yy * .55) / (S * 1.55) * 1.5 - .25 - shine
        gold = (im[..., 0] > im[..., 2] + .12) & (im[..., 1] > im[..., 2] + .06)
        g = np.exp(-(d / .055) ** 2) * (.25 + .6 * gold) * im[..., 3]
        im[..., :3] = 1 - (1 - im[..., :3]) * (1 - g[..., None] * np.array([1, .95, .78]))
    return im


def plaque():
    c = H / 2

    def mir(f):
        def g(p):
            q = p.copy()
            q[:, 0] = np.where(q[:, 0] > W / 2, W - q[:, 0], q[:, 0])
            return f(q)
        return g

    # the outline: an ogee that comes to a point, as a church window lying on its side
    top = [(24, 2.2), (20, 2.4), (17, 4.2), (16, 7.0), (13, 9.6), (9, 11.4), (5, 13.6), (2.2, c)]
    half = curve(top, 22)
    line = np.vstack([half, [(x, H - y) for x, y in half[::-1][1:]], [(W, H - 2.2), (W, 2.2)]])

    def body(p):
        return polygon(p, line)

    def frame(p):
        d = body(p)
        outer = np.hypot(np.abs(d + 1.5), np.abs(p[:, 2] - 1)) - 1.55
        inner = np.hypot(np.abs(d + 5.1), np.abs(p[:, 2] - .2)) - .62
        return np.minimum(outer, inner) * .9

    def rope(p):
        q = every(p, 4, 0)
        d = np.minimum(ball(q, (0, 3.7, 2.2), (1.25, .9, .9)), ball(q, (0, H - 3.7, 2.2), (1.25, .9, .9)))
        return np.maximum(d, 26 - p[:, 0])

    def floor(p):
        return np.maximum(body(p) + 1, np.abs(p[:, 2] + 2.4) - .8)

    def lily(p):
        q = p - np.array([23.0, c, 0.0])
        q[:, 1] = np.abs(q[:, 1])
        d = ball(q, (-3.8, 0, 1.4), (4.6, 1.7, 1.9))
        d = np.minimum(d, chain(q, curve([(1, 1, 1.4), (-1.5, 3.6, 1.6), (-5, 4.4, 1.4), (-5.2, 2.9, 1.2)], 9), np.linspace(1.3, .55, 9), .3))
        d = np.minimum(d, box(q, (1.3, 0, 1.6), (1.0, 3.0, 1.9), .7))
        return np.minimum(d, chain(q, curve([(2.5, .8, 1.4), (4.6, 2.6, 1.4), (6.2, 1.6, 1.2)], 7), np.linspace(1.0, .45, 7), .3))

    def tip(p):
        return ball(p, (4.2, c, 2.4), (2.6, 2.0, 2.0))

    def studs(p):
        return np.minimum(ball(p, (22.6, 6.3, 1.6), 1.3), ball(p, (22.6, H - 6.3, 1.6), 1.3))

    def bump(q, mat):
        # a damask in the enamel, just to be felt under the words; it repeats every 32
        x, y = q[:, 0], q[:, 1] - c
        k = np.pi / 16
        d = np.cos(x * k * 2) * np.cos(y * k * 2) + .5 * np.cos(x * k * 4) * np.cos(y * k * 4)
        e = np.stack([np.sin(x * k * 2) * np.cos(y * k * 2), np.cos(x * k * 2) * np.sin(y * k * 2), 0 * x], -1)
        return e * (.10 * np.sign(d) * (mat == 2))[:, None]

    parts = [(mir(frame), GOLD), (mir(rope), PALE), (mir(floor), NIGHT), (mir(lily), GOLD), (mir(tip), RUBY), (mir(studs), RUBY)]
    return crisp(render(parts, W, H, bump=bump), edge="#140705")


def bezel(metal, stone, size=34):
    """The round frame for what waits beside the bar."""
    c = size / 2
    parts = [(lambda p: ring(p, (c, c, 0), c - 2.6, 1.7), metal)]
    parts.append((lambda p: ball(turned(p, c, np.pi / 2), (0, c - 2.4, 1.6), (1.6, 1.3, 1.4)), stone))
    return crisp(render(parts, size, size), edge="#0c0506")
