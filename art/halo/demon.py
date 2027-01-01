"""Mephisto's familiar on the Halo: a horned head that hangs on the bar by its claws."""
import numpy as np
from sculpt import *

W, H = 96, 72
CX, CY = 48, 33

SKIN = Material(("#0c0408", "#1e0910", "#3a1118", "#5e1c1e", "#862e26", "#b04e34", "#d07c4c"), .13, 18, tint=lambda q: .86)
HAND = Material(("#0c0408", "#1c0910", "#361118", "#5a1c1e", "#843028", "#b2583c"), .14, 16, tint=lambda q: .88)
HORN = Material(("#120c0e", "#33241f", "#5f4934", "#94784e", "#c6ab74", "#ecdcae", "#fffbe6"), .25, 24, tint=lambda q: np.clip((np.abs(q[:, 0] - CX) - 9) / 17, .22, .96))
CLAW = Material(("#1a1210", "#3e3026", "#75603f", "#b39a66", "#e6d5a2", "#fffbe6"), .5, 26)
TOOTH = Material(("#2a1a12", "#6b4f34", "#ab8c5c", "#dcc690", "#fbf3cf"), .4, 20, fill=.12)
GUM = Material(("#0a0204", "#1c0509", "#330a0e", "#4a1012"), .05, 8)


def horn(p, side):
    if side < 0:      # the long one, curled up and over
        pts = curve([(-12, -15, 3), (-20, -19, 3), (-29, -18, 3), (-35, -23, 2), (-35, -29, 1), (-28, -31, 0)], 26)
        r = np.interp(np.linspace(0, 1, 26), [0, .3, .7, 1], [5.2, 4.3, 2.9, .5])
    else:             # broken off
        pts = curve([(12, -15, 3), (20, -19, 3), (27, -19, 3), (32, -23, 2)], 18)
        r = np.linspace(5.2, 3.3, 18)
    r = r * (1 + .09 * np.cos(np.arange(len(r)) * 2.2))
    return chain(p, pts, r, .6)


def scene(jaw=0.0, lid=0.0, drop=0.0, tap=(0, 0), look=(0, 0), ember=1.0, heat=0.0, rise=0.0, squint=0.0):
    """jaw: px it opens; lid: 0 open … 1 shut; drop: the head sinks; rise: it is still below."""
    centre = np.array([CX, CY + drop + rise, 0.0])

    def mir(p):
        q = p - centre
        q[:, 0] = np.abs(q[:, 0])
        return q

    def skull(p):
        q = mir(p)
        d = ball(q, (0, -9, 0), (16.5, 13, 14))
        d = union(d, ball(q, (11, 1, 4), (7.5, 6, 7)), 4)
        d = union(d, ball(q, (0, 6, 7), (11, 7, 9)), 4)
        d = union(d, limb(q, (2.5, -4.5, 14), (17, -12.5, 7), 2.7, 2.1), 2)          # the scowl
        d = union(d, limb(q, (0, -7, 13), (0, 2, 16), 1.7, 3.0), 2)                  # the nose
        d = union(d, limb(q, (3, 3, 14.5), (11.5, 7, 9), 1.3, 1.6), 1.6)             # the cheek's fold
        for y, z, l in ((-12, 14.5, 3.2), (-16.5, 11.5, 4.2), (-20.5, 7, 4.6)):                # the crest
            d = union(d, limb(q, (0, y, z - 1.5), (0, y - l, z + 1.2), 2.0, .35), .9)
        d = union(d, limb(q, (15, -4, 0), (25, -9, -4), 3.4, .5), 2.5)               # an ear
        d = carve(d, ball(q, (8, -2.6, 15.5), (5.6, 3.6, 5.6)), 1.4)                 # the eye's pit
        d = carve(d, ball(q, (1.9, 4.2, 18.5), (1.1, 1.0, 2.5)), .5)                 # a nostril
        d = carve(d, limb(q, (1.6, -12, 15.5), (2.2, -19, 12), .9, .5), .8)          # a wrinkle
        d = carve(d, limb(q, (5.5, -14, 14.5), (7.5, -20, 10), .8, .4), .8)
        d = carve(d, ball(q, (0, 12.5 + jaw * .3, 13), (10.5, 3.2 + jaw * .45, 11)), .8)
        return d

    def chin(p):
        q = mir(p) - np.array([0, jaw, 0.0])
        d = ball(q, (0, 15.5, 3.5), (11, 5.2, 9))
        d = union(d, limb(q, (11.5, 6 - jaw * .6, 1), (9, 15, 4), 2.6, 3), 2.5)
        d = union(d, limb(q, (0, 18, 9), (0, 29.5 - jaw * .4, 6), 4.2, .5), 2.5)     # the beard of horn
        d = carve(d, ball(q, (0, 11.4, 9), (8.8, 3.1, 9)), .8)
        return d

    def horns(p):
        q = p - centre
        return np.minimum(horn(q, -1), horn(q, 1))

    def teeth(p):
        q = mir(p)
        d = np.full(len(q), 1e9)
        for x, l, r in ((1.5, 3.2, 1.05), (4.1, 3.6, 1.15), (7.0, 6.2, 1.55), (9.6, 3.0, 1.0)):
            z = 15.2 - x * x * .055
            d = np.minimum(d, limb(q, (x, 9.3, z), (x * .98, 9.5 + l, z + .4), r, .25))
        for x, l, r in ((2.8, 2.9, 1.0), (5.6, 4.9, 1.35), (8.4, 2.6, .95)):
            z = 12.6 - x * x * .05
            d = np.minimum(d, limb(q, (x, 14.8 + jaw, z), (x, 14.6 + jaw - l, z + .6), r, .25))
        return d

    def throat(p):
        return ball(mir(p), (0, 12.5 + jaw * .5, 4), (9, 3 + jaw * .5, 5))

    def eyes(p):
        return ball(mir(p), (8, -2.4, 10.6), (3.5, 2.3, 3.0))

    def lids(p):
        q = mir(p)
        cut = -2.4 - 3.4 + lid * 6.6 + squint
        return np.maximum(ball(q, (8, -2.4, 10.9), (4.6, 3.6, 3.7)), q[:, 1] - cut - (q[:, 0] - 8) * -.22)

    def arms(p, claws):
        out = np.full(len(p), 1e9)
        for s in (-1, 1):
            q = p - np.array([CX, CY, 0.0])
            q[:, 0] *= s
            up = 2.6 * tap[0 if s < 0 else 1]
            if not claws:
                d = chain(q, [(14, 6 + drop * .4, -8), (25, 2 + drop * .3, -7), (34, -8, -1)], [4.0, 3.5, 3.3], 1.5)
                d = union(d, ball(q, (34.5, -7.5, 2.5), (6.6, 4.4, 4)), 2.5)
                out = np.minimum(out, d)
            for i, x in enumerate((28.6, 32.8, 37.0, 41.0)):
                lift = up * (1 if i in (0, 1) else .35)
                k = (x - 34.5) * .16
                a, b, c, e = (x - k, -8, 5), (x, -3.6 - lift * .8, 7.6), (x + k, .8 - lift, 6.6), (x + k * .2 - .6, 9.6 - lift, 4.4)
                f = limb(q, c, e, 1.55, .2) if claws else chain(q, [a, b, c], [1.9, 2.0, 1.5], .8)
                out = np.minimum(out, f) if claws else union(out, f, .9)
        return out

    hot = Material(("#3a0804", "#8c1c06", "#e8500e", "#ff9a24", "#ffe08a"), 0, 1, glow=1.0,
                   tint=lambda q: np.clip(.30 + .62 * (q[:, 1] - centre[1] - 9) / (5 + jaw), .2, 1) * (1 - .018 * (q[:, 0] - CX) ** 2 / (1 + jaw * .2)))
    parts = [(skull, SKIN), (chin, SKIN), (horns, HORN), (teeth, TOOTH), (throat, hot if heat > 0 else GUM),
             (lambda p: arms(p, False), HAND), (lambda p: arms(p, True), CLAW)]
    eye = Material(("#5a0e06", "#c03008", "#ff6a10", "#ffa428", "#ffe07a"), 0, 1, glow=1.0) if ember > .1 else GUM
    parts += [(eyes, eye), (lids, SKIN)]
    return parts, centre


def frame(**kw):
    look, ember, heat = kw.get("look", (0, 0)), kw.get("ember", 1.0), kw.get("heat", 0.0)
    lid = kw.get("lid", 0.0)
    parts, c = scene(**kw)

    def bump(q, mat):
        # leathery skin, rings on the horns are in their shape
        s = np.isin(mat, (0, 1, 5, 8)).astype(float)
        x, y, z = q.T
        return np.stack([np.sin(x * 1.9 + np.sin(y * 1.3) * 1.6) * .11, np.sin(y * 2.1 + np.sin(x * 1.1) * 1.8) * .11, 0 * x], -1) * s[:, None]

    raw = render(parts, W, H, under=rgb("#ff5a14") * .42, rim=rgb("#ff8c4a") * .30, bump=bump)
    im = crisp(raw)
    yy, xx = np.mgrid[0:H, 0:W] + .5
    fire = np.zeros((H, W))
    if ember > .1 and lid < .85:
        for s in (-1, 1):
            ex, ey = CX + s * 8 + look[0] * 1.5, c[1] - 2.2 + look[1] * 1.0
            # the slit of the pupil in the burning eye, and a point of white heat beside it
            px, py = int(np.floor(ex)), int(np.floor(ey))
            for y in range(py - 1, py + 2):
                if 0 <= y < H and im[y, px, 3] > 0 and im[y, px, 0] > .55:
                    im[y, px, :3] = rgb("#2a0604")
            if 0 <= py - 1 < H and lid < .3:
                im[py - 1, px - 1, :3] = rgb("#fffbe0")
            im[..., :3] = np.where((np.hypot(xx - CX - s * 8, yy - c[1] + 2.4) < 4.4)[..., None] & (im[..., 3:] > 0), im[..., :3] * (.35 + .65 * ember), im[..., :3])
            fire += np.exp(-(((xx - CX - s * 8) / 2.4) ** 2 + ((yy - c[1] + 2.2) / 1.6) ** 2)) * ember * (1 - lid)
    if heat:
        fire += np.exp(-(((xx - CX) / 7) ** 2 + ((yy - c[1] - 13) / (1.5 + kw.get("jaw", 0) * .6)) ** 2)) * heat * .3
    if fire.any():
        im = bloom(im, fire, "#ff6a18", 2, .55)
    return im


FRAMES = (
    [dict(), dict(drop=.5, jaw=.3), dict(drop=1.0, jaw=.6),                                     # 0-2 breath
     dict(lid=.5), dict(lid=1.0),                                                               # 3-4 blink
     dict(tap=(0, .5)), dict(tap=(0, 1)), dict(tap=(.5, 0)), dict(tap=(1, 0)),                  # 5-8 fingers
     dict(jaw=1.4, heat=.35), dict(jaw=3.2, heat=.8, drop=.5), dict(jaw=4.4, heat=1, drop=1), dict(jaw=2.4, heat=.6, drop=.5),  # 9-12 song
     dict(jaw=3.0, heat=.7, squint=-.6), dict(jaw=6.5, heat=1.2, squint=-1, drop=-1), dict(jaw=-.4, squint=1.2, drop=1), dict(jaw=.4, squint=.6),  # 13-16 snap
     dict(lid=.45, ember=.7, drop=1), dict(lid=.75, ember=.4, drop=2, jaw=-.5), dict(lid=1, ember=0, drop=3, jaw=-1),                    # 17-19 sleep
     dict(rise=-26, ember=0, lid=1), dict(rise=-15, ember=0, lid=1), dict(rise=-6, ember=.5, lid=.5), dict(rise=2, lid=.2)]  # 20-23 comes
    + [dict(look=(x, y)) for y in (-1, 0, 1) for x in (-1, 0, 1)])                              # 24-32 watches the pointer
