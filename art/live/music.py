#!/usr/bin/env python3
"""shell/assets/live/music.jpg: the still of the «what is playing» live wallpaper: a record in its
sleeve and a resting spectrum, where the engine draws the cover and the live one.

  python3 art/live/music.py        needs Pillow and numpy
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "shell/assets/live/music.jpg"
W, H = 1920, 1080


def backdrop():
    y, x = np.mgrid[0:H, 0:W].astype(float)
    img = np.zeros((H, W, 3)) + (14, 11, 30)
    for cx, cy, r, c in ((420, 380, 760, (74, 44, 150)), (1480, 820, 820, (150, 38, 104)), (1250, 120, 620, (28, 62, 140))):
        img += np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / (2 * (r * .55) ** 2)))[..., None] * np.array(c) * .62
    img += np.random.default_rng(7).normal(0, 1.6, (H, W, 1))       # no bands
    return Image.fromarray(img.clip(0, 255).astype("uint8"))


def cover(n=56):
    """The sleeve, drawn small: a sunset with the record half out of it."""
    im = Image.new("RGB", (n, n))
    px = im.load()
    sky = [(38, 22, 78), (62, 30, 104), (98, 40, 124), (146, 52, 132), (202, 74, 122), (240, 112, 104), (252, 164, 104)]
    for y in range(n):
        for x in range(n):
            t = min(len(sky) - 1.001, y / (n * .68) * (len(sky) - 1))
            k = int(t) + (1 if (t % 1) > ((x + y) % 2 * .5 + .25) else 0)
            px[x, y] = sky[min(k, len(sky) - 1)]
    for y in range(n):
        for x in range(n):
            dx, dy = x - 27.5, y - 25.5
            if dx * dx + dy * dy < 13.2 ** 2 and not (dy > 1 and int(dy) % 4 == 3):
                px[x, y] = (255, 226, 148) if dy < -5 else (255, 190, 116) if dy < 3 else (250, 138, 112)
    for y in range(38, n):
        for x in range(n):
            far = (y - 37.5) / (n - 38)
            line = abs(((x - 27.5) / (.25 + far * 1.5)) % 7) < .9 or y in (38, 40, 43, 47, 52)
            px[x, y] = (236, 92, 168) if line else (30, 16, 62)
    return im


def main():
    img = backdrop()
    side, x0, y0 = 56 * 7, 330, 236
    shade = Image.new("L", (W, H))
    ImageDraw.Draw(shade).rounded_rectangle((x0 - 8, y0 + 8, x0 + side + 8, y0 + side + 30), 26, fill=190)
    img.paste((4, 3, 12), mask=shade.filter(ImageFilter.GaussianBlur(26)))
    k = 3                                                          # the record, smooth
    disc = Image.new("RGBA", (side * k, side * k))
    d = ImageDraw.Draw(disc)
    c = side * k / 2
    for r, col in [(.48, (16, 14, 24))] + [(.47 - i * .016, (26 + i % 2 * 9, 24 + i % 2 * 9, 38 + i % 2 * 10)) for i in range(18)] + \
            [(.17, (236, 92, 140)), (.155, (250, 138, 112)), (.03, (16, 14, 24))]:
        d.ellipse((c - r * side * k, c - r * side * k, c + r * side * k, c + r * side * k), fill=col)
    disc = disc.resize((side, side), Image.LANCZOS)
    img.paste(disc, (x0 + 150, y0), disc)
    art = cover().resize((side, side), Image.NEAREST)
    mask = Image.new("L", (side * 2, side * 2))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, side * 2 - 1, side * 2 - 1), 32, fill=255)
    img.paste(art, (x0, y0), mask.resize((side, side), Image.LANCZOS))
    bars = Image.new("L", (W * 2, H * 2))
    d = ImageDraw.Draw(bars)
    n = 48
    for i in range(n):
        u = i / (n - 1)
        h = 10 + 120 * abs(math.sin(u * 7.1) * math.sin(u * 2.9 + .5)) ** 1.3 + 46 * math.exp(-((u - .2) / .1) ** 2)
        x = x0 + i * 26
        d.rounded_rectangle((x * 2, (812 - h) * 2, x * 2 + 26, 812 * 2), 13, fill=235)
        d.rounded_rectangle((x * 2, 818 * 2, x * 2 + 26, (818 + h * .22) * 2), 10, fill=40)
    bars = bars.resize((W, H), Image.LANCZOS)
    img.paste((210, 170, 255), mask=bars.filter(ImageFilter.GaussianBlur(14)).point(lambda v: v // 2))
    img.paste((250, 244, 255), mask=bars)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT, quality=92)


if __name__ == "__main__":
    main()
