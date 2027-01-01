"""What each theme makes of a pointer."""
import numpy as np
from shapes import *  # noqa: F401,F403

HOT, MID, HAND, PALM = (4, 4), (16, 16), (13, 4), (17, 14)


class Look:
    """Names → (hot spot, frames, ms a frame). A theme gives its arrow, hands and wait, the rest is
    cut from the shared outlines in its own material."""
    smooth = False
    edge = "#0a0506"
    badge, badge_size = (24.6, 23.6), .95
    wait_frames, wait_ms = 12, 90
    arrow_frames, arrow_ms = 1, 0

    def bare(self):
        """The arrow with room for a badge."""
        return self.arrow(0)

    def cursors(self):
        arrow = self.arrow
        out = {
            "default": (HOT, [arrow(i) for i in range(self.arrow_frames)], self.arrow_ms),
            "pointer": (HAND, [self.point()], 0),
            "grab": (PALM, [self.open()], 0),
            "grabbing": (PALM, [self.closed()], 0),
            "text": (MID, [self.cut(beam, 0)], 0),
            "vertical-text": (MID, [rotated(self.cut(beam, 0), 90)], 0),
            "crosshair": (MID, [self.cut(cross, 0)], 0),
            "move": (MID, [self.cut(four, 1)], 0),
            "ew-resize": (MID, [self.cut(double, 1)], 0),
            "ns-resize": (MID, [self.cut(lambda p: double(turned(p, 90)), 1)], 0),
            "nwse-resize": (MID, [self.cut(lambda p: double(turned(p, 45)), 1)], 0),
            "nesw-resize": (MID, [self.cut(lambda p: double(turned(p, -45)), 1)], 0),
            "not-allowed": (MID, [self.cut(no, 2)], 0),
            "zoom-in": ((13, 13), [self.cut(lens, 0) + placed(self.cut(plus, 0), (13, 13), .8)], 0),
            "zoom-out": ((13, 13), [self.cut(lens, 0) + placed(self.cut(minus, 0), (13, 13), .8)], 0),
        }
        for name, mark in (("help", question), ("copy", plus), ("context-menu", rows)):
            out[name] = (HOT, [self.bare() + placed(self.cut(mark, 0), self.badge, self.badge_size)], 0)
        out["wait"] = (MID, [self.wait(i / self.wait_frames) for i in range(self.wait_frames)], self.wait_ms)
        out["progress"] = (HOT, [self.bare() + placed(self.wait(i / self.wait_frames), self.badge, .52) for i in range(self.wait_frames)], self.wait_ms)
        return out


# ---------------------------------------------------------------- Classic: brass, ivory, the cat
class Classic(Look):
    edge = "#1c0f0a"
    wait_frames, wait_ms = 12, 80
    brass = Material(("#2e1407", "#6a3610", "#a8661c", "#e0a23c", "#fff0b0"), .65, 18, fill=.02)
    ivory = Material(("#7a6250", "#b8a189", "#ecdcc0", "#fff9ea"), .2, 12, fill=.22)
    red = Material(("#4a0a10", "#9c1f26", "#e2483f", "#ffa184"), .45, 18, fill=.1)
    dark = Material(("#0d0a12", "#221a2c", "#3c2f4a", "#6d5a80"), .5, 20, fill=.1)
    pink = Material(("#8a3a48", "#d06f7c", "#ff9fa8", "#ffd0d0"), .3, 14, fill=.3)
    label = Material(("#7a2038", "#d8426a", "#ff7d92", "#ffd0c0"), .1, 10, fill=.35)

    def fur(self, period=3.7):
        def stripes(q):
            # tabby bars that come in from the sides and do not meet
            side = np.abs(q[:, 0] - 17)
            s = np.cos((q[:, 1] + .35 * side - 24.2) * 2 * np.pi / period)
            return np.where((s > .15) & (side > 1.7) & (q[:, 1] > 19.4), .56, 1.0)
        return Material(("#6a2c12", "#b85a20", "#ee9244", "#ffc47a", "#ffe3ae"), .1, 8, fill=.1, tint=stripes)

    def cut(self, f, kind):
        m = self.red if kind == 2 else self.brass
        out = [(lambda p: plate(p, f(p), 1.5, .9), m)]
        if kind == 1:
            out.append((lambda p: ball(p, (16, 16, 1.2), (2.1, 2.1, 1.7)), self.ivory))
        return out

    def arrow(self, i=0):
        return [(lambda p: plate(p, polygon(p, ARROW), 1.7, 1.0), self.brass),
                (lambda p: plate(p, polygon(p, ARROW) + 1.55, 1.1, .7, 1.25), self.ivory)]

    def paw(self, toes, pad, arm=17.5, pads=True, r=2.5, wide=5.2):
        cx = 16.6
        out = [(lambda p: union(limb(p, (pad[0], pad[1], 0), (cx + .3, 25.6, 0), wide, 4.5),
                                np.minimum.reduce([ball(p, (x, y, .4), (r, r * 1.16, r)) for x, y in toes]), 1.1), self.fur())]
        if pads:
            out.append((lambda p: np.minimum.reduce([ball(p, (x, y - .2, 2.5), (1.25, 1.6, 1)) for x, y in toes]
                        + [union(ball(p, (pad[0], pad[1] + .8, wide - .5), (3.3, 2.3, 1.4)), ball(p, (pad[0], pad[1] - .8, wide - .5), (2, 1.8, 1.3)), .8)]), self.pink))
        return out

    def point(self):
        return self.paw([(13, 7), (18.4, 7.9), (9.2, 12.3), (22.6, 12.4)], (16, 15.6))

    def open(self):
        return self.paw([(12.5, 6.9), (19.6, 6.9), (7.7, 12.3), (24.4, 12.3)], (16, 15.4), r=2.9, wide=5.9)

    def closed(self):
        out = self.paw([(12.9, 12.2), (18.1, 12), (9.2, 14.6), (22, 14.4)], (15.8, 17.2), pads=False, r=2.9)
        claws = [(12.9, 9.6), (18.1, 9.4), (8.3, 12.6), (22.9, 12.4)]
        return out + [(lambda p: np.minimum.reduce([limb(p, (x, y + 1.9, 2.9), (x, y - .7, 2.2), .8, .25) for x, y in claws]), self.ivory)]

    def wait(self, t):
        out = [(lambda p: box(p, (16, 16, 0), (11, 7.4, 1.8), 1.3), self.dark),
               (lambda p: np.maximum(np.abs(box(flat(p), (16, 16, 0), (11, 7.4, 9), 1.3)) - .75, np.abs(p[:, 2]) - 2.5), self.brass),
               (lambda p: box(p, (16, 14.9, 1.7), (8.6, 4.6, .7), .5), self.ivory),
               (lambda p: box(p, (16, 11.3, 2), (8.6, 1.1, .6), .3), self.label)]
        for x in (11.9, 20.1):
            c = (x, 15.9)
            out.append((lambda p, c=c: np.maximum(np.hypot(p[:, 0] - c[0], p[:, 1] - c[1]) - 2.9, np.abs(p[:, 2] - 2.2) - .6), self.dark))

            def spokes(p, c=c):
                x, y = p[:, 0] - c[0], p[:, 1] - c[1]
                a = np.arctan2(y, x) - 2 * np.pi * t / 3
                r = np.hypot(x, y)
                a = (a + np.pi / 3) % (2 * np.pi / 3) - np.pi / 3
                arm = np.maximum(np.abs(r * np.sin(a)) - .5, r - 2.5)
                return np.maximum(np.minimum(np.where(np.cos(a) > 0, arm, 9), r - .95), np.abs(p[:, 2] - 2.9) - .5)
            out.append((spokes, self.ivory))
        return out


# ---------------------------------------------------------------- Relic: gold and rubies
class Relic(Look):
    edge = "#1a0a06"
    badge = (9, 25)
    wait_frames, wait_ms = 16, 85
    gold = Material(("#3a1d08", "#8a5216", "#d09a2c", "#f8da70", "#fffcd6"), .6, 20, fill=.06)
    steel = Material(("#3a2410", "#7a5526", "#bb8c3c", "#eac871", "#fff2c0"), .55, 24, fill=.04)
    ruby = Material(("#3a000c", "#8f0c22", "#e0283f", "#ff8f8f"), .95, 26, fill=.22)

    def cut(self, f, kind):
        out = [(lambda p: blade(p, f(p), 1.15, 2.2), self.ruby if kind == 2 else self.gold)]
        if kind == 1:
            out.append((lambda p: ball(p, (16, 16, 1.6), (2.3, 2.3, 1.9)), self.ruby))
        if kind == 2:
            out.append((lambda p: np.hypot(np.hypot(p[:, 0] - 16, p[:, 1] - 16) - 10.5, p[:, 2]) - .75, self.gold))
        return out

    def arrow(self, i=0):
        head = mirrored([(0, 0), (7.5, 3.6), (13.2, 7.3), (14.6, 6.6), (12.8, 3.4), (12.4, 1.2)])
        return [(lambda p: blade(along(p), polygon(along(p), head), .75, 3), self.gold),
                (lambda p: limb(along(p), (11.5, 0, 0), (22.5, 0, 0), 1.25, 1.05), self.steel),
                (lambda p: np.minimum(ball(along(p), (24, 0, 0), 2), np.minimum(
                    limb(along(p), (18.4, -2.6, 0), (18.4, 2.6, 0), .9), ball(along(p), (21, 0, 0), 1.5))), self.gold),
                (lambda p: ball(along(p), (13.4, 0, 1.2), (2.5, 2, 1.8)), self.ruby)]

    def hand(self, pose):
        def plates(q):        # the joints of a gauntlet
            return np.where(np.sin(q[:, 1] * 2 * np.pi / 3.3) > .72, .55, 1.0) * np.where(q[:, 1] > 19, 1 / np.where(np.sin(q[:, 1] * 2 * np.pi / 3.3) > .72, .55, 1.0), 1.0)
        mail = Material(("#3a1d08", "#8a5216", "#d09a2c", "#f8da70", "#fffcd6"), .6, 20, fill=.06, tint=plates)
        return [(lambda p: knuckles(p, pose, .15), mail),
                (lambda p: np.minimum(box(p, (17.6, 26, 0), (7.4, 1.3, 3.1), .9), box(p, (17.6, 28.6, 0), (6, 1.9, 2.5), .9)), self.steel),
                (lambda p: ball(p, (17.6, 21.3, 2.3), (2.3, 2.3, 1.6)), self.ruby)]

    def point(self):
        return self.hand(POINT)

    def open(self):
        return self.hand(OPEN)

    def closed(self):
        return self.hand(CLOSED)

    def wait(self, t):
        a = 2 * np.pi * t

        def hoop(p, big, spin, tilt, r):
            q = p - np.array([16, 16, 0.])
            c, s = np.cos(spin), np.sin(spin)
            x, z = q[:, 0] * c + q[:, 2] * s, -q[:, 0] * s + q[:, 2] * c
            c, s = np.cos(tilt), np.sin(tilt)
            x, y = x * c + q[:, 1] * s, -x * s + q[:, 1] * c
            return np.hypot(np.hypot(x, y) - big, z) - r
        return [(lambda p: hoop(p, 11, 0, 0, 1.15), self.gold),
                (lambda p: np.minimum(hoop(p, 8.9, a / 2 + .5, .5, .85), hoop(p, 8.9, a / 2 + .5 + np.pi / 2, -.5, .85)), self.steel),
                (lambda p: np.minimum(ball(p, (16, 4.2, 0), 1.6), ball(p, (16, 27.8, 0), 1.6)), self.gold),
                (lambda p: ball(p, (16, 16, 0), 3.1), self.ruby)]


# ---------------------------------------------------------------- Mephisto: obsidian and lava
class Mephisto(Look):
    edge = "#0a0304"
    wait_frames, wait_ms = 14, 85
    arrow_frames, arrow_ms = 10, 130
    stone = Material(("#120c12", "#2a1f29", "#55434f", "#a08a95", "#f2dde0"), .6, 22, fill=.05)
    hot = Material(("#8a1404", "#f2480f", "#ffa52e", "#fff0a8"), 0, 9, glow=1.0)
    bone = Material(("#4a3528", "#9a8268", "#e2cfaa", "#fff8e0"), .3, 14, fill=.12)
    iron = Material(("#150d10", "#33262b", "#665158", "#b39ca0", "#f6e6e2"), .5, 18, fill=.06)
    SHARD = [(4, 4), (3.6, 14), (4.6, 23.2), (8.2, 19.4), (10.6, 26.6), (14.8, 24.2), (12.7, 17.9), (19.4, 17.4), (13.4, 11.8)]

    def molten(self, phase):
        """Lava that brightens and dims as it runs."""
        return Material(("#8a1404", "#f2480f", "#ffa52e", "#fff0a8"), 0, 9, glow=1.0,
                        tint=lambda q: .78 + .3 * np.sin(2 * np.pi * phase - (q[:, 0] + q[:, 1]) * .32))

    def stoned(self, f, m=None, phase=0.0, rim=1.15):
        """Cut stone, a molten line along its edge."""
        return [(lambda p: blade(p, f(p) + rim, .95, 3), m or self.stone),
                (lambda p: plate(p, np.maximum(f(p), -f(p) - rim), .8, .4), self.molten(phase))]

    def cut(self, f, kind):
        out = self.stoned(f, rim=.7)
        if kind == 1:
            out.append((lambda p: ball(p, (16, 16, 1.4), (1.7, 1.7, 1.6)), self.hot))
        if kind == 2:
            return [(lambda p: blade(p, f(p), 1.1, 2), Material(("#4a0408", "#b3121a", "#ff4a2c", "#ffc070"), .3, 14, fill=.15)),
                    (lambda p: np.minimum.reduce([chain(p, [(16 + 6.2 * s, 7.6, .5), (16 + 9.6 * s, 5.4, .5), (16 + 10.2 * s, 1.8, .5)], [1.7, 1.2, .25], .4)
                                                  for s in (-1, 1)]), self.bone)]
        return out

    def arrow(self, i=0):
        t = i / self.arrow_frames
        crack = [(6.2, 8.4), (7.4, 11.8), (6.9, 14.2), (9.3, 16.6), (11, 21.6)]
        branch = [(7.4, 11.8), (11, 13.6), (14, 15.4)]

        def d(p):
            return polygon(p, self.SHARD)

        def lava(p):
            q = flat(p)
            lines = np.minimum(chain(q, [(x, y, 0) for x, y in crack], [.35, .65, .6, .7, .35], .2), chain(q, [(x, y, 0) for x, y in branch], [.55, .5, .25], .2))
            return np.maximum(lines, np.abs(p[:, 2]) - np.minimum(-(d(p) + 1.1) * .95, 3) - .35)
        return self.stoned(d, phase=t) + [(lava, self.molten(t))]

    def claw(self, pose):
        def skin(q):
            return np.where(np.sin(q[:, 1] * 2 * np.pi / 2.7 + q[:, 0] * .6) > .8, .7, 1.0)
        hide = Material(("#2a0a0c", "#661a18", "#a8382a", "#e07a50", "#ffd0a0"), .35, 14, fill=.08, tint=skin)
        nails = []
        for f in fingers(pose):
            (x, y), (u, v), r = f
            n = np.hypot(x - u, y - v)
            dx, dy = (x - u) / n, (y - v) / n
            nails.append(((x - dx * .3, y - dy * .3), (x + dx * 3.1, y + dy * 3.1), r))
        return [(lambda p: knuckles(p, pose, .3), hide),
                (lambda p: np.minimum.reduce([limb(p, (*a, 1.1), (*b, .6), r * .82, .2) for a, b, r in nails]), self.bone),
                (lambda p: box(p, (17.6, 27.4, 0), (6.9, 2, 3), .9), self.iron),
                (lambda p: np.minimum.reduce([ball(p, (x, 27.4, 2.9), .95) for x in (13.4, 17.6, 21.8)]), self.hot)]

    def lowered(self, pose, by):
        down = lambda f: ((f[0][0], f[0][1] + by), f[1], f[2])
        return dict(index=down(pose["index"]), rest=[down(f) for f in pose["rest"]], thumb=pose["thumb"])

    def point(self):
        return self.claw(self.lowered(POINT, 1.9))

    def open(self):
        return self.claw(self.lowered(OPEN, 1.6))

    def closed(self):
        return self.claw(CLOSED)

    def wait(self, t):
        a = 2 * np.pi * t
        blink = max(.08, 1 - max(0, 1 - abs(t - .5) / .12))

        def eye(p, grow=0.0):
            x, y = (p[:, 0] - 16), np.abs(p[:, 1] - 16)
            return y - (4.2 * blink + .5 + grow) * np.sqrt(np.clip(1 - (x / (7.1 + grow)) ** 2, 0, 1)) + np.clip(np.abs(x) - 7.1 - grow, 0, 99)

        def arc(p):
            x, y = p[:, 0] - 16, p[:, 1] - 16
            w = (np.arctan2(y, x) - a) % (2 * np.pi)
            tail = np.clip((w - .6 * np.pi) / (1.4 * np.pi), 0, 1)
            return np.hypot(np.hypot(x, y) - 10.6, p[:, 2] - 1.5) - (1.35 * tail - .1)
        horns = [[(8.2, 8, 0), (5.4, 5.6, 0), (4.8, 2, 0)], [(23.8, 8, 0), (26.6, 5.6, 0), (27.2, 2, 0)]]
        return [(lambda p: np.hypot(np.hypot(p[:, 0] - 16, p[:, 1] - 16) - 10.6, p[:, 2]) - 1.75, self.iron),
                (lambda p: np.minimum.reduce([chain(p, h, [1.7, 1.2, .25], .4) for h in horns]), self.bone),
                (arc, self.hot),
                (lambda p: plate(p, eye(p), 1.2, .6), self.hot),
                (lambda p: np.maximum(plate(p, np.abs(p[:, 0] - 16) - 1.25 * (1 - ((p[:, 1] - 16) / 5) ** 2), 1.9, .3), eye(p, -.2)), self.stone)]


# ---------------------------------------------------------------- Serpantinum: a glass serpent
class Serp(Look):
    """`tinted` materials are baked grey and take the wallpaper's colour on the user's machine."""
    smooth = True
    edge = "#0b0f16"
    badge = (9, 25)
    wait_frames, wait_ms = 20, 65

    def scales(self, q, size=2.4):
        u, v = (q[:, 0] + q[:, 1]) / size, (q[:, 0] - q[:, 1]) / size
        return .62 + .46 * np.clip(np.abs(np.sin(np.pi * u)) * np.abs(np.sin(np.pi * v)) * 1.5, 0, 1)

    def __init__(self):
        grey = ("#161616", "#3e3e3e", "#747474", "#a8a8a8", "#ffffff")
        self.skin = Material(grey, .8, 26, fill=.06, tint=self.scales)
        self.glass = Material(grey, .85, 26, fill=.1)
        self.skin.tinted = self.glass.tinted = True
        self.pale = Material(("#3e4756", "#8793a4", "#cfd8e3", "#ffffff"), .6, 26, fill=.06)
        self.eye = Material(("#3a2a00", "#c98a10", "#ffdf6a", "#fffbe0"), .6, 20, fill=.3, glow=.5)
        self.pupil = Material(("#000000", "#06060a", "#101018", "#303040"), .9, 30)
        self.red = Material(("#4a0616", "#a81f3e", "#ee4a62", "#ffc0c4"), .7, 24, fill=.08)

    def cut(self, f, kind):
        out = [(lambda p: plate(p, f(p), 1.5, 1.15), self.red if kind == 2 else self.glass)]
        if kind == 1:
            out.append((lambda p: ball(p, (16, 16, 1.3), (1.9, 1.9, 1.5)), self.pale))
        return out

    def arrow(self, i=0):
        head = mirrored([(.6, 0), (1.2, 1.3), (5.6, 3.6), (9.2, 6.3), (12.2, 6.2), (14.6, 2.6)])
        tail = curve([(12, 0, 0), (17, .4, 0), (20.6, 3.6, 0), (24, 2, 0), (25.6, -2.4, 0), (29, -3.8, 0)], 20)
        w = np.interp(np.linspace(0, 1, 20), [0, .25, .7, 1], [2.5, 2.3, 1.5, .35])
        return [(lambda p: union(plate(along(p), polygon(along(p), head), 2.3, 1.7), chain(along(p), tail, w, .5), 1.4), self.skin),
                (lambda p: np.minimum(ball(along(p), (7.9, 2.75, 1.9), (1.7, 1.2, .9)), ball(along(p), (7.9, -2.75, 1.9), (1.7, 1.2, .9))), self.eye),
                (lambda p: np.minimum(ball(along(p), (7.9, 2.8, 2.6), (1.35, .42, .6)), ball(along(p), (7.9, -2.8, 2.6), (1.35, .42, .6))), self.pupil)]

    def hand(self, pose):
        # the serpent for a bracelet
        wrist = curve([(9.8, 27.8, 1.2), (14, 29, 3.2), (19, 28.4, 3.2), (24.4, 26.4, 1.4)], 12)
        over_ = curve([(10.4, 25.2, 1.2), (15, 26.3, 3.2), (20, 25.4, 3.2), (24.4, 26.4, 1.4)], 12)
        return [(lambda p: union(knuckles(p, pose, .8), box(p, (17.6, 27.4, 0), (5.5, 3.2, 2.3), 1.8), .8), self.pale),
                (lambda p: np.minimum(chain(p, wrist, np.linspace(.5, 1.35, 12), .3), chain(p, over_, np.linspace(1.9, 1.35, 12), .3)), self.skin),
                (lambda p: ball(p, (11, 24.9, 2.9), .6), self.eye)]

    def point(self):
        return self.hand(POINT)

    def open(self):
        return self.hand(OPEN)

    def closed(self):
        return self.hand(CLOSED)

    def wait(self, t):
        a = 2 * np.pi * t
        at = np.linspace(0, 1, 44)
        w = a + .42 + at * (2 * np.pi - .5)
        pts = np.stack([16 + 9.6 * np.cos(w), 16 + 9.6 * np.sin(w), 0 * w], -1)
        r = np.interp(at, [0, .08, .3, .8, 1], [2, 2.3, 2.35, 1.3, .3])
        hx, hy = pts[0, :2]
        d = np.array([np.sin(w[0]), -np.cos(w[0])])
        n = np.array([np.cos(w[0]), np.sin(w[0])])
        c = np.array([hx, hy])
        eyes = [(*(c + d * 1.3 + n * 1.35 * s), 2.1) for s in (-1, 1)]
        return [(lambda p: union(chain(p, pts, r, .3), limb(p, (*c, .2), (*(c + d * 3), .2), 3, 1.5), 1), self.skin),
                (lambda p: np.minimum(ball(p, eyes[0], .95), ball(p, eyes[1], .95)), self.eye),
                (lambda p: np.minimum(*[ball(p, (e[0] + d[0] * .25, e[1] + d[1] * .25, 2.8), .45) for e in eyes]), self.pupil)]
