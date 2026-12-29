#!/usr/bin/env python3
"""Composite the 0.7.0 window mock with the owner's pauldron art."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEFT = os.path.join("/tmp/pauldron-art/Pauldron-Left.png")
RIGHT = os.path.join("/tmp/pauldron-art/Pauldron-Right.png")
OUT = os.path.join(ROOT, "docs", "ui-0.7.0-mock.png")

W, H = 1180, 860
img = Image.new("RGB", (W, H), (8, 7, 6))
draw = ImageDraw.Draw(img)

try:
    font_title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 14)
    font_small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 12)
except Exception:
    font_title = font = font_small = ImageFont.load_default()

def window(x, y, title):
    ww, wh = 460, 700
    draw.rectangle([x, y, x + ww, y + wh], fill=(20, 17, 14), outline=(97, 76, 41))
    draw.rectangle([x + 3, y + 3, x + ww - 3, y + wh - 3], outline=(245, 197, 66))
    draw.rectangle([x + 1, y + 1, x + ww - 1, y + 48], fill=(46, 10, 10))
    draw.text((x + 16, y + 84), title, fill=(245, 197, 66), font=font_title)
    draw.text((x + 16, y + 114), "ratings reset at release", fill=(178, 163, 132), font=font_small)
    # cog and close sit inward and below the right pauldron
    draw.rectangle([x + ww - 130, y + 42, x + ww - 108, y + 64], outline=(97, 76, 41), fill=(32, 27, 21))
    draw.rectangle([x + ww - 104, y + 42, x + ww - 82, y + 64], outline=(97, 76, 41), fill=(32, 27, 21))
    draw.text((x + ww - 98, y + 44), "X", fill=(245, 235, 219), font=font_small)
    rows = [
        "1   Zynor Zoldyck          1048",
        "2   Lymoof Nool            1027",
        "3   Be III                 1016",
        "4   Gunner Frw             1016",
        "5   Mom Frw                 984",
        "6   Quicklynow Haystack     984",
    ]
    top = y + 186
    for i, row in enumerate(rows):
        yy = top + i * 28
        draw.rectangle([x + 16, yy, x + ww - 28, yy + 24], fill=(32, 27, 21))
        draw.text((x + 24, yy + 4), row, fill=(245, 235, 219), font=font)
    draw.rectangle([x + 16, y + wh - 96, x + ww - 16, y + wh - 60], fill=(245, 197, 66))
    draw.text((x + 170, y + wh - 88), "Open Rated", fill=(20, 17, 14), font=font)
    return ww, wh

draw.text((40, 18), "DuelBook 0.7.0 mock  ·  Public Ladder with pauldrons", fill=(245, 197, 66), font=font_title)
window(70, 90, "Public Ladder")

left = Image.open(LEFT).convert("RGBA").resize((108, 108), Image.LANCZOS)
right = Image.open(RIGHT).convert("RGBA").resize((108, 108), Image.LANCZOS)
img.paste(left, (70 - 34, 90 - 26), left)
img.paste(right, (70 + 460 - 108 + 34, 90 - 26), right)

# Options panel sketch
ox, oy = 620, 90
draw.rectangle([ox, oy, ox + 440, oy + 560], fill=(20, 17, 14), outline=(97, 76, 41))
draw.text((ox + 16, oy + 14), "Options", fill=(245, 197, 66), font=font_title)
draw.text((ox + 16, oy + 52), "Window   Alerts   Share   Bugs   About", fill=(178, 163, 132), font=font_small)
draw.text((ox + 16, oy + 90), "Window scale  1.00", fill=(245, 235, 219), font=font)
draw.rectangle([ox + 16, oy + 116, ox + 236, oy + 132], fill=(32, 27, 21))
draw.rectangle([ox + 120, oy + 116, ox + 132, oy + 132], fill=(245, 197, 66))
draw.text((ox + 16, oy + 150), "Show armour decorations", fill=(245, 235, 219), font=font)
draw.text((ox + 16, oy + 180), "Faction theme: Auto / Horde / Alliance / Neutral", fill=(245, 235, 219), font=font)
draw.text((ox + 16, oy + 230), "Bugs: Report a bug    Copy bug report", fill=(245, 235, 219), font=font)
draw.rectangle([ox + 16, oy + 270, ox + 420, oy + 500], fill=(32, 27, 21))
draw.text((ox + 24, oy + 280), "Paste this at github.com/McwigglesGIT/Duelbook/issues/new", fill=(178, 163, 132), font=font_small)

img.save(OUT)
print(OUT)
