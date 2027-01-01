"""Mephisto's bar: forged iron over obsidian, lava in a groove, a bony wing and a skull at each end."""
import numpy as np
from sculpt import *

CAP, MID, H = 50, 92, 40
W = CAP * 2 + MID
IRON = Material(("#060508", "#100e13", "#1d1a20", "#2f2a31", "#494147", "#6e6264", "#a8988f"), .30, 24)
SPIKE = Material(("#08070a", "#19161b", "#322c32", "#575055", "#8d8180", "#d8c8ba"), .45, 26)
GLASS = Material(("#060506", "#0b0809", "#120c0e", "#1a1215", "#251a1e"), .04, 40, heat=.12)
BONE = Material(("#1a100d", "#43301f", "#7a5f3c", "#b0935f", "#dcc68e", "#fbf0cc"), .3, 20)
SKIN = Material(("#0c0507", "#1e0a0e", "#3a1217", "#561a1b", "#762a21", "#9c4629"), .1, 12)
PIT = Material(("#050203", "#0c0405", "#140607"), 0, 1)

JOINT = (36, 17)
FINGERS = [[(36, 15, 1), (26, 5, 2), (15, 2.5, 1), (4, 5, -1)],
           [(36, 16, 1), (29, 12, 2), (15, 12, 1), (1.5, 17, -1)],
           [(36, 18, 1), (31, 20, 2), (19, 23, 1), (7, 30, -1)],
           [(36, 20, 1), (31, 26, 2), (25, 31, 1), (18, 37, -1)]]


def wing(p):
    d = np.full(len(p), 1e9)
    for pts in FINGERS:
        c = curve(pts, 12)
        r = np.interp(np.linspace(0, 1, 12), [0, .34, .36, .7, .72, 1], [1.7, 1.15, 1.6, .95, 1.25, .25])
        d = np.minimum(d, chain(p, c, r, .3))
    return union(d, limb(p, (26, 5, 2), (25, -.5, 2.5), 1.3, .2), .5)     # the thumb's claw


def web(p):
    line = []
    for a, b in zip(FINGERS, FINGERS[1:]):
        a, b = np.array(a[-1][:2]), np.array(b[-1][:2])
        hub = np.array(JOINT)
        for t in np.linspace(0, .92, 7):
            e = a + (b - a) * t
            line.append(e + (hub - e) * .34 * np.sin(np.pi * t) ** .8)
    line += [FINGERS[-1][-1][:2], (36, 24), (38, 12)]
    flat = polygon(p, line)
    fold = -.8 - 1.5 * np.sin(np.arctan2(p[:, 1] - JOINT[1], JOINT[0] - p[:, 0]) * 9) ** 2
    return np.maximum(flat, np.abs(p[:, 2] - fold) - .5) * .7


def skull(p, pits=False):
    q = p - np.array([38.0, 15.5, 4.0])
    m = q.copy()
    m[:, 0] = np.abs(m[:, 0])
    if pits:
        return np.minimum(ball(m, (2.7, .6, 4.2), (1.9, 1.7, 2.2)), ball(q, (0, 8.2, 1.6), (3, 1.4, 2.2)))
    d = ball(q, (0, -1.4, 0), (6.6, 6.2, 6.2))
    d = union(d, ball(m, (3.6, 3.4, 2.4), (2.4, 1.9, 2.4)), 1.4)
    d = union(d, ball(q, (0, 5.6, 2.6), (3.6, 2.6, 3.2)), 1.6)
    d = union(d, ball(q, (0, 10.4, 1.4), (3.3, 1.5, 2.6)), .5)
    d = carve(d, ball(m, (2.7, .6, 6.2), (2.0, 1.8, 2.6)), .5)
    d = carve(d, ball(q, (0, 3.6, 6.4), (.9, 1.1, 2)), .3)
    for x in (.7, 2.1):
        d = carve(d, limb(m, (x, 7, 6.6), (x, 9, 5.6), .32), .1)
    return d


def horns(p):
    m = p - np.array([38.0, 15.5, 4.0])
    m[:, 0] = np.abs(m[:, 0])
    return chain(m, curve([(4.4, -5, 1), (8, -8.4, 1), (7.6, -13.2, 1.5)], 8), np.linspace(1.9, .3, 8), .3)


def bar(p):
    """The frame: a rail on top, two below with the groove for the lava between, an upright at each end."""
    x0, x1 = 41, W - 41
    c, hw = (x0 + x1) / 2, (x1 - x0) / 2
    top = box(p, (c, 4, 1), (hw, 2, 2.6), 1.1)
    low = np.minimum(box(p, (c, 24.6, 1), (hw, 1.3, 2.4), .7), box(p, (c, 30.8, 1), (hw, 1.4, 2.6), .9))
    q = every(p, 23, CAP + 11.5)
    clasp = np.maximum(box(q, (0, 27.7, 1.6), (1.7, 4.8, 2.6), .7), np.maximum(CAP - p[:, 0], p[:, 0] - W + CAP))
    ends = np.minimum(box(p, (x0 + 2, 17, 1.5), (2.4, 15, 3), 1), box(p, (x1 - 2, 17, 1.5), (2.4, 15, 3), 1))
    return np.minimum(np.minimum(top, low), np.minimum(clasp, ends))


def spikes(p):
    inside = np.maximum(CAP - p[:, 0], p[:, 0] - W + CAP)
    q = every(p, 46, CAP + 23)
    d = limb(q, (0, 4, 1.5), (0, -.5, 1.5), 1.9, .2)
    q = every(p, 46, CAP + 0)
    d = np.minimum(d, limb(q, (0, 4, 1.5), (0, 1, 1.5), 1.3, .2))
    for at, l in ((7, 5.5), (18, 3), (31, 6.5), (39, 2.5)):            # iron that ran and froze
        q = every(p, 46, CAP + at)
        d = np.minimum(d, limb(q, (0, 31, .6), (0, 32 + l, .6), 1.4, .25))
    q = every(p, 11.5, CAP + 5.75)
    rivet = ball(q, (0, 4, 3.6), (1.0, 1.0, .8))
    return np.maximum(np.minimum(d, rivet), inside)


def glass(p):
    return box(p, (W / 2, 15, -4), (W / 2 - 42, 10, 1), .2)


def plaque():
    def mir(f):
        def g(p, *a):
            q = p.copy()
            q[:, 0] = np.where(q[:, 0] > W / 2, W - q[:, 0], q[:, 0])
            return f(q, *a)
        return g
    n1, n2 = noise(3, MID * SS, H * SS, 11), noise(8, MID * SS, H * SS, 26)
    gy, gx = np.gradient(n1)
    fy, fx = np.gradient(n2)

    def bump(q, mat):
        i = ((q[:, 0] - CAP) * SS).astype(int) % (MID * SS)
        j = np.clip((q[:, 1] * SS).astype(int), 0, H * SS - 1)
        iron, slab = (mat == 0)[:, None], (mat == 2)[:, None]
        hammer = np.stack([gx[j, i], gy[j, i], 0 * i], -1) * 3.2
        facet = np.stack([fx[j, i], fy[j, i], 0 * i], -1) * 3.5
        return hammer * iron + facet * slab

    parts = [(bar, IRON), (spikes, SPIKE), (glass, GLASS), (mir(wing), BONE), (mir(web), SKIN),
             (mir(skull), BONE), (mir(horns), SPIKE), (mir(lambda p: skull(p, True)), PIT)]
    raw = render(parts, W, H, under=rgb("#ff5a14") * .5, bump=bump)
    im = crisp(raw)
    for x in (38, W - 39):          # embers in the skulls
        for s in (-1, 1):
            xx = x + (s * 3 if s > 0 else -2) if x < W / 2 else x + (s * 3 if s < 0 else 2)
            im[16, xx, :3], im[17, xx, :3] = rgb("#ffb040"), rgb("#d8420e")
    groove = (raw[26:30, 41:W - 41, 3] < .45)
    im[26:30, 41:W - 41, 3][groove] = 0        # the lava shows from below (forge.lava)
    return im


def lava(w=64, h=5):
    """What flows in the groove: crust drifting over the melt. It repeats after w."""
    n = .6 * noise(21, w, h * 3, 8)[::3] + .4 * noise(5, w, h * 3, 4)[::3]
    n = (n - n.min()) / (n.max() - n.min())
    c = ramp("#4a0c06", "#a8260a", "#f0580e", "#ff9a24", "#ffdc78")(n ** 1.1)
    return np.concatenate([c, np.ones((h, w, 1))], -1)
