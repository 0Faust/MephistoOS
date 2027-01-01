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
def strip(files, box, groups, name):
    """frames down, lights across; alpha = the thing's own shape"""
    x0, y0, x1, y1 = box; w, h = x1 - x0, y1 - y0; o = np.zeros((h * len(files), w * len(groups), 4), np.uint8); al = []
    for j, f in enumerate(files):
        M, b, _, _ = lights(f); s = b > .5; al.append(s)
        edge = np.ones((H, W))
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)): edge[s & ~np.roll(s, d, ax)] = .72
        for i, g in enumerate(groups):
            x = clean(sum(M[q] * k for q, k in g) if isinstance(g, list) else M[g]) * edge[..., None]
            o[j * h:(j + 1) * h, i * w:(i + 1) * w, :3] = enc(x)[y0:y1, x0:x1]; o[j * h:(j + 1) * h, i * w:(i + 1) * w, 3] = s[y0:y1, x0:x1] * 255
    o[o[..., 3] == 0] = 0
    Image.fromarray(o).save(f"{OUT}/{name}.png", optimize=True); print(name, o.shape, box); info[name] = box; return al
ca = strip([f"{SRC}/curt{i}.exr" for i in range(12)], (92, 4, 552, 212), ["sky", "sun", "set", "fill", "lamp", [("neon", 1), ("fairy", 1), ("crt", .3)]], "studio_curtains")
ka = strip([f"{SRC}/cat_{p}.exr" for p in ("s0", "s1", "s2", "a0", "a1", "a2")], (228, 128, 328, 208), G, "studio_cat")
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
hits = {"room": rle(obj), "curtOpen": rle((ca[0] & ~front) * 14), "curtShut": rle((ca[11] & ~front) * 14), "catSleep": rle(ka[0] * 15), "catUp": rle(ka[3] * 15)}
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
