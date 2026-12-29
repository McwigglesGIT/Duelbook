#!/usr/bin/env python3
"""Compose 0.7.7 mocks from the frame textures and the live UI anchors."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "DuelBook", "Media")
OUT = "/cursor/stores/bot/duelbook"

# Same numbers as DuelBook/UI.lua.
WINDOW_W, WINDOW_H = 560, 640
PAD = 36
HEADER_BAND = 132
ZONE_H, TITLE_H, SUB_H = 0, 24, 16
NAV_H, NAV_BOTTOM = 40, 36
TICKER_BOTTOM, INFO_H = 82, 20
ROW_H, ROW_GAP, SECTION_H = 26, 2, 16
CONTENT_TOP = HEADER_BAND + 4 + ZONE_H + 8 + TITLE_H + 4 + SUB_H + 8
TAB_W = (WINDOW_W - 40 - 4) // 5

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
ACCENT = {
    "alliance": (47, 111, 214),
    "horde": (184, 37, 32),
}
GOLD = (232, 195, 106)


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
    base.alpha_composite(piece, (int(xy[0]), int(xy[1])))


def draw_window(theme, empty=False):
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
        # Crest texture is 84px, centered 2px below the frame top, matching crestEmblem.
        cx, cy, size = ox + WINDOW_W / 2, oy + 2, 84
        draw.ellipse([cx - size / 2 + 8, cy - size / 2 + 8, cx + size / 2 - 8, cy + size / 2 - 8], outline=(196, 150, 64), width=3)
        draw.polygon(
            [(cx, cy - 22), (cx + 18, cy + 16), (cx - 18, cy + 16)],
            fill=(168, 36, 28),
        )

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
    tf = font(30, serif=True, bold=True)
    tw = draw.textlength(title, font=tf)
    # brandTitle is centered 76px below the frame top.
    draw.text((ox + (WINDOW_W - tw) / 2 + 1, oy + 76 - 16 + 1), title, fill=(0, 0, 0), font=tf)
    draw.text((ox + (WINDOW_W - tw) / 2, oy + 76 - 16), title, fill=GOLD, font=tf)
    zone = "Undercity" if theme == "horde" else "Stormwind"
    zf = font(11)
    zw = draw.textlength(zone, font=zf)
    draw.text((ox + (WINDOW_W - zw) / 2, oy + 94), zone, fill=(158, 143, 117), font=zf)

    # Options and close sit at TOPRIGHT y=-108, inside the rails.
    gx, gy = ox + WINDOW_W - 72 - 10, oy + 112
    draw.ellipse([gx - 6, gy - 6, gx + 6, gy + 6], outline=GOLD, width=2)
    draw.ellipse([gx - 2, gy - 2, gx + 2, gy + 2], fill=GOLD)
    draw.text((ox + WINDOW_W - 46 - 14, oy + 106), "X", fill=GOLD, font=font(16, bold=True))

    header_y = oy + HEADER_BAND + 4 + ZONE_H + 8
    draw.text((ox + PAD, header_y), "Public Ladder", fill=(236, 220, 180), font=font(15, serif=True, bold=True))
    bracket = "Level 50-59 (you)" if empty else "Level 60"
    bf = font(12)
    bw = draw.textlength(bracket, font=bf)
    draw.text((ox + WINDOW_W - PAD - 16 - bw, header_y + 2), bracket, fill=(220, 180, 90), font=bf)
    paste(canvas, load("Chevron.tga").resize((12, 12), Image.LANCZOS), (int(ox + WINDOW_W - PAD - 12), int(header_y + 4)))
    sub = "0 duelists  ·  12 duels today  ·  ratings reset at release" if empty else "8 duelists  ·  ratings reset at release"
    draw.text((ox + PAD, header_y + TITLE_H + 4), sub, fill=(150, 140, 120), font=font(10))

    if empty:
        cx = ox + WINDOW_W / 2
        cy = oy + CONTENT_TOP + 150
        draw.line([(cx - 10, cy - 10), (cx + 10, cy + 10)], fill=(210, 200, 180), width=3)
        draw.line([(cx + 10, cy - 10), (cx - 10, cy + 10)], fill=(210, 200, 180), width=3)
        msg = "No duels in this bracket yet. Challenge someone!"
        mf = font(12)
        mw = draw.textlength(msg, font=mf)
        draw.text((cx - mw / 2, cy + 22), msg, fill=(170, 160, 140), font=mf)
    else:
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

    # Ticker row: BOTTOMLEFT PAD, TICKER_BOTTOM, height INFO_H.
    ticker_top = oy + WINDOW_H - TICKER_BOTTOM - INFO_H
    draw.text((ox + PAD, ticker_top + 4), "Zynor Zoldyck defeated Urifury Furyan  ·  2h ago", fill=(168, 156, 136), font=font(10))

    # Tab bar: inset 20, bottom NAV_BOTTOM, five equal tabs.
    nav_top = oy + WINDOW_H - NAV_BOTTOM - NAV_H
    tabs = [("Ladder", False), ("Ranked", True), ("Leagues", True), ("Recent", False), ("Notifications", False)]
    for i, (label, locked) in enumerate(tabs):
        x = ox + 20 + 2 + i * TAB_W
        y = nav_top + 4
        h = NAV_H - 4
        if i == 0:
            draw.rectangle([x, y, x + TAB_W - 1, y + h], fill=ACCENT[theme] + (255,), outline=GOLD)
            draw.line([(x + 18, y + h - 4), (x + TAB_W - 18, y + h - 4)], fill=GOLD, width=2)
            draw.ellipse([x + 8, y + 8, x + 22, y + 22], outline=GOLD, width=1)
            draw.text((x + 28, y + 8), label, fill=GOLD, font=font(11, bold=True))
        else:
            color = (120, 116, 108) if locked else (190, 180, 160)
            lf = font(11)
            lw = draw.textlength(label, font=lf)
            shift = -8 if locked else 0
            draw.text((x + (TAB_W - lw) / 2 + shift, y + 8), label, fill=color, font=lf)
            if locked:
                paste(canvas, load("Lock.tga").resize((12, 12), Image.LANCZOS), (int(x + TAB_W / 2 + 22), int(y + 10)))

    # Badge stays inside the Notifications tab, 12px, inset 2.
    notify_x = ox + 20 + 2 + 4 * TAB_W
    badge = 12
    bx = notify_x + TAB_W - 2 - badge
    by = nav_top + 4 + 2
    draw.rectangle([bx, by, bx + badge, by + badge], fill=(219, 41, 36, 255))
    draw.text((bx + 3, by + 1), "2", fill=(255, 255, 255), font=font(9, bold=True))

    return canvas.convert("RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    shots = {
        "ui-0.7.7-alliance.png": draw_window("alliance"),
        "ui-0.7.7-horde.png": draw_window("horde"),
        "ui-0.7.7-horde-empty.png": draw_window("horde", empty=True),
    }
    for name, image in shots.items():
        image.save(os.path.join(OUT, name))
        image.save(os.path.join(ROOT, "docs", name))
        print(name, image.size)


if __name__ == "__main__":
    main()
