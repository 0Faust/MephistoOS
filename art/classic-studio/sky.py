# The clouds: volumes of round puffs on a flat base, lit from the upper left, cut into a few flat tones.
#   three strips of 512x128 that meet at their ends; R the tone (0 shade .. 1 lit), G when a cloud comes (0 first), A its shape
#   0: small ones far off   1: heaps   2: the deck of a grey day (covers everything)
import numpy as np, random
W, H = 512, 128
SUN = np.array([-.5, .68, .54]); SUN /= np.linalg.norm(SUN)
Y, X = np.mgrid[0:H, 0:W].astype(float)
def volume(puffs, base=None):
    """the front of a heap of balls: its depth and the way it looks"""
    z = np.full((H, W), -1e9); n = np.zeros((H, W, 3))
    for cx, cy, r, sq in puffs:
        dx = (X - cx + W / 2) % W - W / 2; dy = (Y - cy) / sq; q = r * r - dx * dx - dy * dy
        h = np.where(q > 0, np.sqrt(np.maximum(q, 0)), -1e9) + r * .12; m = h > z
        if base is not None: m &= Y <= base
        z[m] = h[m]; n[m] = np.stack([dx / r, -dy / r, np.sqrt(np.maximum(q, 0)) / r], -1)[m]
    return z > -1e8, n
def tidy(t, a, k=2):
    """no lone pixels: each takes the tone most of its neighbours have"""
    for _ in range(k if a.any() else 0):
        v = np.unique(t[a]); c = np.stack([sum(((np.roll(t, (dy, dx), (0, 1)) == q) & np.roll(a, (dy, dx), (0, 1))).astype(int) * (2 if not (dx or dy) else 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) for q in v])
        t = np.where(a, v[c.argmax(0)], t)
        m = sum(np.roll(a, d, ax).astype(int) for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1))); a = (a & (m > 1)) | (m > 3)
    return t, a
TONES = np.array([0, .25, .5, .75, 1.])
def buds(rnd, p, k=.42):
    """smaller puffs out of the big ones' tops"""
    o = []
    for cx, cy, r, sq in p:
        if r < 5: continue
        a = rnd.uniform(-.1, .2)
        while a < np.pi: q = r * k * rnd.uniform(.6, 1.15); o.append((cx + np.cos(a) * r * .84, cy - np.sin(a) * r * .84 * sq, max(2, q), sq)); a += q / r * rnd.uniform(1.3, 2)
    return o
def heap(rnd, cx, base, w, h):
    p = []; n = max(4, int(w / 7))
    for i in range(n):                                     # the crowns: high in the middle, off it a little
        u = (i + .5) / n * 2 - 1; top = h * (1 - abs(u - rnd.uniform(-.1, .25)) ** 1.7) * rnd.uniform(.72, 1.08); r = max(3, min(w * .17, top * .52) * rnd.uniform(.8, 1.15))
        p.append((cx + u * w * .44, base - max(r * .45, top - r), r, 1))
    p += buds(rnd, p)
    for i in range(n): u = (i + .5) / n * 2 - 1; r = h * .36 * (1 - .55 * abs(u)) + 2; p.append((cx + u * w * .46, base - r * .5, r, .9))
    return p
def shade(a, n, base, h, soft=0):
    l = (n * SUN).sum(-1) * .78 + .22 * np.clip((base - Y) / h, 0, 1) + .1
    return l
def strip(seed, rows):
    rnd = random.Random(seed); T = np.zeros((H, W)); G = np.zeros((H, W)); A = np.zeros((H, W), bool)
    for cx, base, w, h, come in rows:
        a, n = volume(heap(rnd, cx, base, w, h), base); l = shade(a, n, base, h)
        t = TONES[np.digitize(l, [.2, .4, .58, .76])]; t = np.where(base - Y < max(2, h * .1), 0, t); t, a = tidy(t, a)
        T[a] = t[a]; G[a] = come; A |= a
    return T, G, A
far = strip(5, [(40, 92, 46, 13, .5), (118, 100, 30, 8, .1), (190, 88, 58, 15, .3), (268, 98, 34, 9, .6), (330, 90, 44, 12, .05), (404, 99, 36, 9, .4), (470, 86, 40, 11, .7)])
big = strip(8, [(70, 58, 104, 40, .35), (196, 38, 56, 20, .2), (290, 66, 118, 44, .55), (404, 44, 78, 28, .3), (488, 30, 42, 13, .75)])
# the deck: banks of cloud one behind another, each with its lit crowns and sunk in shade lower down
rnd = random.Random(3); T = np.full((H, W), .5); base = 6.0
while base < 134:
    rnd_k = rnd.choice([1, 2, 3])
    p = []; x = 0.0; size = 21 - 13 * min(1, base / 125)
    while x < W:
        swell = .65 + .35 * np.sin(x / W * 2 * np.pi * rnd_k + base * 1.7) + rnd.uniform(-.15, .25); r = size * max(.45, swell) * 1.15
        p.append((x, base - r * .25, r, .62)); x += r * rnd.uniform(.9, 1.5)
    p += buds(rnd, p, .45)
    a, n = volume(p); top = np.where(a.any(0), a.argmax(0), 0); sink = np.clip((Y - top) / (size * 1.5), 0, 1)
    low = np.zeros((H, W), bool)
    for c in range(W): low[int(top[c]):int(min(H, base + 30)), c] = a[:, c].any()
    l = np.where(a, (n * SUN).sum(-1), 0) * .55 + .62 - .62 * sink; l = np.where(a, l, .62 - .62 * sink)
    t = TONES[np.digitize(l, [.2, .42, .66, .9])]; t, low = tidy(t, low, 3); T[low] = t[low]; base += size * 1.25
deck = (T, np.zeros((H, W)), np.ones((H, W), bool))
def sheet():
    o = np.zeros((H * 3, W, 4), np.uint8)
    for i, (t, g, a) in enumerate((far, big, deck)):
        o[i * H:(i + 1) * H] = np.stack([t * 255, g * 255, 0 * t, a * 255], -1)
    o[o[..., 3] == 0] = 0; return o
if __name__ == "__main__":
    from PIL import Image
    o = np.zeros((H * 3, W, 3)); sky = np.array([105, 165, 225.])
    lo, hi = np.array([150, 170, 205.]), np.array([255, 252, 244.])
    for i, (t, g, a) in enumerate((far, big, deck)):
        o[i * H:(i + 1) * H] = np.where(a[..., None], lo + (hi - lo) * t[..., None] if i < 2 else np.array([120, 130, 148.]) + t[..., None] * 46, sky)
    Image.fromarray(o.astype(np.uint8)).resize((W * 3, H * 9), 0).save("sky.png")
