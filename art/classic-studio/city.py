# The city behind the glass: three layers of depth, drawn pixel by pixel.
# albedo RGBA per layer + a light map: R when the window comes on (1..250, 0 none), G its colour, B what it does
import numpy as np, random
from PIL import Image
W, H = 400, 200            # the window's view with a margin for the parallax
rnd = random.Random(11)
def hx(h): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
def mul(c, k): return tuple(max(0, min(255, int(v * k))) for v in c)
class Layer:
    def __init__(s): s.a = np.zeros((H, W, 4), np.uint8); s.l = np.zeros((H, W, 3), np.uint8)
    def r(s, x, y, w, h, c):
        x0, y0, x1, y1 = max(0, int(x)), max(0, int(y)), min(W, int(x + w)), min(H, int(y + h))
        if x1 > x0 and y1 > y0: s.a[y0:y1, x0:x1] = (*c, 255); s.l[y0:y1, x0:x1] = 0
    def p(s, x, y, c): s.r(x, y, 1, 1, c)
    def lit(s, x, y, w, h, thr, col, act=0): 
        x, y = int(x), int(y)
        if x >= 0 and y >= 0: s.l[y:y+h, x:x+w] = (thr, col, act)
    def line(s, x0, y0, x1, y1, c):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1): s.p(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)
WARM, COOL, PINK, TEAL, RED, WHITE = 20, 60, 100, 140, 180, 220
far, mid, near = Layer(), Layer(), Layer()
def thr(p): return rnd.randint(1, 250) if rnd.random() < p else 0

# ---- far: silhouettes ----
c0 = hx("#8d93ad")
x = -4
while x < W:
    w = rnd.choice([9, 12, 14, 17, 21]); top = rnd.randint(88, 128) - int(18 * np.exp(-((x - 185) / 70) ** 2)); c = mul(c0, rnd.uniform(.9, 1.08))
    far.r(x, top, w, H, c); far.r(x, top, 1, H, mul(c, 1.12)); far.r(x + w - 3, top, 3, H, mul(c, .88))
    if rnd.random() < .5: far.r(x + w // 4, top - 4, w // 2, 4, mul(c, .97))
    if rnd.random() < .3: far.r(x + w // 2, top - 11, 1, 11, mul(c, .9))
    for yy in range(top + 3, 170, 3):
        for xx in range(x + 2, x + w - 2, 2):
            if rnd.random() < .5: far.p(xx, yy, mul(c, .86))
            if (t := thr(.28)): far.lit(xx, yy, 1, 1, t, rnd.choice([WARM, WARM, COOL]))
    x += w + rnd.choice([-2, 0, 1, 3])
def spire(L, cx, base, c, s=1.0):
    tiers = [(30, 92), (24, 74), (18, 58), (12, 45), (7, 36)]
    for w, t in tiers:
        L.r(cx - w // 2, t, w, base, c); L.r(cx - w // 2, t, 2, base, mul(c, 1.14)); L.r(cx + w // 2 - 3, t, 3, base, mul(c, .84)); L.r(cx - w // 2, t, w, 1, mul(c, 1.22))
    for i, w in enumerate((5, 3, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1)): L.r(cx - w // 2, 35 - i, w, 1, mul(c, 1.05 if i % 2 else .9))
    for yy in range(48, 165, 4):
        for xx in range(cx - 13, cx + 14, 3):
            if L.a[yy, xx, 3] and L.a[yy, xx + 1, 3]:
                L.r(xx, yy, 1, 2, mul(c, .72))
                if (t := thr(.5)): L.lit(xx, yy, 1, 2, t, WARM)
    L.lit(cx, 22, 1, 1, 1, RED, 255); 
    for w_, t in tiers[2:4]: L.lit(cx - w_ // 2, t, w_, 1, 6, WHITE)
spire(far, 196, H, hx("#9a9cb6"))

# ---- mid: towers ----
def tower(L, x, w, top, c, ww=2, wh=3, gx=4, gy=6, p=.5, kind=0):
    L.r(x, top, w, H, c); L.r(x, top, 1, H, mul(c, 1.2)); L.r(x + w - 4, top, 4, H, mul(c, .78)); L.r(x - 1, top, w + 2, 2, mul(c, 1.16)); L.r(x - 1, top + 2, w + 2, 1, mul(c, .7))
    if kind == 1:
        for xx in range(x + 3, x + w - 4, gx): L.r(xx - 1, top + 5, 1, H, mul(c, 1.12))
    for yy in range(top + 6, H, gy):
        if kind == 2: L.r(x + 2, yy - 2, w - 6, 1, mul(c, 1.12))
        for xx in range(x + 3, x + w - 3 - ww, gx):
            L.r(xx, yy, ww, wh, mul(c, .52)); L.r(xx, yy, ww, 1, mul(c, .7))
            if (t := thr(p)): L.lit(xx, yy, ww, wh, t, rnd.choice([WARM, WARM, WARM, COOL, TEAL] if rnd.random() < .5 else [WARM]), 10 if rnd.random() < .05 else 0)
def mast(L, x, y, h, c):
    for i in range(h):
        w = 1 + i * 5 // h; L.p(x - w, y - h + i, c); L.p(x + w, y - h + i, c)
        if i % 4 == 0: L.r(x - w, y - h + i, 2 * w + 1, 1, c)
    L.r(x, y - h - 5, 1, 6, c); L.lit(x, y - h - 5, 1, 1, 1, RED, 250)
tower(mid, -2, 30, 104, hx("#8a7f97")); tower(mid, 30, 22, 84, hx("#7c86a3"), kind=1); tower(mid, 54, 34, 112, hx("#9a8a93"), 3, 3, 5, 6, kind=2)
tower(mid, 92, 26, 92, hx("#767d9c"), 2, 2, 3, 4, kind=2); tower(mid, 120, 34, 118, hx("#8f7f8e")); tower(mid, 156, 20, 100, hx("#8189a6"), kind=1)
tower(mid, 214, 30, 86, hx("#7a82a2"), 2, 4, 4, 6, kind=1); tower(mid, 246, 38, 116, hx("#97868f"), 3, 3, 5, 6, kind=2); tower(mid, 288, 24, 78, hx("#8590ac"), 2, 2, 3, 4, kind=2)
tower(mid, 314, 32, 108, hx("#8c7d92")); tower(mid, 348, 24, 92, hx("#7c84a0"), kind=1); tower(mid, 374, 30, 112, hx("#968892"), 3, 3, 5, 6)
mast(mid, 300, 78, 24, hx("#5a5a70")); mast(mid, 41, 84, 16, hx("#5a5a70"))
mid.r(222, 78, 14, 8, hx("#6d7491")); mid.r(360, 88, 6, 4, hx("#6d7491"))
# a big screen on a tower
mid.r(250, 126, 28, 17, hx("#2c2a3a")); mid.r(251, 127, 26, 15, hx("#3c3a50")); mid.lit(251, 127, 26, 15, 1, PINK, 200)

# ---- near: the block across the street ----
def house(x, w, top, c, win="#5a6a86", fw=7, fh=10, gx=14, gy=18, cornice=True, off=6):
    L = near; L.r(x, top, w, H, c)
    for yy in range(top, H):                                   # brick: courses, the joints staggered
        if (yy - top) % 3 == 2: L.r(x, yy, w, 1, mul(c, .88))
        for xx in range(x + ((yy - top) // 3 % 2) * 3, x + w, 6):
            if (yy - top) % 3 != 2: L.p(xx, yy, mul(c, .9))
            if rnd.random() < .05: L.r(xx + 1, yy, 4, 1, mul(c, rnd.choice([.84, 1.13])))
    L.r(x + w - 3, top, 3, H, mul(c, .72)); L.r(x, top, 1, H, mul(c, 1.25))
    if cornice:
        k = hx("#b9a58f"); L.r(x - 2, top - 3, w + 4, 2, mul(k, 1.12)); L.r(x - 2, top - 1, w + 4, 2, k); L.r(x - 1, top + 1, w + 2, 1, mul(k, .6))
        for xx in range(x, x + w, 4): L.r(xx, top + 2, 2, 2, mul(k, .8))
    for yy in range(top + 11, H, gy):
        for xx in range(x + off, x + w - fw - 3, gx):
            k = hx("#c9b59b"); L.r(xx - 1, yy - 2, fw + 2, 2, k); L.r(xx - 1, yy + fh, fw + 2, 2, mul(k, .9)); L.r(xx - 1, yy + fh + 2, fw + 2, 1, mul(c, .6))
            L.r(xx, yy, fw, fh, mul(hx(win), .55)); L.r(xx, yy, fw, 1, mul(hx(win), .35)); L.r(xx + 1, yy + 1, 2, 3, mul(hx(win), 1.0)); L.p(xx + 3, yy + 1, mul(hx(win), .8))
            t = thr(.62); col = rnd.choice([WARM, WARM, WARM, WARM, COOL, PINK, TEAL]); act = 60 if rnd.random() < .12 else 0
            if t: L.lit(xx, yy, fw, fh, t, col, act)
            r_ = rnd.random()
            if r_ < .35: L.r(xx, yy, fw, rnd.choice([3, 4, 5]), mul(hx("#d8ccb4"), .8))       # a blind
            elif r_ < .55: L.r(xx, yy, 2, fh, hx("#a8556a")); L.r(xx + fw - 2, yy, 2, fh, hx("#a8556a"))
            elif r_ < .66: L.r(xx + 1, yy + fh - 3, 3, 3, hx("#3f7a4c"))
            L.r(xx + fw // 2, yy, 1, fh, mul(k, .75)); L.r(xx, yy + fh // 2, fw, 1, mul(k, .75))
def tank(x, y, r=9):
    L = near; w = hx("#8f5f42"); d = hx("#4a3a40")
    for s in (-r + 1, -2, 2, r - 2): L.r(x + s, y - 11, 1, 11, d)
    L.line(x - r + 1, y - 1, x + r - 2, y - 10, d); L.line(x - r + 1, y - 10, x + r - 2, y - 1, d); L.r(x - r, y - 12, 2 * r, 1, d)
    for xx in range(-r, r): L.r(x + xx, y - 26, 1, 14, mul(w, 1.25 - .6 * (xx + r) / (2 * r) - (.14 if xx % 3 == 0 else 0)))
    for yy in (-24, -18, -14): L.r(x - r, y + yy, 2 * r, 1, mul(w, .62))
    for i in range(7): L.r(x - r - 1 + i * (r + 1) // 7, y - 27 - i, 2 * (r + 1) - 2 * (i * (r + 1) // 7), 1, mul(hx("#6b5560"), 1.2 - i * .05))
    L.p(x, y - 34, d)
house(-6, 62, 138, hx("#a5604a")); house(56, 48, 124, hx("#8f5560"), fw=6, fh=9, gx=12, gy=16); house(104, 74, 146, hx("#b07a56"))
house(178, 52, 134, hx("#94604f"), fw=6, gx=13); house(230, 78, 150, hx("#a66a5a")); house(308, 44, 130, hx("#8b6068"), fw=6, fh=9, gx=12, gy=16); house(352, 60, 142, hx("#b0785a"))
tank(80, 121); tank(262, 147, 8); tank(20, 135, 8)
def hut(x, y, w, h, c): near.r(x, y - h, w, h, c); near.r(x, y - h, w, 1, mul(c, 1.25)); near.r(x + w - 2, y - h, 2, h, mul(c, .7)); near.r(x + 3, y - h + 4, 4, h - 4, mul(c, .5))
hut(200, 131, 18, 11, hx("#8d7f86")); hut(322, 127, 14, 9, hx("#857a86")); hut(128, 143, 16, 8, hx("#93857f"))
for x, y in ((120, 143), (156, 143), (240, 147), (296, 147), (374, 139)): near.r(x, y - 8, 5, 8, hx("#9a5b4a")); near.r(x - 1, y - 9, 7, 2, hx("#c2a58c")); near.r(x + 3, y - 7, 2, 7, hx("#70423a"))
def aerial(x, y, h): near.r(x, y - h, 1, h, hx("#3b3646")); [near.r(x - 4 + i, y - h + 1 + i * 2, 9 - 2 * i, 1, hx("#3b3646")) for i in range(3)]
aerial(44, 135, 15); aerial(216, 120, 14); aerial(338, 127, 16); aerial(168, 143, 13)
# a washing line, a vertical neon sign, a fire escape
near.line(134, 133, 158, 133, hx("#3b3646")); near.r(133, 130, 1, 13, hx("#3b3646")); near.r(158, 130, 1, 13, hx("#3b3646"))
for i, c in enumerate(("#d98a94", "#e8dcc4", "#6f9bbd", "#dcb463")): near.r(137 + i * 5, 134, 4, 5 + i % 2, hx(c))
G = {"H": ["101", "101", "111", "101", "101"], "O": ["111", "101", "101", "101", "111"], "T": ["111", "010", "010", "010", "010"], "E": ["111", "100", "110", "100", "111"], "L": ["100", "100", "100", "100", "111"]}
near.r(226, 138, 9, 37, hx("#2b2433")); near.r(226, 138, 9, 1, hx("#57475f"))
for i, ch in enumerate("HOTEL"):
    for yy, row in enumerate(G[ch]):
        for xx, b in enumerate(row):
            if b == "1": near.p(229 + xx, 141 + i * 7 + yy, hx("#c98aa0")); near.lit(229 + xx, 141 + i * 7 + yy, 1, 1, 1, PINK, 100 + i)
for yy in range(150, 200, 18):
    near.r(74, yy, 24, 1, hx("#2f2a38")); near.r(74, yy - 5, 24, 1, hx("#2f2a38"))
    for xx in range(74, 98, 3): near.r(xx, yy - 5, 1, 5, hx("#2f2a38"))
    near.line(78, yy + 17, 92, yy, hx("#2f2a38"))
if __name__ == "__main__":
    o = Image.new("RGB", (W * 3, H * 3))
    sky = np.zeros((H, W, 3)); 
    for y in range(H): sky[y] = (110 + y * .6, 170 + y * .3, 220 + y * .1)
    day = sky.copy(); nig = np.zeros((H, W, 3)); 
    for y in range(H): nig[y] = (16 + y * .25, 16 + y * .16, 44 + y * .25)
    cols = {20: (255, 205, 120), 60: (170, 210, 255), 100: (255, 110, 170), 140: (120, 235, 210), 180: (255, 70, 60), 220: (255, 240, 220)}
    for L, hz in ((far, .5), (mid, .22), (near, .0)):
        m = L.a[..., 3] > 0; day[m] = L.a[m][:, :3] * (1 - hz) + day[m] * hz
        nig[m] = L.a[m][:, :3] * np.array([.2, .2, .36]) * (1 - hz) + nig[m] * hz
        for k, c in cols.items():
            q = (L.l[..., 0] > 0) & (L.l[..., 0] < 150) & (L.l[..., 1] == k); nig[q] = np.array(c) * (1 - hz * .8)
    Image.fromarray(np.vstack([day, nig]).clip(0, 255).astype(np.uint8)).resize((1200, 1200), 0).save("city.png")
