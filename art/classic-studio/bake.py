# The renders into the scene's textures (shell/assets/classic/studio_*.png) and its hit map.
#   python bake.py <renders> <assets dir> <js file>
import sys, json, numpy as np
from PIL import Image
from comp import load, lights, rgb
import city, sky
SRC, OUT, JS = sys.argv[1:4]
W, H = 640, 360
G = ["sky", "sun", "set", "fill", "lamp", "crt", "pvm", "neon", "air", "fairy"]
def enc(x):                                  # light 0..inf into 8 bits: sqrt(x / (1 + x))
    x = np.maximum(x, 0); return np.round(255 * np.sqrt(x / (1 + x))).clip(0, 255).astype(np.uint8)
def clean(x):                                # a firefly is brighter than all around it
    p = np.pad(x, ((1, 1), (1, 1), (0, 0)), "edge"); n = np.stack([p[1 + a:H + 1 + a, 1 + b:W + 1 + b] for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b])
    return np.minimum(x, np.sort(n, 0)[-2] * 1.35 + .004)
L, a, idx, ch = lights(f"{SRC}/room.exr"); idx = np.round(idx).astype(int); z = ch[[k for k in ch if k.endswith("Depth.Z")][0]]
out = a < .5
# what an id is when pointed at: a lamp's bulb is the lamp
parent = {20: 2, 21: 3, 22: 4, 23: 8, 24: 11, 25: 1, 26: 0, 27: 5}
obj = np.vectorize(lambda i: parent.get(i, i))(idx); obj[out] = 0
# what stands nearer than the curtains (their cloth is 5.86 away and on), and the plant on the sill
front = ~out & ((z < 5.858) | (obj == 13))
# outlines: where something nearer begins, the farther pixel goes dark — a pixel artist's contact line
zz = np.where(out, 99, z); dark = np.ones((H, W)); rim = np.zeros((H, W))
for dy, dx, k in ((0, 1, .74), (0, -1, .74), (1, 0, .8), (-1, 0, .66)):
    n = np.roll(zz, (-dy, -dx), (0, 1)); e = (zz - n > .035) & ~out
    dark[e] = np.minimum(dark[e], k)
# a lit top edge: what is right above is farther
up = np.roll(zz, 1, 0); e = (up - zz > .035) & ~out; rim[e] = 1
mat = np.zeros((H, W), int)                  # 1 glass of a screen, 2 outside
for i in (20, 21, 22, 24, 27): mat[idx == i] = 1
mat[out] = 2
atlas = np.zeros((H * 3, W * 4, 3), np.uint8)
for i, g in enumerate(G):
    x = clean(L[g])
    if g in ("crt", "pvm", "air"): x[mat == 1] = 0      # the glass shows the screen, not the lamp behind it
    atlas[i // 4 * H:(i // 4 + 1) * H, i % 4 * W:(i % 4 + 1) * W] = enc(x)
m = np.stack([obj * 12, (dark * 200 + rim * 55).astype(int), mat * 100 + front * 25], -1).astype(np.uint8); atlas[2 * H:, 2 * W:3 * W] = m
Image.fromarray(atlas).save(f"{OUT}/studio_room.png", optimize=True)
info = {}
ca = [lights(f"{SRC}/curt{i}.exr") for i in range(14)]; ti = [lights(f"{SRC}/tie{i}.exr") for i in range(12)]
def edged(s):                                # a darker line along a shape's own edge
    e = np.ones((H, W))
    for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)): e[s & ~np.roll(s, d, ax)] = .72
    return e[..., None]
CG = ["sky", "sun", "set", "fill", "lamp", [("neon", 1), ("fairy", 1), ("crt", .3)]]
def of(M, g): return clean(sum(M[q] * k for q, k in g) if isinstance(g, list) else M[g])
# ---- the cloth, every row of every panel pulled out to 228 columns from its outer edge to its inner one: so the
# shader can set a row to any width, and blend two frames fold on fold. At the right the widths themselves
X0, XR, Y0, N, HH = 97, 543, 4, 228, 208     # the outer edges, the box's top
o = np.zeros((HH * len(ca), 2 * N * 6 + 2, 4), np.uint8); curtains = []
for j, (M, b, _, _) in enumerate(ca):
    s = b > .5; curtains.append(s); lit = [enc(of(M, g) * edged(s)) for g in CG]
    for side in (0, 1):
        half = s[:, X0:320] if side == 0 else s[:, 320:XR][:, ::-1]
        wide = np.where(half.any(1), half.shape[1] - half[:, ::-1].argmax(1), 0); rows = np.flatnonzero(half.mean(1) > .6 * half.mean(1).max())
        wide[:rows[0]] = wide[rows[0]]; wide[rows[-1] + 1:] = wide[rows[-1]]
        wide = np.max([np.roll(wide, k) for k in (-1, 0, 1)], 0)
        for y in range(HH):
            w = wide[y + Y0]; k = np.floor((np.arange(N) + .5) / N * w).astype(int); x = X0 + k if side == 0 else XR - 1 - k
            for i in range(6):
                q = o[j * HH + y, (i * 2 + side) * N:(i * 2 + side + 1) * N]; q[:, :3] = lit[i][y + Y0, x]; q[:, 3] = s[y + Y0, x] * 255
            o[j * HH + y, 12 * N + side] = (w, 0, 0, 255)
o[o[..., 3] == 0] = 0
Image.fromarray(o).save(f"{OUT}/studio_curtains.png", optimize=True); print("curtains", o.shape)
# the tie-backs: 12 frames down; left, right x 6 lights across; 46x52 at (86,112) and (508,112)
o = np.zeros((52 * 12, 46 * 12, 4), np.uint8)
for j, (M, b, _, _) in enumerate(ti):
    s = b > .5
    for i, g in enumerate(CG):
        x = enc(of(M, g) * edged(s))
        for side, at in enumerate((86, 508)):
            q = o[j * 52:(j + 1) * 52, (i * 2 + side) * 46:(i * 2 + side + 1) * 46]; q[..., :3] = x[112:164, at:at + 46]; q[..., 3] = s[112:164, at:at + 46] * 255
    assert not (s[:112].any() or s[164:].any() or s[:, :86].any() or s[:, 554:].any()), "a tie-back leaves its box"
o[o[..., 3] == 0] = 0
Image.fromarray(o).save(f"{OUT}/studio_ties.png", optimize=True)
# ---- the cat: 9 frames down, the 10 lights across; its features are drawn here, pixel by pixel, and lit like the fur ----
INK = {"k": "#3a2018", "p": "#d9707a", "g": "#b9d455", "G": "#7fa63a", "b": "#17100f", "w": "#fffdf2", "m": "#8a5644", "c": "#f6e6cb", "d": "#a85a2c"}
FACES = {
 "shut":   ["...................", "..k...k.....k...k..", "...kkk.......kkk...", ".........p.........", "........ppp........", ".........m.........", ".......mm.mm......."],
 "drowsy": ["..kkkkk.....kkkkk..", "..kGbGk.....kGbGk..", "...kkk.......kkk...", "........ppp........", ".........p.........", ".........m.........", ".......mm.mm......."],
 "open":   ["...kkk.......kkk...", "..kgbwk.....kgbwk..", "..kgbbgk...kgbbgk..".replace("kgbbgk...kgbbgk", "kgbbk.....kgbbk"), "..kGbGk.....kGbGk..", "...kkk...p...kkk...", "........ppp........", ".........m.........", ".......mm.mm......."]}
def lin(h): return np.array([(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)])
faces = json.load(open(f"{SRC}/cat.json")); CATS = ("s0", "s1", "s2", "s3", "w", "a0", "ab", "a1", "a2"); CB = (224, 120, 334, 208)
cw, chh = CB[2] - CB[0], CB[3] - CB[1]; o = np.zeros((chh * 9, cw * 10, 4), np.uint8); ka = []
for j, p in enumerate(CATS):
    M, b, _, ch_ = lights(f"{SRC}/cat_{p}.exr"); s = b > .5; ka.append(s); alb = rgb(ch_, "Diffuse Color"); paint = {}
    fx, fy, _, eyes = faces[p]; art = FACES[eyes]
    for r, row in enumerate(art):
        for c, q in enumerate(row):
            if q != ".":
                dx, dy = c - 9, r - 3 if eyes == "open" else r - 2; paint[round(fy) + dy, round(fx) + dx] = lin(INK[q])
    for i, g in enumerate(G):
        x = clean(M[g]); x = x * edged(s); y = x.copy()
        for (v, u), c in paint.items():
            f = slice(v - 2, v + 3), slice(u - 2, u + 3); light = x[f].mean((0, 1)) / np.maximum(alb[f].mean((0, 1)), .03); y[v, u] = light * c
        o[j * chh:(j + 1) * chh, i * cw:(i + 1) * cw, :3] = enc(y)[CB[1]:CB[3], CB[0]:CB[2]]; o[j * chh:(j + 1) * chh, i * cw:(i + 1) * cw, 3] = s[CB[1]:CB[3], CB[0]:CB[2]] * 255
    q = s.copy(); q[CB[1]:CB[3], CB[0]:CB[2]] = False; assert not q.any(), "the cat leaves its box"
o[o[..., 3] == 0] = 0
Image.fromarray(o).save(f"{OUT}/studio_cat.png", optimize=True); print("cat", o.shape)
# the city: three layers' albedo over their lights
o = np.zeros((400, 1200, 4), np.uint8)
for i, l in enumerate((city.far, city.mid, city.near)):
    o[:200, i * 400:(i + 1) * 400] = l.a; o[200:, i * 400:(i + 1) * 400, :3] = l.l; o[200:, i * 400:(i + 1) * 400, 3] = 255
o[o[..., 3] == 0] = 0
Image.fromarray(o).save(f"{OUT}/studio_city.png", optimize=True)
Image.fromarray(sky.sheet()).save(f"{OUT}/studio_sky.png", optimize=True)
# ---- the hit map: runs of ids, row by row ----
def rle(m):
    rows = []
    for r in m:
        c = np.flatnonzero(np.diff(r)) + 1; st = [0, *c]; rows.append(",".join(f"{s}:{r[s]}" for s in st if True) if r.any() else "")
    return ";".join(rows)
hits = {"room": rle(obj), "curtOpen": rle(((curtains[0] | (ti[0][1] > .5)) & ~front) * 14), "curtShut": rle(((curtains[13] | (ti[11][1] > .5)) & ~front) * 14), "catSleep": rle(ka[0] * 15), "catUp": rle(ka[5] * 15)}
open(JS, "w").write("""// Made by art/classic-studio/bake.py: which thing of the studio is at a pixel of its 640x360 picture.
.pragma library
const IDS = { 1: "lamp", 2: "crt", 3: "pvm", 4: "clock", 5: "radio", 6: "notes", 7: "mug", 8: "neon", 9: "photos", 10: "keys", 11: "air", 12: "tapes", 13: "plant", 14: "curtain", 15: "cat" };
const RUNS = """ + json.dumps(hits, separators=(",", ":")) + """;
const _rows = {};
function _at(map, x, y) {
    const rows = _rows[map] || (_rows[map] = RUNS[map].split(";").map(r => r ? r.split(",").map(q => q.split(":").map(Number)) : []));
    const r = rows[y];
    if (!r)
        return 0;
    let id = 0;
    for (const q of r) {
        if (q[0] > x)
            break;
        id = q[1];
    }
    return id;
}
// x, y in art pixels; shut: the curtains are drawn; up: the cat is awake
function at(x, y, shut, up) {
    x = Math.floor(x);
    y = Math.floor(y);
    if (x < 0 || y < 0 || x >= 640 || y >= 360)
        return "";
    return IDS[_at(up ? "catUp" : "catSleep", x, y) || _at(shut ? "curtShut" : "curtOpen", x, y) || _at("room", x, y)] || "";
}
""")
