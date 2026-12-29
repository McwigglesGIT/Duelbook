#!/usr/bin/env python3
"""Draw the 0.7.2 Ladder mock in Horde and Alliance themes."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = {
    "horde": ("/tmp/pauldron-art/Horde-Pauldron-Left.png", "/tmp/pauldron-art/Horde-Pauldron-Right.png"),
    "alliance": ("/tmp/alliance-art/Alliance-Pauldron-Left.png", "/tmp/alliance-art/Alliance-Pauldron-Right.png"),
}
THEME = {
    "horde": {
        "accent": (184, 37, 32),
        "line": (143, 41, 31),
        "title": "Horde",
    },
    "alliance": {
        "accent": (47, 111, 214),
        "line": (71, 107, 163),
        "title": "Alliance",
    },
}

W, H = 980, 820
CUT = 12


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    path = "/usr/share/fonts/truetype/dejavu/" + name
    try:
        return ImageFont.truetype(path, size)
    except Exception:
        return ImageFont.load_default()


def chamfer_poly(x, y, w, h, cut):
    return [
        (x + cut, y), (x + w - cut, y), (x + w, y + cut), (x + w, y + h - cut),
        (x + w - cut, y + h), (x + cut, y + h), (x, y + h - cut), (x, y + cut),
    ]


def draw_window(theme_name):
    theme = THEME[theme_name]
    accent = theme["accent"]
    line = theme["line"]
    img = Image.new("RGB", (W, H), (10, 12, 10))
    draw = ImageDraw.Draw(img)
    title = font(22, True)
    body = font(14)
    small = font(12)
    tiny = font(10)
    draw.text((36, 18), "DuelBook 0.7.2 mock  ·  " + theme["title"] + "  ·  Public Ladder", fill=accent, font=title)

    x, y, ww, wh = 250, 90, 460, 660
    left_path, right_path = ART[theme_name]
    left = Image.open(left_path).convert("RGBA").resize((58, 58), Image.LANCZOS)
    right = Image.open(right_path).convert("RGBA").resize((58, 58), Image.LANCZOS)
    img.paste(left, (x - 30, y - 16), left)
    img.paste(right, (x + ww - 28, y - 16), right)

    draw.polygon(chamfer_poly(x, y, ww, wh, CUT), fill=(20, 17, 14), outline=line)
    draw.text((x + 176, y + 12), "DuelBook", fill=accent, font=title)
    draw.ellipse([x + ww - 78, y + 10, x + ww - 58, y + 30], outline=line)
    draw.ellipse([x + ww - 50, y + 10, x + ww - 30, y + 30], outline=line)
    draw.text((x + ww - 44, y + 13), "X", fill=(245, 235, 219), font=small)
    draw.line([x + 20, y + 40, x + ww - 20, y + 40], fill=line)
    draw.text((x + 168, y + 48), "Tirisfal Glades", fill=(150, 142, 128), font=small)
    draw.text((x + 16, y + 70), "Public Ladder", fill=(245, 235, 219), font=title)
    draw.text((x + 16, y + 100), "8 duelists   ·   12 duels today   ·   ratings reset at release", fill=(150, 142, 128), font=small)

    # Closed dropdown on the player's own bracket. The menu stays shut so it does not cover the table.
    draw.polygon(chamfer_poly(x + ww - 150, y + 68, 128, 22, 6), fill=(32, 27, 21), outline=line)
    draw.text((x + ww - 140, y + 72), "Level 60 (you)", fill=(245, 235, 219), font=small)

    headers = [("#", 16), ("Name", 70), ("W", 292), ("L", 328), ("Rating", 368)]
    for text, hx in headers:
        draw.text((x + hx, y + 128), text, fill=(150, 142, 128), font=small)
    draw.line([x + 16, y + 146, x + ww - 28, y + 146], fill=line)

    rows = [
        ("1", "Zynor Zoldyck", "22", "8", "1684"),
        ("2", "Lymoof Nool", "21", "9", "1641"),
        ("3", "Be III", "20", "6", "1610"),
        ("4", "Gunner Frw", "4", "1", "1548 ?"),
        ("5", "Mom Frw", "3", "2", "1522 ?"),
        ("6", "Quicklynow Haystack", "2", "1", "1516 ?"),
        ("7", "Supergreens Express", "1", "0", "1520 ?"),
        ("8", "Orgreen Boghammer", "0", "1", "1480 ?"),
    ]
    for i, row in enumerate(rows):
        yy = y + 154 + i * 28
        if i % 2 == 1:
            draw.rectangle([x + 16, yy, x + ww - 28, yy + 24], fill=(28, 24, 20))
        rank_color = [(255, 209, 51), (199, 204, 214), (204, 128, 51)][i] if i < 3 else (210, 200, 180)
        draw.text((x + 16, yy + 4), row[0], fill=rank_color, font=body)
        draw.text((x + 70, yy + 4), row[1], fill=(245, 235, 219), font=body)
        draw.text((x + 292, yy + 4), row[2], fill=(245, 235, 219), font=body)
        draw.text((x + 328, yy + 4), row[3], fill=(245, 235, 219), font=body)
        rating_color = (150, 142, 128) if row[4].endswith("?") else (245, 235, 219)
        draw.text((x + 368, yy + 4), row[4], fill=rating_color, font=body)

    draw.line([x + 16, y + wh - 118, x + ww - 16, y + wh - 118], fill=line)
    draw.text((x + 16, y + wh - 108), "LATEST", fill=(150, 142, 128), font=small)
    draw.text((x + 16, y + wh - 90), "Zynor Zoldyck defeated Lymoof Nool.", fill=(245, 235, 219), font=small)

    labels = [
        ("Ladder", 18, accent, False),
        ("Ranked", 100, (120, 114, 104), True),
        ("Leagues", 178, (120, 114, 104), True),
        ("Recent", 262, (150, 142, 128), False),
        ("Notifications", 330, (150, 142, 128), False),
    ]
    for text, lx, color, locked in labels:
        draw.text((x + lx, y + wh - 32), text, fill=color, font=small)
        if locked:
            draw.text((x + lx + 2, y + wh - 46), "Soon", fill=(120, 114, 104), font=tiny)
    draw.line([x + 18, y + wh - 12, x + 66, y + wh - 12], fill=accent, width=2)
    return img


def main():
    docs = os.path.join(ROOT, "docs")
    horde = os.path.join(docs, "ui-0.7.2-horde.png")
    alliance = os.path.join(docs, "ui-0.7.2-alliance.png")
    draw_window("horde").save(horde)
    draw_window("alliance").save(alliance)
    print(horde)
    print(alliance)


if __name__ == "__main__":
    main()
