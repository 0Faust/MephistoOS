#!/usr/bin/env python3
"""Create the small built-in MephistoOS wallpaper used when no wallpaper pack is present."""
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFilter


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: default-wallpaper.py OUTPUT.png")
    output = Path(sys.argv[1]).expanduser()
    if output.exists():
        return

    width, height = 1920, 1080
    base = Image.new("RGB", (width, height))
    pixels = base.load()
    for y in range(height):
        for x in range(width):
            glow = max(0.0, 1.0 - (((x - width * .52) / (width * .9)) ** 2
                                    + ((y - height * .42) / (height * .9)) ** 2))
            pixels[x, y] = (int(12 + 22 * glow), int(8 + 8 * glow), int(13 + 13 * glow))

    tile_path = Path(__file__).resolve().parents[1] / "assets/sanctum_damask_64x64.png"
    tile = Image.open(tile_path).convert("RGBA")
    motif = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    for y in range(0, height, tile.height):
        for x in range(0, width, tile.width):
            motif.alpha_composite(tile, (x, y))
    motif.putalpha(motif.getchannel("A").point(lambda a: int(a * 0.62)))
    base = Image.alpha_composite(base.convert("RGBA"), motif)

    # A quiet central sigil is drawn from the same small texture, so it stays crisp at every size.
    sigil = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(sigil)
    cx, cy = width // 2, height // 2
    draw.ellipse((cx - 172, cy - 172, cx + 172, cy + 172), outline=(174, 71, 91, 68), width=3)
    draw.ellipse((cx - 150, cy - 150, cx + 150, cy + 150), outline=(174, 71, 91, 34), width=2)
    draw.polygon([(cx, cy - 115), (cx + 88, cy), (cx, cy + 115), (cx - 88, cy)],
                 outline=(208, 117, 129, 66), width=3)
    sigil = sigil.filter(ImageFilter.GaussianBlur(0.35))
    base = Image.alpha_composite(base, sigil).convert("RGB")
    output.parent.mkdir(parents=True, exist_ok=True)
    output.save(output, "PNG", optimize=True)


if __name__ == "__main__":
    main()
