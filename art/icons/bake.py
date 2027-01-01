#!/usr/bin/env python3
"""Bake masters.py into shell/assets/icons/<theme>/<size>/<name>.png (Pillow + numpy).

  bake.py [out dir]          every theme, size and name
The three pixel looks share the drawings and nothing else:
  classic   lacquer, brass and cream with soft tones, as the painted set_*.png
  relic     cloisonné: every part rimmed in gold round an enamel field
  mephisto  forged steel lit by the lava inside it
Serpantinum and Mosaic draw line icons (widgets/MosaicIcons.js).
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from masters import icons, own

ROOT = Path(__file__).resolve().parents[2]
SS = 8
SIZES = (16, 24, 32, 48)


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def ramp(s):
    return [rgb(c) for c in s.split()]


# highlight, light, middle, shade, deep
RAMPS = {
    "classic": {
        "b": ramp("fff8e6 f3e0bf d8ba94 a3826a 69504c"), "d": ramp("a393c9 6f609b 4f4378 372d58 231c3c"),
        "m": ramp("ffeeb0 f4c064 d08c3c 935628 5a3125"), "a": ramp("ffc2b8 f27a80 cf4560 932a4b 571a3a"),
        "g": ramp("dcfff2 8be9d3 47b8ab 2a7c84 1b4a5c"), "y": ramp("fffbd6 ffe07a f7b344 c4762e 7d4428"),
        "k": ramp("3a3157 2a2342 1e1931 151124 0e0b18"), "w": ramp("ffffff fffaf0 efe4dc c5b3b8 8f7d90"),
        "r": ramp("ffb09a ff6a5e dc3a48 9c2440 5c1733"), "n": ramp("e2ffc0 a3e082 5bb166 377a58 224a44"),
    },
    "relic": {
        "b": ramp("fffaea f7e6c4 dfc49a b08e66 6e5039"), "d": ramp("8c3a45 64202c 4a1620 340e17 1f080e"),
        "m": ramp("fff1b8 ffd67a e5b34b a8712c 5f3a1c"), "a": ramp("ff9c8c e2424a b3202f 7a1323 470a17"),
        "g": ramp("cfe8ff 7fb2ea 4676c0 2c4a8c 1a2b57"), "y": ramp("fffbd8 ffe48e f2bb45 b9782a 6c421d"),
        "k": ramp("3a1119 290b12 1c070c 130408 0b0205"), "w": ramp("ffffff fff6e4 eedcc2 c2a78c 8a6c58"),
        "r": ramp("ffb79c ff6a50 d8322f 971c27 560f1b"), "n": ramp("d6f7c4 86cf8f 3f9a68 256a51 154036"),
    },
    "mephisto": {
        "b": ramp("f0eaf2 bdb4c4 8a8194 5b5365 372f3f"), "d": ramp("7d7282 544a59 393140 261f2b 17121a"),
        "m": ramp("e2dae6 a79dae 776d80 4d4455 2f2836"), "a": ramp("fff0a0 ffb63e f4742a b53a1c 6b1c16"),
        "g": ramp("fff6c0 ffcf58 fb8f2e cf4a1f 7d2217"), "y": ramp("fffbd8 ffe27a ffae38 e0651f 8c2b18"),
        "k": ramp("3c1712 260e0c 180908 0f0606 090304"), "w": ramp("ffffff e9e2ec c0b6c6 8f8597 5d5366"),
        "r": ramp("ffc27a ff6b2c e0321e 9a1c18 560f12"), "n": ramp("fff0a0 ffc24a f08a2c b04a1e 642016"),
    },
}
LINE = {"classic": rgb("171021"), "relic": rgb("12060a"), "mephisto": rgb("0b0607")}
GOLD = RAMPS["relic"]["m"]


def shape(d, k, v, f):
    s = [x * f for x in v]
    if k == "r":
        x, y, w, h = s[:4]
        q = s[4] if len(s) > 4 else 0
        d.rounded_rectangle([x, y, x + w - 1, y + h - 1], q, fill=255)
    elif k == "c":
        d.ellipse([s[0] - s[2], s[1] - s[2], s[0] + s[2], s[1] + s[2]], fill=255)
    elif k == "e":
        d.ellipse([s[0] - s[2], s[1] - s[3], s[0] + s[2], s[1] + s[3]], fill=255)
    elif k == "p":
        d.polygon(s, fill=255)
    elif k == "l":
        w, pts = s[0], list(zip(s[1::2], s[2::2]))
        d.line(pts, fill=255, width=round(w), joint="curve")
        for x, y in pts:
            d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    elif k in "oa":
        a, b = (0, 360) if k == "o" else (v[3], v[4])
        r, w = s[2], s[3] if k == "o" else s[5]
        q = r + w / 2
        d.arc([s[0] - q, s[1] - q, s[0] + q, s[1] + q], a, b, fill=255, width=round(w))


def layers(text, n):
    """[(material, mask at n × n)], the cut-outs applied."""
    f = n * SS / 24
    out = []
    for layer in text.split(";"):
        im = Image.new("L", (n * SS, n * SS))
        d = ImageDraw.Draw(im)
        cut = layer.startswith("-")
        mat = ""
        for part in layer.lstrip("-").split("+"):
            t = part.split()
            if not cut:
                mat = t.pop(0)
            shape(d, t[0], [float(x) for x in t[1:]], f)
        m = np.asarray(im, float).reshape(n, SS, n, SS).mean((1, 3)) >= 118
        if cut:
            out[-1] = (out[-1][0], out[-1][1] & ~m)
        else:
            out.append((mat, m))
    return out


def shift(m, dx, dy):
    r = np.zeros_like(m)
    h, w = m.shape
    r[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = m[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
    return r


def shade(theme, mat, m, n):
    """The tone (0 light … 4 deep) of every pixel of one part, and where its rim is."""
    b = 2 if n >= 48 else 1
    ys, xs = np.nonzero(m)
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    yy, xx = np.mgrid[0:n, 0:n]
    t = ((yy - y0) / max(1, y1 - y0) * .62 + (xx - x0) / max(1, x1 - x0) * .38)
    tone = np.where(t < .36, 1, np.where(t < .8, 2, 3))
    lit = m & ~(shift(m, 0, b) & shift(m, b, 0))
    low = m & ~(shift(m, 0, -b) & shift(m, -b, 0))
    thin = min(y1 - y0, x1 - x0) < 3 * n / 24
    if thin:
        tone = np.where(lit & ~low, 0, np.where(low & ~lit, 2, 1))
        return tone, np.zeros_like(m)
    if mat == "k":      # a recess: dark at its upper edge
        return np.where(lit, 4, np.where(low, 1, np.where(t < .5, 3, 2))), np.zeros_like(m)
    tone = np.where(low, 3, tone)
    tone = np.where(lit & ~low, np.where(t < .55, 0, 1), tone)
    if n >= 32:         # a second, softer step in from the light
        in1 = m & shift(lit, b, b) & ~lit & ~low
        tone = np.where(in1, np.minimum(tone, 1), tone)
    return tone, lit | low


def paint(theme, name, n):
    px = np.zeros((n, n, 4), np.uint8)
    full = np.zeros((n, n), bool)
    for mat, m in layers(own.get(theme, {}).get(name, icons[name]), n):
        if not m.any():
            continue
        # what lies under this part takes its shadow
        under = shift(m, 1, 1) & ~m & full
        px[under, :3] = (px[under, :3] * .62).astype(np.uint8)
        tone, rim = shade(theme, mat, m, n)
        col = np.array(RAMPS[theme][mat], np.uint8)[tone]
        if theme == "relic" and mat not in "mkyw":
            col = np.where(rim[..., None], np.array(GOLD, np.uint8)[np.clip(tone, 1, 3)], col)
        if theme == "mephisto" and mat in "bdm":
            # the glow from below on the steel's lower edge
            low = m & ~shift(m, 0, -1)
            if m.sum() > n * n * .03:
                col = np.where(low[..., None], np.array(rgb("c8501f"), np.uint8), col)
        px[m, :3] = col[m]
        px[m, 3] = 255
        full |= m
    ring = (shift(full, 1, 0) | shift(full, -1, 0) | shift(full, 0, 1) | shift(full, 0, -1)) & ~full
    px[ring] = (*LINE[theme], 255)
    return Image.fromarray(px, "RGBA")


ARROWS = {"arrowLeft", "arrowRight", "arrowUp", "arrowDown"}


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "shell" / "assets" / "icons"
    for theme in RAMPS:
        for n in SIZES:
            d = out / theme / str(n)
            d.mkdir(parents=True, exist_ok=True)
            for name in icons:
                im = paint(theme, name, n)
                if name in ARROWS:      # an arrow is as wide as it looks: it stands close to its words
                    im = im.crop(im.getbbox())
                im.save(d / f"{name}.png", optimize=True)
    js = ROOT / "shell" / "widgets" / "PaintedIcons.js"
    js.write_text(".pragma library\n\n// Written by art/icons/bake.py: the names drawn in assets/icons.\nvar names = {"
                  + ",".join(f'"{n}":1' for n in sorted(icons)) + "};\nvar arrows = {"
                  + ",".join(f'"{n}":1' for n in sorted(ARROWS)) + "};\n")


if __name__ == "__main__":
    main()
