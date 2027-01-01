"""The Halo of the Relic and Mephisto: sculpted, lit and baked into shell/assets. Needs numpy and Pillow."""
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

import demon
import forge
import shrine
from sculpt import Material

OUT = Path(__file__).resolve().parents[2] / "shell" / "assets"
GLINT = 12      # frames of the glint across the sun, after the one at rest


def job(j):
    what, arg = j
    if what == "demon":
        return demon.frame(**demon.FRAMES[arg])
    if what == "sun":
        return shrine.sun(None if arg == 0 else (arg - .5) / GLINT)
    return {"plaque": shrine.plaque, "forge": forge.plaque, "lava": forge.lava,
            "gold": lambda: shrine.bezel(shrine.GOLD, shrine.RUBY),
            "iron": lambda: shrine.bezel(forge.IRON, Material(("#3a0804", "#a82a08", "#ff7a14", "#ffdc78"), .6, 30, glow=.7))}[what]()


def save(name, frames):
    a = np.concatenate(frames, 1)
    a[a[..., 3] == 0] = 0
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype("uint8"), "RGBA").save(OUT / name, optimize=True)
    print(name, a.shape[1], "x", a.shape[0])


if __name__ == "__main__":
    sheets = {
        "mephisto/halo_demon_sheet.png": [("demon", i) for i in range(len(demon.FRAMES))],
        "mephisto/halo_plaque.png": [("forge", None)],
        "mephisto/halo_lava.png": [("lava", None)],
        "mephisto/halo_bezel.png": [("iron", None)],
        "relic/halo_sun.png": [("sun", i) for i in range(GLINT + 1)],
        "relic/halo_plaque.png": [("plaque", None)],
        "relic/halo_bezel.png": [("gold", None)],
    }
    wanted = {k: v for k, v in sheets.items() if len(sys.argv) < 2 or sys.argv[1] in k}
    with Pool(4) as pool:
        done = iter(pool.map(job, [j for v in wanted.values() for j in v], 1))
    for name, jobs in wanted.items():
        save(name, [next(done) for _ in jobs])
