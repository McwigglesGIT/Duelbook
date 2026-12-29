#!/usr/bin/env python3
"""Draw the 0.7.1 Ladder mock, with and without shoulder armor."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEFT = "/tmp/pauldron-art/Pauldron-Left.png"
RIGHT = "/tmp/pauldron-art/Pauldron-Right.png"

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


def draw_window(shoulders):
    img = Image.new("RGB", (W, H), (10, 12, 10))
    draw = ImageDraw.Draw(img)
    title = font(22, True)
    body = font(14)
    small = font(12)
    draw.text((36, 18), "DuelBook 0.7.1 mock  ·  Public Ladder", fill=(245, 197, 66), font=title)

    x, y, ww, wh = 250, 90, 460, 660
    if shoulders:
        left = Image.open(LEFT).convert("RGBA").resize((58, 58), Image.LANCZOS)
        right = Image.open(RIGHT).convert("RGBA").resize((58, 58), Image.LANCZOS)
        img.paste(left, (x - 30, y - 16), left)
        img.paste(right, (x + ww - 28, y - 16), right)

    draw.polygon(chamfer_poly(x, y, ww, wh, CUT), fill=(20, 17, 14), outline=(97, 76, 41))
    draw.text((x + 176, y + 12), "DuelBook", fill=(245, 197, 66), font=title)
    draw.ellipse([x + ww - 78, y + 10, x + ww - 58, y + 30], outline=(97, 76, 41))
    draw.ellipse([x + ww - 50, y + 10, x + ww - 30, y + 30], outline=(97, 76, 41))
    draw.text((x + ww - 44, y + 13), "X", fill=(245, 235, 219), font=small)
    draw.line([x + 20, y + 40, x + ww - 20, y + 40], fill=(97, 76, 41))
    draw.text((x + 168, y + 48), "Tirisfal Glades", fill=(150, 142, 128), font=small)
    draw.text((x + 16, y + 70), "Public Ladder", fill=(245, 235, 219), font=title)
    draw.text((x + 16, y + 100), "8 duelists   ·   12 duels today   ·   ratings reset at release", fill=(150, 142, 128), font=small)

    headers = [("#", 16), ("Name", 70), ("W", 300), ("L", 340), ("Rating", 390)]
    for text, hx in headers:
        draw.text((x + hx, y + 128), text, fill=(150, 142, 128), font=small)
    draw.line([x + 16, y + 146, x + ww - 28, y + 146], fill=(70, 58, 40))

    rows = [
        ("1", "Zynor Zoldyck", "4", "1", "1048"),
        ("2", "Lymoof Nool", "3", "1", "1027"),
        ("3", "Be III", "1", "0", "1016"),
        ("4", "Gunner Frw", "1", "0", "1016"),
        ("5", "Mom Frw", "0", "1", "984"),
        ("6", "Quicklynow Haystack", "0", "1", "984"),
        ("7", "Supergreens Express", "2", "1", "982"),
        ("8", "Orgreen Boghammer", "1", "3", "973"),
    ]
    for i, row in enumerate(rows):
        yy = y + 154 + i * 28
        if i % 2 == 1:
            draw.rectangle([x + 16, yy, x + ww - 28, yy + 24], fill=(28, 24, 20))
        draw.text((x + 16, yy + 4), row[0], fill=(210, 200, 180), font=body)
        draw.text((x + 70, yy + 4), row[1], fill=(245, 235, 219), font=body)
        draw.text((x + 300, yy + 4), row[2], fill=(245, 235, 219), font=body)
        draw.text((x + 340, yy + 4), row[3], fill=(245, 235, 219), font=body)
        draw.text((x + 390, yy + 4), row[4], fill=(245, 235, 219), font=body)

    draw.line([x + 16, y + wh - 148, x + ww - 16, y + wh - 148], fill=(70, 58, 40))
    draw.text((x + 16, y + wh - 138), "LATEST", fill=(150, 142, 128), font=small)
    draw.text((x + 16, y + wh - 120), "Zynor Zoldyck defeated Lymoof Nool.", fill=(245, 235, 219), font=small)
    draw.polygon(chamfer_poly(x + 16, y + wh - 92, ww - 32, 32, 6), fill=(245, 197, 66))
    draw.text((x + 176, y + wh - 84), "Open Rated", fill=(20, 17, 14), font=body)

    labels = [("Ladder", 36), ("Rated", 140), ("Recent", 236), ("Notifications", 318)]
    for text, lx in labels:
        color = (245, 197, 66) if text == "Ladder" else (150, 142, 128)
        draw.text((x + lx, y + wh - 32), text, fill=color, font=small)
    draw.line([x + 36, y + wh - 12, x + 84, y + wh - 12], fill=(245, 197, 66), width=2)
    return img


def main():
    docs = os.path.join(ROOT, "docs")
    with_shoulders = os.path.join(docs, "ui-0.7.1-mock.png")
    without = os.path.join(docs, "ui-0.7.1-mock-noshoulders.png")
    draw_window(True).save(with_shoulders)
    draw_window(False).save(without)
    print(with_shoulders)
    print(without)


if __name__ == "__main__":
    main()
