#!/usr/bin/env python3
"""Compose 0.7.6 mocks from the sliced frame textures and the window coordinates."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "DuelBook", "Media")
OUT = "/cursor/stores/bot/duelbook"

# Same numbers as DuelBook/UI.lua.
WINDOW_W, WINDOW_H = 560, 640
PAD = 36
HEADER_BAND = 168
ZONE_H, TITLE_H, SUB_H = 16, 24, 16
NAV_H = 44
ROW_H, ROW_GAP, SECTION_H = 26, 2, 16
CONTENT_TOP = HEADER_BAND + 4 + ZONE_H + 8 + TITLE_H + 4 + SUB_H + 8
BOTTOM_STACK = NAV_H + 36 + 20 + 8

ROWS = [
    ("1", "Arthorius", "3", "1", "1542", "Gold"),
    ("2", "Saelindra", "1", "0", "1520", "Silver"),
    ("3", "Thalenor", "1", "0", "1520", "Bronze"),
    ("4", "Kaelen Stormblade", "2", "1", "1514", None),
    ("5", "Meadar", "2", "2", "1495", None),
    ("6", "Vellindra", "1", "2", "1486", None),
    ("7", "Gromthar", "0", "1", "1480", None),
    ("8", "Lysandrie", "0", "2", "1463", None),
]
PANEL = {
    "alliance": (9, 14, 28),
    "horde": (28, 7, 6),
}
TITLE = {
    "alliance": (232, 196, 110),
    "horde": (232, 196, 110),
}


def font(size, serif=False, bold=False):
    if serif:
        name = "DejaVuSerif-Bold.ttf" if bold else "DejaVuSerif.ttf"
    else:
        name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)


def load(name):
    return Image.open(os.path.join(MEDIA, name)).convert("RGBA")


def crop_used(im, box):
    w, h = im.size
    l, r, t, b = box
    return im.crop((int(l * w), int(t * h), int(r * w), int(b * h)))


COORD = {
    "alliance": {
        "banner": (0, 1, 0, 0.8046875),
        "edge": (0.3125, 0.6875, 0, 1),
        "bottom": (0, 1, 0.25, 1),
    },
    "horde": {
        "banner": (0, 1, 0, 0.92578125),
        "edge": (0.21875, 0.765625, 0, 1),
        "bottom": (0, 1, 0.296875, 1),
    },
}


def paste(base, piece, xy):
    base.alpha_composite(piece, xy)


def draw_window(theme):
    faction = "Alliance" if theme == "alliance" else "Horde"
    coord = COORD[theme]
    pad = 70
    canvas = Image.new("RGBA", (WINDOW_W + pad * 2, WINDOW_H + pad * 2 + 20), (16, 14, 12, 255))
    ox, oy = pad, pad
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([ox, oy, ox + WINDOW_W, oy + WINDOW_H], fill=PANEL[theme] + (255,))

    banner = crop_used(load(faction + "-Banner.tga"), coord["banner"]).resize((WINDOW_W + 16, 210), Image.LANCZOS)
    paste(canvas, banner, (ox - 8, oy - 52))
    if theme == "horde":
        # The game overlays Interface\\TargetingFrame\\UI-PVP-Horde on the empty shield.
        draw.ellipse([ox + WINDOW_W / 2 - 16, oy - 2, ox + WINDOW_W / 2 + 16, oy + 30], outline=(196, 150, 64), width=2)
        draw.polygon([(ox + WINDOW_W / 2, oy + 4), (ox + WINDOW_W / 2 + 10, oy + 22), (ox + WINDOW_W / 2 - 10, oy + 22)], fill=(168, 36, 28))

    edge_l = crop_used(load(faction + "-Edge-Left.tga"), coord["edge"]).resize((22, WINDOW_H - 150 - 28), Image.LANCZOS)
    edge_r = crop_used(load(faction + "-Edge-Right.tga"), coord["edge"]).resize((22, WINDOW_H - 150 - 28), Image.LANCZOS)
    paste(canvas, edge_l, (ox - 4, oy + 150))
    paste(canvas, edge_r, (ox + WINDOW_W - 18, oy + 150))

    bottom = crop_used(load(faction + "-Bottom.tga"), coord["bottom"]).resize((WINDOW_W + 8, 56), Image.LANCZOS)
    paste(canvas, bottom, (ox - 4, oy + WINDOW_H - 40))
    paste(canvas, load(faction + "-Corner-BL.tga").resize((52, 52), Image.LANCZOS), (ox - 8, oy + WINDOW_H - 42))
    paste(canvas, load(faction + "-Corner-BR.tga").resize((52, 52), Image.LANCZOS), (ox + WINDOW_W - 44, oy + WINDOW_H - 42))

    draw = ImageDraw.Draw(canvas)
    title = "DuelBook"
    tf = font(22, serif=True, bold=True)
    tw = draw.textlength(title, font=tf)
    draw.text((ox + (WINDOW_W - tw) / 2, oy + 96), title, fill=TITLE[theme], font=tf)
    draw.text((ox + PAD, oy + CONTENT_TOP - TITLE_H - SUB_H - 8), "Public Ladder", fill=(236, 220, 180), font=font(15, serif=True, bold=True))
    bracket = "Level 60"
    bf = font(12)
    bw = draw.textlength(bracket, font=bf)
    draw.text((ox + WINDOW_W - PAD - 16 - bw, oy + CONTENT_TOP - TITLE_H - SUB_H - 6), bracket, fill=(220, 180, 90), font=bf)
    paste(canvas, load("Chevron.tga").resize((12, 12), Image.LANCZOS), (int(ox + WINDOW_W - PAD - 12), int(oy + CONTENT_TOP - TITLE_H - SUB_H - 4)))
    draw.text((ox + PAD, oy + CONTENT_TOP - SUB_H - 2), "8 duelists  ·  ratings reset at release", fill=(150, 140, 120), font=font(10))

    headers = [("#", 4), ("Name", 56), ("W", 318), ("L", 356), ("Rating", 400)]
    hy = oy + CONTENT_TOP
    for text, hx in headers:
        draw.text((ox + PAD + hx, hy), text, fill=(168, 150, 110), font=font(11))
    draw.line([(ox + PAD, hy + SECTION_H), (ox + WINDOW_W - PAD, hy + SECTION_H)], fill=(120, 96, 48))

    for i, (rank, name, wins, losses, rating, metal) in enumerate(ROWS):
        ry = hy + SECTION_H + 4 + i * (ROW_H + ROW_GAP)
        if metal == "Gold":
            draw.rectangle([ox + PAD, ry, ox + WINDOW_W - PAD, ry + ROW_H], fill=(90, 68, 22, 255))
        elif metal == "Silver":
            draw.rectangle([ox + PAD, ry, ox + WINDOW_W - PAD, ry + ROW_H], fill=(70, 72, 78, 255))
        elif metal == "Bronze":
            draw.rectangle([ox + PAD, ry, ox + WINDOW_W - PAD, ry + ROW_H], fill=(78, 46, 24, 255))
        elif i % 2 == 1:
            shade = (18, 24, 42) if theme == "alliance" else (42, 14, 12)
            draw.rectangle([ox + PAD, ry, ox + WINDOW_W - PAD, ry + ROW_H], fill=shade)
        if metal:
            paste(canvas, load("Laurel-" + metal + ".tga").resize((22, 22), Image.LANCZOS), (ox + PAD + 2, ry + 2))
            paste(canvas, load("Crown-" + metal + ".tga").resize((16, 16), Image.LANCZOS), (ox + PAD + 34, ry + 5))
        draw.text((ox + PAD + 8, ry + 5), rank, fill=(230, 210, 160), font=font(12))
        draw.text((ox + PAD + 56, ry + 5), name, fill=(236, 226, 206), font=font(12))
        draw.text((ox + PAD + 322, ry + 5), wins, fill=(220, 210, 190), font=font(12))
        draw.text((ox + PAD + 360, ry + 5), losses, fill=(220, 210, 190), font=font(12))
        rw = draw.textlength(rating, font=font(12))
        draw.text((ox + PAD + 450 - rw, ry + 5), rating, fill=(220, 210, 190), font=font(12))

    # Tab bar, raised above the bottom rail.
    nav_y = oy + WINDOW_H - 34 - NAV_H
    tabs = [("Ladder", False), ("Ranked", True), ("Leagues", True), ("Recent", False), ("Notifications", False)]
    slot = (WINDOW_W - 36) / 5
    for i, (label, locked) in enumerate(tabs):
        x = ox + 18 + i * slot
        fill = (70, 48, 16, 255) if i == 0 else (20, 16, 14, 255)
        draw.rounded_rectangle([x, nav_y + 6, x + slot - 6, nav_y + NAV_H - 4], radius=4, fill=fill)
        color = (232, 196, 110) if i == 0 else ((120, 116, 108) if locked else (190, 180, 160))
        draw.text((x + 8, nav_y + 14), label, fill=color, font=font(11))
        if locked:
            paste(canvas, load("Lock.tga").resize((12, 12), Image.LANCZOS), (int(x + slot - 24), int(nav_y + 16)))

    return canvas.convert("RGB")


def draw_toasts():
    img = Image.new("RGB", (820, 280), (16, 14, 12))
    draw = ImageDraw.Draw(img)
    draw.text((24, 16), "DuelBook 0.7.6 toasts", fill=(220, 180, 90), font=font(18, serif=True, bold=True))
    cards = [
        (24, 60, (9, 14, 28), "Victory!", "You beat Thalenor. +18 rating (1538)"),
        (420, 60, (28, 7, 6), "Aww, tough one.", "Thalenor took this one. -16 rating (1484)"),
    ]
    for x, y, fill, head, body in cards:
        draw.rounded_rectangle([x, y, x + 360, y + 110], radius=6, fill=fill, outline=(184, 142, 56))
        edge = load("Alliance-Edge-Left.tga" if fill[2] > fill[0] else "Horde-Edge-Left.tga").resize((10, 100), Image.LANCZOS)
        img.paste(edge, (x + 4, y + 6), edge)
        draw.text((x + 120, y + 12), "D U E L B O O K", fill=(184, 142, 56), font=font(10))
        draw.text((x + 28, y + 36), head, fill=(232, 196, 110), font=font(18, serif=True, bold=True))
        draw.text((x + 28, y + 68), body, fill=(220, 210, 190), font=font(12))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    shots = {
        "ui-0.7.6-alliance.png": draw_window("alliance"),
        "ui-0.7.6-horde.png": draw_window("horde"),
        "ui-0.7.6-toasts.png": draw_toasts(),
    }
    for name, image in shots.items():
        image.save(os.path.join(OUT, name))
        image.save(os.path.join(ROOT, "docs", name))
        print(name, image.size)


if __name__ == "__main__":
    main()
