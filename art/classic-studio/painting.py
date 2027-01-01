# The picture on the studio's wall, pixel for pixel: a sunset over the sea, a cat on the cliff,
# a cherry branch. studio.py hangs it in a frame with light behind; here it is only painted.
#   python painting.py [out.png]
import sys, numpy as np
W, H = 74, 86
def c(h): return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)
im = np.zeros((H, W, 3)); rng = np.random.default_rng(4)
yy, xx = np.mgrid[:H, :W]
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])[yy % 4, xx % 4] / 16
def ramp(t, cols):
    """a stepped ramp: two rows of dither between the steps"""
    k = np.clip(t, 0, .9999) * (len(cols) - 1); i = np.floor(k + np.where((k % 1 > .32) & (k % 1 < .68), np.broadcast_to(BAY[-len(k):], k.shape) * .9, np.round(k % 1))).astype(int)
    return np.array(cols)[np.clip(i, 0, len(cols) - 1)]
def put(m, col): im[m] = col
SEA = 57                                                         # the horizon
# ---- the sky
sky = [c(h) for h in ("241a4d", "33215f", "4b2a78", "6c3589", "95428f", "c0528c", "e46c84", "f88f7d", "ffb583")]
im[:] = ramp(yy / (SEA + 1), sky)
for x, y, b in ((6, 27, 1), (12, 22, 0), (31, 5, 1), (37, 12, 0), (50, 6, 1), (62, 4, 0), (68, 12, 1), (57, 14, 0), (70, 24, 0), (4, 37, 0), (44, 3, 0), (17, 32, 0)):
    im[y, x] = c("ffe9f4") if b else c("b99be0")
    if b and y > 6:
        for d in (-1, 1): im[y, x + d if x + d < W else x] = im[y + d, x] = c("9a78cf")
# ---- the sun: gold above, rose below, cut by bands that widen towards the sea
SX, SY, R = 45, 41, 20.5
d = np.hypot(xx - SX, yy - SY); sun = d < R
halo = (d >= R) & (d < R + 4) & (BAY < .6 * (1 - (d - R) / 4))
im[halo & (yy < SEA)] = im[halo & (yy < SEA)] * .45 + c("ff9f8e") * .55
face = ramp((yy - SY + R) / (2 * R) * 1.1, [c(h) for h in ("fff6c4", "ffe98f", "ffd070", "ffae66", "ff8568", "fb5f7a", "e0478c")])
cut = np.zeros((H, W), bool)
for y0, n in ((40, 1), (44, 1), (48, 2), (52, 2)): cut[y0:y0 + n] = True
put(sun & ~cut & (yy < SEA), 0); im[sun & ~cut & (yy < SEA)] = face[sun & ~cut & (yy < SEA)]
# ---- clouds: flat bottoms, lit from the sun's side
def cloud(x, y, w, tops, lit, mid, low):
    for i in range(w):
        t = tops[i * len(tops) // w]
        for k in range(t + 1):
            if 0 <= x + i < W: im[y - k, x + i] = c(lit) if k == t else c(mid) if k else c(low)
cloud(0, 41, 23, [0, 1, 2, 3, 3, 4, 3, 2, 2, 1, 1, 0], "ffb7a4", "d0628f", "9b4590")
cloud(56, 33, 18, [0, 1, 1, 2, 3, 3, 2, 3, 2, 2, 1], "ffc9a6", "e0718c", "a84b90")
cloud(0, 20, 15, [1, 1, 2, 2, 1, 1, 0, 0], "a85a9f", "77408f", "5a3182")
# ---- mountains on the far shore
def ridge(pts, base, body, lit, every):
    xs = np.arange(W); top = np.round(np.interp(xs, *zip(*pts))).astype(int)
    for x in xs:
        im[top[x]:base, x] = c(body)
        slope = top[min(x + 1, W - 1)] - top[max(x - 1, 0)]
        if slope < 0:                                            # the side that looks at the sun
            n = 2 + (x * 7 % 3)
            im[top[x]:min(base, top[x] + n), x] = c(lit)
ridge([(0, 48), (7, 44), (12, 47), (18, 41), (26, 49), (34, 53), (44, 56), (74, 56)], SEA, "8b4390", "c75f95", 3)
ridge([(0, 56), (30, 57), (50, 55), (58, 50), (63, 52), (69, 46), (74, 49)], SEA, "6d3a8a", "a84f93", 3)
# ---- the sea: bands that darken, the sun's road broken by waves
sea = [c(h) for h in ("f08a86", "c55c8f", "8d4493", "633689", "452a72", "2f2058")]
im[SEA:] = ramp((yy[SEA:] - SEA) / (H - SEA), sea)
for y in range(SEA, H):
    k = y - SEA; half = 5 + k * .42 + (k % 3) * 1.6
    for x in range(W):
        on = abs(x - SX + (k * 5 % 4) - 1.5) < half and ((x * 3 + y * 5) % 11 > 2 + k * .16) and (y % 2 == 0 or k < 4)
        if on: im[y, x] = c("fff0b8") if k < 7 else c("ffc183") if k < 14 else c("f78586") if k < 21 else c("c75c93")
    if k > 3 and y % 3 == 0:
        x = int(rng.integers(0, W - 7)); n = int(rng.integers(3, 7)); im[y, x:x + n] = im[y, x:x + n] * .5 + c("e58aa8") * .5
im[SEA, :] = np.where((np.abs(xx[SEA] - SX) < 17)[:, None], c("fff6d2"), c("ffb7a0"))
# a small sail
for r, row in enumerate(["...a...", "...ab..", "..aab..", "..aabb.", ".aaabb.", "...c...", "ccccccc", ".ccccc."]):
    for q, ch in enumerate(row):
        if ch != ".": im[SEA - 6 + r, 62 + q] = {"a": c("fff1dc"), "b": c("ef9aa5"), "c": c("3b2159")}[ch]
# ---- the cliff, its grass lit from behind
top = np.round(np.interp(np.arange(W), (0, 10, 18, 31, 35, 38, 41, 45, 74), (60, 61, 63, 64, 66, 71, 77, 86, 86))).astype(int)
for x in range(W):
    if top[x] >= H: continue
    im[top[x]:, x] = c("1b1238")
    im[top[x], x] = c("ffb08a") if x > 12 else c("c45f93"); im[top[x] + 1, x] = c("5b2c6b")
    if x % 3 == 0 and x < 36: im[top[x] - 1, x] = c("54295f")
    if x % 5 == 1 and x < 34: im[top[x] - 2:top[x], x] = c("7b3a78")
for x, y, n in ((4, 70, 6), (16, 74, 5), (26, 71, 6), (9, 79, 7), (24, 80, 6), (34, 78, 3), (2, 84, 5), (31, 84, 5)):
    im[y, x:x + n] = c("35204f"); im[y + 1, x + 1:x + n - 1] = c("281a45") if y < 85 else im[y, x]
# ---- the cat, from behind: it watches the sun
CAT = ["..k....o...", "..kk..ko...", "..kkkkkko..", ".kkkkkkkko.", ".kkkkkkkko.", ".kkkkkkkko.", "..kkkkkko..", "..kkkkkko..",
       ".kkkkkkkko.", ".kkkkkkkko.", "kkkkkkkkkko", "kkkkkkkkkko", "kkkkkkkkkko", "kkkkkkkkkko", "kkkkkkkkkko", ".kkkkkkkkk."]
TAIL = [(0, -1), (0, -2), (0, -3), (-1, -4), (-2, -5), (-3, -5), (-4, -4), (-4, -3)]
for r, row in enumerate(CAT):
    for q, ch in enumerate(row):
        if ch != ".": im[48 + r, 21 + q] = c("160e2e") if ch == "k" else c("ffab7c")
for dy, dx in TAIL:
    im[62 + dy, 21 + dx] = im[61 + dy, 21 + dx] = c("160e2e")
im[56, 17] = im[57, 16] = c("a24d86")
# ---- a cherry branch over the corner
def limb(p, col, w=1):
    for (x0, y0), (x1, y1) in zip(p, p[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0))
        for i in range(n + 1):
            x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)
            for k in range(w):
                if 0 <= y + k < H and 0 <= x < W: im[y + k, x] = c(col)
limb([(0, 5), (8, 6), (15, 10), (24, 11), (30, 15)], "2a1535", 2); limb([(15, 10), (20, 5), (26, 4)], "2a1535"); limb([(8, 6), (11, 13), (16, 17)], "2a1535")
limb([(0, 5), (8, 6), (15, 10), (23, 11)], "6b3257")
FL = [".pp..", "pwwp.", "pwyPp", ".pPPp", "..pp."]
for x, y in ((3, 1), (11, 5), (17, 2), (24, 1), (20, 8), (27, 12), (13, 14), (6, 10), (1, 8)):
    for r, row in enumerate(FL):
        for q, ch in enumerate(row):
            if ch != "." and 0 <= y + r < H and x + q < W: im[y + r, x + q] = {"p": c("f58ab5"), "P": c("d9609c"), "w": c("ffd9e8"), "y": c("ffe08a")}[ch]
for x, y in ((36, 21), (9, 31), (52, 27), (33, 34), (66, 41), (15, 52), (47, 66)):
    im[y, x] = c("ffc4dc"); im[y, x + 1] = c("f58ab5")
if __name__ == "__main__":
    from PIL import Image
    Image.fromarray(im.clip(0, 255).astype(np.uint8)).save(sys.argv[1] if len(sys.argv) > 1 else "painting.png")
