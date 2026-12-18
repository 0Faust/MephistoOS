#!/usr/bin/env python3
"""Create a built-in MephistoOS fallback wallpaper with Python's standard library."""
import math
from pathlib import Path
import struct
import sys


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: default-wallpaper.py OUTPUT.bmp")
    output = Path(sys.argv[1]).expanduser()
    if output.exists():
        return

    width, height = 1920, 1080
    row_bytes = ((width * 3 + 3) // 4) * 4
    rows = bytearray()
    cx, cy = width // 2, height // 2
    for y in range(height - 1, -1, -1):
        row = bytearray()
        for x in range(width):
            glow = max(0.0, 1.0 - (((x - width * .52) / (width * .9)) ** 2
                                    + ((y - height * .42) / (height * .9)) ** 2))
            red, green, blue = int(12 + 22 * glow), int(8 + 8 * glow), int(13 + 13 * glow)

            # A quiet repeating diamond pattern, kept low contrast behind windows.
            dx, dy = abs(x % 64 - 32), abs(y % 64 - 32)
            if 29 <= dx + dy <= 31 and max(dx, dy) < 23:
                red, green, blue = min(255, red + 12), green + 2, blue + 4

            # Fine rings and a diamond sigil at the center.
            distance = math.hypot(x - cx, y - cy)
            diamond = abs(abs(x - cx) / 88 + abs(y - cy) / 115 - 1) < 0.025
            if abs(distance - 172) < 2 or abs(distance - 150) < 1.5 or diamond:
                red, green, blue = min(255, red + 35), green + 10, blue + 15
            row.extend((blue, green, red))
        row.extend(b"\0" * (row_bytes - len(row)))
        rows.extend(row)

    output.parent.mkdir(parents=True, exist_ok=True)
    image_size = len(rows)
    header = b"BM" + struct.pack("<IHHI", 54 + image_size, 0, 0, 54)
    dib = struct.pack("<IiiHHIIiiII", 40, width, height, 1, 24, 0, image_size, 2835, 2835, 0, 0)
    output.write_bytes(header + dib + rows)


if __name__ == "__main__":
    main()
