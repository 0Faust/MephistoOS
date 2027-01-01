"""Bake the themes' pointers: python3 art/cursors/bake.py [theme…]

Writes shell/assets/cursors/<theme>/<size>.png (the frames in a grid, left to right),
cursors.json. For the themes that take the wallpaper's colour <size>-tint.png says where it goes
(red: how light, green: how much of the pixel it is) and is left out of <size>.png. scripts/cursors.py turns them into an Xcursor theme.
"""
import copy
import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mosaic  # noqa: E402
import themes  # noqa: E402
from sculpt import blur, crisp, over, render, rgb  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "shell/assets/cursors"
LOOKS = {"classic": themes.Classic, "relic": themes.Relic, "mephisto": themes.Mephisto, "serp": themes.Serp, "mosaic": mosaic.Mosaic}
SIZES = (24, 32, 36, 48)            # 64, 72, 96 are these twice over, in the pixel themes
SMOOTH = SIZES + (64, 72, 96)
COLS = 8


def side(size):
    return round(size * 4 / 3)


def in_units(material, k):
    """Its pattern (stripes, scales) laid out on the 32×32 drawing, whatever the size."""
    if material.tint is None:
        return material
    out = copy.copy(material)
    out.tint = lambda q: material.tint(q / k)
    return out


def paint(job):
    """One frame: (rgba, tint or None), 0–1."""
    name, cursor, frame, size = job
    look = LOOKS[name]()
    parts = look.cursors()[cursor][1][frame]
    w, k = side(size), size / 24
    if name == "mosaic":
        return split(*mosaic.draw(parts, w, k))
    scaled = [((lambda p, f=f: f(p / k) * k), in_units(m, k)) for f, m in parts]
    im = render(scaled, w, w, depth=12 * k, far=-9 * k)
    if not look.smooth:
        c = crisp(im, look.edge, strength=.22)
        return c, None
    # glass: soft edges, a dark line and a light shadow so it is seen on anything
    solid = np.array(im)
    solid[..., :3] = solid[..., :3] / np.maximum(solid[..., 3:], 1e-6)
    a = solid[..., 3]
    line = np.clip(blur(a, max(1, round(.55 * k))) * 2.1, 0, 1)
    back = np.concatenate([np.broadcast_to(rgb(look.edge), a.shape + (3,)), (line * .82)[..., None]], -1)
    mats = [(f, themes.Material(("#ffffff",) * 2 if getattr(m, "tinted", False) else ("#000000",) * 2, 0, glow=1.0)) for f, m in scaled]
    mask = render(mats, w, w, depth=12 * k, far=-9 * k)
    out = over(back, solid)
    share = mask[..., 0] / np.maximum(mask[..., 3], 1e-6) * a / np.maximum(out[..., 3], 1e-6)
    return split(out, solid[..., :3].mean(-1), share)


def split(im, light, share):
    """The picture without what is to be tinted, and where that goes."""
    im = im.copy()
    im[..., :3] = np.clip(im[..., :3] - (light * share)[..., None], 0, 1)
    return im, np.stack([light, share, 0 * share], -1)


def sheet(frames, mode):
    h, w = frames[0].shape[:2]
    rows = -(-len(frames) // COLS)
    out = np.zeros((rows * h, COLS * w, frames[0].shape[2]))
    for i, f in enumerate(frames):
        y, x = i // COLS * h, i % COLS * w
        out[y:y + h, x:x + w] = f
    return Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype("uint8"), mode)


def main():
    names = sys.argv[1:] or list(LOOKS)
    index = {}
    for name, make in LOOKS.items():
        look, at, entry = make(), 0, {}
        for c, (hot, fr, ms) in look.cursors().items():
            entry[c] = {"at": at, "frames": len(fr), "hot": list(hot), "ms": ms}
            at += len(fr)
        index[name] = {"sizes": list(SMOOTH if look.smooth else SIZES), "double": not look.smooth, "tint": look.smooth,
                       "columns": COLS, "cursors": entry}
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "cursors.json").write_text(json.dumps(index, indent=1) + "\n")
    with ProcessPoolExecutor(7) as pool:
        for name in names:
            look = LOOKS[name]()
            plan = look.cursors()
            sizes = SMOOTH if look.smooth else SIZES
            order = [(c, i) for c, (_h, fr, _ms) in plan.items() for i in range(len(fr))]
            done = {s: pool.map(paint, [(name, c, i, s) for c, i in order], chunksize=3) for s in sizes}
            folder = OUT / name
            folder.mkdir(parents=True, exist_ok=True)
            for s in sizes:
                got = list(done[s])
                sheet([g[0] for g in got], "RGBA").save(folder / f"{s}.png", optimize=True)
                if got[0][1] is not None:
                    sheet([g[1] for g in got], "RGB").save(folder / f"{s}-tint.png", optimize=True)
            print(name, len(order), "frames", flush=True)


if __name__ == "__main__":
    main()
