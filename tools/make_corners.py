#!/usr/bin/env python3
"""Write small alpha-masked chamfer corner TGAs for DuelBook.

Each file is an uncompressed 32-bit TGA. White pixels are tinted in game
with SetVertexColor. Transparent pixels cut the square corner.
"""

import os
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "DuelBook", "Media")


def write_tga(path, size, pixel):
    # Uncompressed BGRA, origin bottom-left, matching the owner's pauldrons.
    header = struct.pack(
        "<BBBHHBHHHHBB",
        0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8,
    )
    rows = []
    for y in range(size - 1, -1, -1):
        row = bytearray()
        for x in range(size):
            r, g, b, a = pixel(x, y, size)
            row.extend((b, g, r, a))
        rows.append(row)
    with open(path, "wb") as handle:
        handle.write(header)
        for row in rows:
            handle.write(row)


def fill_pixel(x, y, size):
    # Top-left corner. Cut the outer diagonal so the frame edge is angled.
    if x + y < (size - 1):
        return (0, 0, 0, 0)
    return (255, 255, 255, 255)


def edge_pixel(x, y, size):
    # One-pixel diagonal, plus a short stub so the straight edges meet it.
    d = x + y
    cut = size - 1
    if d == cut or d == cut + 1:
        return (255, 255, 255, 255)
    if y == 0 and x >= cut:
        return (255, 255, 255, 255)
    if x == 0 and y >= cut:
        return (255, 255, 255, 255)
    return (0, 0, 0, 0)


def main():
    os.makedirs(MEDIA, exist_ok=True)
    write_tga(os.path.join(MEDIA, "Corner-Fill.tga"), 16, fill_pixel)
    write_tga(os.path.join(MEDIA, "Corner-Edge.tga"), 16, edge_pixel)
    write_tga(os.path.join(MEDIA, "Button-Fill.tga"), 8, fill_pixel)
    write_tga(os.path.join(MEDIA, "Button-Edge.tga"), 8, edge_pixel)
    print("wrote corner tgas in", MEDIA)


if __name__ == "__main__":
    main()
