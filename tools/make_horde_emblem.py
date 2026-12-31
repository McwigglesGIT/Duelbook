#!/usr/bin/env python3
"""Original gold-and-bronze Horde crest for the empty Horde shield.

Drawn from shapes, not copied from a Blizzard texture. 128x128 RGBA TGA.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "DuelBook", "Media", "Horde-Emblem.tga")
S = 8
N = 128 * S


def P(x, y):
    return (x * S, y * S)


def bez(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        x = u**3 * p0[0] + 3 * u**2 * t * p1[0] + 3 * u * t**2 * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u**2 * t * p1[1] + 3 * u * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def mirror(pts):
    return [(128 - x, y) for x, y in pts]


def fill(mask, pts, value=255):
    ImageDraw.Draw(mask).polygon([P(x, y) for x, y in pts], fill=value)


def main():
    mask = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(mask)

    # Side tusks: bold curved claws bowing outward, joined to the ring at the base.
    tusk = [(12, 18)]
    tusk += [(17, 25), (22, 30)]
    tusk += bez((22, 30), (30, 42), (29, 55), (31, 66))
    tusk += bez((31, 66), (28, 80), (37, 94), (54, 99))
    tusk += [(49, 110)]
    tusk += bez((49, 110), (29, 104), (15, 91), (10, 73))
    tusk += [(12, 70)]
    tusk += bez((12, 70), (5, 56), (6, 48), (7, 39))
    tusk += [(5, 36)]
    tusk += bez((5, 36), (7, 28), (9, 23), (12, 18))

    for shape in (tusk, mirror(tusk)):
        fill(mask, shape)

    # Tall central blade with a few jagged shoulders.
    center_left = [
        (64, 4),
        (53, 27),
        (49, 48),
        (46, 51),
        (48, 61),
        (45, 76),
        (54, 90),
        (56, 100),
        (64, 101),
    ]
    fill(mask, center_left + list(reversed(mirror(center_left))))

    # Bottom ring.
    d.ellipse([P(46, 91), P(82, 124)], fill=255)
    d.ellipse([P(56, 100), P(72, 115)], fill=0)

    # Horizontal crossbar spanning the blades.
    bar = [
        (4, 75),
        (20, 68),
        (37, 70),
        (48, 66),
        (80, 66),
        (91, 70),
        (108, 68),
        (124, 75),
        (116, 84),
        (104, 81),
        (90, 84),
        (79, 81),
        (49, 81),
        (38, 84),
        (24, 81),
        (12, 84),
    ]
    bar_mask = Image.new("L", (N, N), 0)
    fill(bar_mask, bar)

    # Dark separation around the crossbar keeps the parts readable at small sizes.
    separator = bar_mask.filter(ImageFilter.MaxFilter(S * 2 + 1))
    mask = Image.fromarray(np.maximum(np.asarray(mask), np.asarray(bar_mask)))

    # Metallic bevel: light from the upper left, shadow toward the lower right.
    height = np.asarray(mask.filter(ImageFilter.GaussianBlur(2.2 * S)), dtype=np.float32) / 255.0
    gy, gx = np.gradient(height)
    light = (-gx - gy) * S * 5.0
    light = np.clip(light, -1.0, 1.0)

    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / S
    base = np.array([218, 166, 66], dtype=np.float32)
    vertical = (1.0 - yy / 128.0) * 22.0 - 10.0

    # Central blade has a lighter left facet and a darker right facet.
    facet = np.zeros((N, N), dtype=np.float32)
    in_blade = (np.abs(xx - 64) < 17) & (yy < 96)
    facet[in_blade & (xx < 64)] = 16
    facet[in_blade & (xx >= 64)] = -20

    shade = vertical + facet + np.maximum(light, 0) * 75 + np.minimum(light, 0) * 110
    rgb = np.zeros((N, N, 3), dtype=np.float32)
    rgb[..., 0] = base[0] + shade
    rgb[..., 1] = base[1] + shade * 0.88
    rgb[..., 2] = base[2] + shade * 0.48

    # Slightly deeper bronze near the bottom.
    lower = np.clip((yy - 60) / 68.0, 0, 1)
    rgb[..., 0] -= lower * 24
    rgb[..., 1] -= lower * 30
    rgb[..., 2] -= lower * 16
    rgb = np.clip(rgb, 0, 255)

    sep = (np.asarray(separator, dtype=np.float32) / 255.0) * (1.0 - np.asarray(bar_mask, dtype=np.float32) / 255.0)
    dark = np.array([70, 38, 14], dtype=np.float32)
    rgb = rgb * (1.0 - sep[..., None]) + dark * sep[..., None]

    outline = mask.filter(ImageFilter.MaxFilter(S * 2 + 1))
    shadow = Image.new("L", (N, N), 0)
    shadow.paste(outline, (0, S))
    shadow = shadow.filter(ImageFilter.GaussianBlur(1.2 * S))
    shadow = shadow.point(lambda v: int(v * 0.65))

    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sh = Image.new("RGBA", (N, N), (18, 8, 4, 255))
    sh.putalpha(shadow)
    img.alpha_composite(sh)
    ol = Image.new("RGBA", (N, N), (48, 25, 10, 255))
    ol.putalpha(outline)
    img.alpha_composite(ol)
    metal = Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")
    metal.putalpha(mask)
    img.alpha_composite(metal)

    # Leave a margin inside the texture so the emblem stays within the shield rim.
    inner = int(N * 0.88)
    fitted = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    fitted.alpha_composite(img.resize((inner, inner), Image.LANCZOS), ((N - inner) // 2, (N - inner) // 2))
    out = fitted.resize((128, 128), Image.LANCZOS)
    out.save(OUT)
    preview = Image.new("RGBA", (128, 128), (90, 16, 16, 255))
    preview.alpha_composite(out)
    preview.resize((512, 512), Image.NEAREST).save("/tmp/crest/emblem-preview.png")
    print(os.path.normpath(OUT), out.size, out.mode)


if __name__ == "__main__":
    main()
