#!/usr/bin/env python3
"""Slice the 0.7.6 ornate frames into power-of-two 32-bit TGA pieces."""

from PIL import Image, ImageDraw, ImageFilter
import os

SRC = "/tmp/duelbook-076-art"
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "DuelBook", "Media")

# Source crops, measured on the 864x1152 keyed frames.
CROPS = {
    "Alliance": {
        "banner": (0, 0, 864, 348),
        "left": (24, 350, 78, 930),
        "right": (786, 350, 840, 930),
        "bottom": (0, 990, 864, 1152),
        "bl": (8, 960, 150, 1120),
        "br": (714, 960, 856, 1120),
        "shield": None,
    },
    "Horde": {
        "banner": (0, 0, 864, 400),
        "left": (8, 410, 78, 920),
        "right": (786, 410, 856, 920),
        "bottom": (0, 1000, 864, 1152),
        "bl": (0, 960, 150, 1140),
        "br": (714, 960, 864, 1140),
        "shield": (330, 8, 534, 230),
    },
}


def despill(im):
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
                continue
            # Pull leftover magenta toward the local metal/paint colour.
            if r > 140 and b > 140 and g < 120 and (r + b) / 2 - g > 50:
                r = min(r, g + 40)
                b = min(b, g + 40)
                if a < 40:
                    a = 0
                    r = g = b = 0
            px[x, y] = (r, g, b, a)
    return im


def pot_canvas(piece, tw, th):
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    piece = piece.copy()
    piece.thumbnail((tw, th), Image.LANCZOS)
    x = (tw - piece.size[0]) // 2
    y = 0 if th >= piece.size[1] else 0
    # Keep banner and bottom art top-aligned / bottom pieces bottom-aligned later.
    canvas.paste(piece, (x, y), piece)
    return canvas, piece.size, (x, y)


def save_tga(im, path):
    im.save(path, format="TGA")


def place(piece, tw, th, valign="top"):
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    scale = min(tw / piece.size[0], th / piece.size[1])
    nw = max(1, int(round(piece.size[0] * scale)))
    nh = max(1, int(round(piece.size[1] * scale)))
    piece = piece.resize((nw, nh), Image.LANCZOS)
    x = (tw - nw) // 2
    if valign == "bottom":
        y = th - nh
    elif valign == "center":
        y = (th - nh) // 2
    else:
        y = 0
    canvas.paste(piece, (x, y), piece)
    used = {
        "l": x / tw,
        "r": (x + nw) / tw,
        "t": y / th,
        "b": (y + nh) / th,
        "w": nw,
        "h": nh,
    }
    return canvas, used


def laurel(rank, metal):
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([6, 8, 58, 58], outline=metal + (255,), width=3)
    d.arc([2, 10, 30, 56], 200, 340, fill=metal + (255,), width=3)
    d.arc([34, 10, 62, 56], 200, 340, fill=metal + (255,), width=3)
    # Number is drawn by the game font. The badge is the wreath only.
    return im


def crown(metal):
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(4, 24), (6, 10), (12, 18), (16, 6), (20, 18), (26, 10), (28, 24)], fill=metal + (255,))
    d.rectangle([4, 24, 28, 28], fill=metal + (255,))
    return im


def chevron():
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line([(6, 11), (16, 22), (26, 11)], fill=(232, 196, 96, 255), width=3)
    return im


def lock():
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([8, 14, 24, 28], radius=2, fill=(150, 146, 138, 255))
    d.arc([10, 4, 22, 18], 200, 340, fill=(150, 146, 138, 255), width=3)
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    report = []
    for faction, crops in CROPS.items():
        src = despill(Image.open(os.path.join(SRC, "frame-" + faction.lower() + ".png")).convert("RGBA"))
        pieces = {
            "Banner": (crops["banner"], 1024, 512, "top"),
            "Edge-Left": (crops["left"], 64, 256, "center"),
            "Edge-Right": (crops["right"], 64, 256, "center"),
            "Bottom": (crops["bottom"], 1024, 256, "bottom"),
            "Corner-BL": (crops["bl"], 128, 128, "bottom"),
            "Corner-BR": (crops["br"], 128, 128, "bottom"),
        }
        for name, (box, tw, th, valign) in pieces.items():
            crop = src.crop(box)
            canvas, used = place(crop, tw, th, valign)
            path = os.path.join(OUT, faction + "-" + name + ".tga")
            save_tga(canvas, path)
            report.append((path, canvas.size, used))
        if crops["shield"]:
            shield = src.crop(crops["shield"])
            # Record shield centre in banner space for the emblem overlay.
            bx0, by0, bx1, by1 = crops["banner"]
            sx0, sy0, sx1, sy1 = crops["shield"]
            report.append(("shield-src", (sx0, sy0, sx1, sy1), {
                "cx": ((sx0 + sx1) / 2 - bx0) / (bx1 - bx0),
                "cy": ((sy0 + sy1) / 2 - by0) / (by1 - by0),
            }))

    metals = {
        "Gold": (212, 168, 64),
        "Silver": (186, 190, 198),
        "Bronze": (176, 112, 64),
    }
    for i, name in enumerate(("Gold", "Silver", "Bronze"), start=1):
        save_tga(laurel(i, metals[name]), os.path.join(OUT, "Laurel-" + name + ".tga"))
        save_tga(crown(metals[name]), os.path.join(OUT, "Crown-" + name + ".tga"))
    save_tga(chevron(), os.path.join(OUT, "Chevron.tga"))
    save_tga(lock(), os.path.join(OUT, "Lock.tga"))

    for path, size, used in report:
        print(os.path.basename(str(path)), size, used)


if __name__ == "__main__":
    main()
