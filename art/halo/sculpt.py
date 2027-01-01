"""A tiny sculptor: shapes as distance fields, lit and baked down to pixels.

x goes right, y down, z to the viewer; one unit is one pixel of the finished sprite.
"""
import numpy as np

SS = 4  # rays per pixel, each way
KEY = np.array([-0.50, -0.70, 0.52])
KEY = KEY / np.linalg.norm(KEY)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def ramp(*stops):
    """Colours from the deepest shadow to the highlight."""
    c = np.array([rgb(s) for s in stops])
    at = np.linspace(0, 1, len(c))
    return lambda v: np.stack([np.interp(v, at, c[:, i]) for i in range(3)], -1)


# ---- shapes: each takes the points (N,3) and gives the distance (N) ----
def ball(p, c, r):
    """An ellipsoid (a sphere with one radius)."""
    r = np.broadcast_to(np.asarray(r, float), 3)
    q = p - np.asarray(c, float)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return np.where(k0 < 1e-6, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-6))


def limb(p, a, b, ra, rb=None):
    """A capsule, its radius going from ra to rb."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    rb = ra if rb is None else rb
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=-1) - (ra + (rb - ra) * t)


def chain(p, pts, radii, k=1.0):
    d = None
    for a, b, ra, rb in zip(pts, pts[1:], radii, radii[1:]):
        e = limb(p, a, b, ra, rb)
        d = e if d is None else union(d, e, k)
    return d


def ring(p, c, big, small, flat=1.0):
    q = p - np.asarray(c, float)
    return np.hypot(np.hypot(q[:, 0], q[:, 1]) - big, q[:, 2] / flat) - small


def union(a, b, k=0.0):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def carve(a, b, k=0.0):
    return -union(-a, b, k)


def polygon(p, pts):
    """The signed distance to a flat outline (x, y)."""
    v = np.asarray(pts, float)
    q = p[:, :2]
    d = np.full(len(q), 1e9)
    s = np.ones(len(q))
    for i in range(len(v)):
        a, b = v[i], v[i - 1]
        e, w = b - a, q - a
        t = np.clip((w @ e) / max(e @ e, 1e-9), 0, 1)
        d = np.minimum(d, ((w - t[:, None] * e) ** 2).sum(-1))
        c1, c2 = q[:, 1] >= a[1], q[:, 1] < b[1]
        c3 = e[0] * w[:, 1] > e[1] * w[:, 0]
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)


def curve(pts, n=14):
    """A smooth line through the points (Catmull-Rom)."""
    v = np.asarray(pts, float)
    v = np.vstack([2 * v[0] - v[1], v, 2 * v[-1] - v[-2]])
    at = np.linspace(0, len(v) - 3 - 1e-6, n)
    out = []
    for t in at:
        i = int(t)
        f = t - i
        a, b, c, d = v[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


# ---- light ----
class Material:
    def __init__(self, colours, shine=0.25, gloss=18, glow=0.0, fill=0.0, tint=None, heat=1.0):
        self.heat = heat      # how much of the glow from below it takes
        self.tint = tint      # (points) -> a factor of the light there
        self.colours, self.shine, self.gloss, self.glow, self.fill = ramp(*colours), shine, gloss, glow, fill


def nearest(parts, p):
    d = np.stack([f(p) for f, _ in parts])
    return d.min(0), d.argmin(0)


def render(parts, w, h, key=KEY, under=None, rim=None, depth=40.0, bump=None, far=-30.0):
    """parts: [(distance function, Material)]. Returns premultiplied float RGBA (h, w, 4)."""
    ys, xs = np.mgrid[0:h * SS, 0:w * SS]
    p = np.stack([(xs.ravel() + .5) / SS, (ys.ravel() + .5) / SS, np.full(xs.size, depth)], -1)
    live = np.ones(len(p), bool)
    hit = np.zeros(len(p), bool)
    for _ in range(90):
        i = np.flatnonzero(live)
        if not len(i):
            break
        d, _m = nearest(parts, p[i])
        done = d < 0.03
        hit[i[done]] = True
        p[i, 2] -= np.where(done, 0, np.maximum(d * 0.8, 0.02))
        live[i[done | (p[i, 2] < far)]] = False
    out = np.zeros((len(p), 4))
    i = np.flatnonzero(hit)
    q = p[i]
    _d, mat = nearest(parts, q)
    e = 0.35
    n = np.stack([nearest(parts, q + o)[0] - nearest(parts, q - o)[0] for o in np.eye(3) * e], -1)
    if bump is not None:
        n = n + bump(q, mat) * np.linalg.norm(n, axis=-1, keepdims=True)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6)
    # the folds are darker, and what stands in the way of the light throws a shadow
    ao = np.ones(len(q))
    for s, k in ((1.2, .28), (2.6, .16), (5, .07)):
        ao -= k * np.clip(s - nearest(parts, q + n * s)[0], 0, s)
    ao = np.clip(ao, 0.12, 1)
    shade = np.ones(len(q))
    for s in (1.5, 3, 5, 8, 12):
        shade = np.minimum(shade, np.clip(nearest(parts, q + n * .6 + key * s)[0] / s * 4 + .35, .35, 1))
    lit = np.clip(n @ key, 0, 1) * shade
    half = key + np.array([0, 0, 1.0])
    half /= np.linalg.norm(half)
    col = np.zeros((len(q), 3))
    for m, (_f, t) in enumerate(parts):
        k = mat == m
        if not k.any():
            continue
        v = np.clip((0.16 + t.fill + 0.92 * lit[k]) * (0.35 + 0.65 * ao[k]), 0, 1)
        if t.tint is not None:
            v = np.clip(v * t.tint(q[k]), 0, 1)
        c = t.colours(v)
        c += t.shine * (np.clip(n[k] @ half, 0, 1) ** t.gloss * shade[k])[:, None] * np.array([1, .96, .86])
        if under is not None:
            c += (np.clip(n[k] @ np.array([0, .86, .5]), 0, 1) ** 2 * (0.3 + 0.7 * ao[k]))[:, None] * under * (1 - t.glow) * t.heat
        if rim is not None:
            c += (np.clip(1 - n[k][:, 2], 0, 1) ** 3 * np.clip(.4 + n[k][:, 0], 0, 1))[:, None] * rim * (1 - t.glow)
        if t.glow:
            v = (.25 + .75 * n[k][:, 2]) * (1 if t.tint is None else t.tint(q[k]))
            c = c * (1 - t.glow) + t.colours(np.clip(v, 0, 1)) * t.glow
        col[k] = c
    out[i, :3] = np.clip(col, 0, 1)
    out[i, 3] = 1
    return out.reshape(h, SS, w, SS, 4).mean((1, 3))


# ---- from light to pixels ----
def crisp(im, edge="#0a0506", outline=True, strength=0.35):
    """Hard edges, a dark line around, the inside a little sharper."""
    a = im[..., 3]
    solid = a >= 0.45
    c = im[..., :3] / np.maximum(a, 1e-6)[..., None]
    c[~solid] = 0
    w = solid.astype(float)
    near = sum(np.roll(np.roll(c, y, 0), x, 1) for x, y in ((0, 1), (0, -1), (1, 0), (-1, 0)))
    cnt = sum(np.roll(np.roll(w, y, 0), x, 1) for x, y in ((0, 1), (0, -1), (1, 0), (-1, 0)))
    c = np.where(solid[..., None], np.clip(c + strength * (c - near / np.maximum(cnt, 1)[..., None]), 0, 1), c)
    out = np.zeros_like(im)
    out[..., :3], out[..., 3] = c, w
    if outline:
        pad = np.pad(solid, 1)
        ring_ = (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:]) & ~solid
        out[ring_, :3], out[ring_, 3] = rgb(edge), 0.92
    return out


def over(back, front):
    a = front[..., 3:]
    fa = a + back[..., 3:] * (1 - a)
    c = (front[..., :3] * a + back[..., :3] * back[..., 3:] * (1 - a)) / np.maximum(fa, 1e-6)
    return np.concatenate([c, fa], -1)


def blur(a, r):
    k = np.exp(-np.arange(-3 * r, 3 * r + 1) ** 2 / (2 * r * r))
    k /= k.sum()
    for ax in (0, 1):
        a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, len(k) // 2), k, "valid"), ax, a)
    return a


def bloom(im, where, colour, r=3, power=0.8):
    """The glow of what burns, over and around the sprite."""
    g = np.clip(blur(where, r) * power, 0, 1)[..., None]
    lit = im.copy()
    lit[..., :3] = 1 - (1 - im[..., :3]) * (1 - g * rgb(colour))
    halo = np.concatenate([np.broadcast_to(rgb(colour), im.shape[:2] + (3,)), g * .7], -1)
    return over(halo, lit)


def box(p, c, half, r=0.6):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def every(p, period, at):
    """The same thing again and again along x."""
    q = p.copy()
    q[:, 0] = (q[:, 0] - at + period / 2) % period - period / 2
    return q


def noise(seed, w, h, grain):
    """Soft noise that repeats along x after w."""
    r = np.random.default_rng(seed)
    gx, gy = max(2, w // grain), max(2, h // grain + 2)
    g = r.random((gy, gx))
    x, y = np.arange(w) / w * gx, np.arange(h) / grain
    xi, yi = x.astype(int), y.astype(int)
    fx, fy = x - xi, (y - yi)[:, None]
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = g[yi][:, xi % gx] * (1 - fx) + g[yi][:, (xi + 1) % gx] * fx
    b = g[yi + 1][:, xi % gx] * (1 - fx) + g[yi + 1][:, (xi + 1) % gx] * fx
    return a * (1 - fy) + b * fy
