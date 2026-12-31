#!/usr/bin/env python3
"""Compose 0.9.0 Leagues UI mock previews (Bracket and Create views, both factions)."""

from PIL import Image, ImageDraw, ImageFont
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "DuelBook", "Media")
OUT_WORKSPACE = "/workspace/duelbook"
OUT_DOCS = os.path.join(ROOT, "docs")

WINDOW_W, WINDOW_H = 560, 640
PAD = 36
HEADER_BAND = 132
TITLE_H, SUB_H = 24, 16
NAV_H, NAV_BOTTOM = 40, 36
CONTENT_TOP = HEADER_BAND + 4 + 8 + TITLE_H + 4 + SUB_H + 8
TAB_W = (WINDOW_W - 40 - 4) // 5

PANEL = {"alliance": (9, 14, 28), "horde": (28, 7, 6)}
CARD = {"alliance": (18, 26, 46), "horde": (44, 16, 14)}
ACCENT = {"alliance": (47, 111, 214), "horde": (184, 37, 32)}
GOLD = (232, 195, 106)
TEXT = (238, 228, 208)
MUTED = (162, 150, 130)
LINE = (118, 94, 52)

COORD = {
    "alliance": {"banner": (0, 1, 0.25, 0.72), "edge": (0.28, 0.74, 0, 1), "bottom": (0, 1, 0.30, 1)},
    "horde": {"banner": (0, 1, 0.25, 0.72), "edge": (0.28, 0.74, 0, 1), "bottom": (0, 1, 0.30, 1)},
}


def font(size, serif=False, bold=False):
    if serif:
        name = "DejaVuSerif-Bold.ttf" if bold else "DejaVuSerif.ttf"
    else:
        name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)


def load(name):
    return Image.open(os.path.join(MEDIA, name)).convert("RGBA")


def crop_used(img, box):
    w, h = img.size
    return img.crop((int(w * box[0]), int(h * box[2]), int(w * box[1]), int(h * box[3])))


def paste(base, piece, xy):
    base.alpha_composite(piece, (int(xy[0]), int(xy[1])))


def draw_btn(draw, x, y, w, h, label, theme, primary=False):
    fill = ACCENT[theme] + (255,) if primary else CARD[theme] + (255,)
    outline = GOLD if primary else LINE
    draw.rectangle([x, y, x + w, y + h], fill=fill, outline=outline)
    f = font(11, bold=primary)
    tw = draw.textlength(label, font=f)
    draw.text((x + (w - tw) / 2, y + (h - 12) / 2), label, fill=GOLD if primary else TEXT, font=f)


def draw_base(theme):
    faction = "Alliance" if theme == "alliance" else "Horde"
    coord = COORD[theme]
    pad = 70
    canvas = Image.new("RGBA", (WINDOW_W + pad * 2, WINDOW_H + pad * 2 + 26), (16, 14, 12, 255))
    ox, oy = pad, pad
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([ox, oy, ox + WINDOW_W, oy + WINDOW_H], fill=PANEL[theme] + (255,))

    banner = crop_used(load(faction + "-Banner.tga"), coord["banner"]).resize((WINDOW_W + 16, 210), Image.LANCZOS)
    paste(canvas, banner, (ox - 8, oy - 52))
    edge_l = crop_used(load(faction + "-Edge-Left.tga"), coord["edge"]).resize((22, WINDOW_H - 178), Image.LANCZOS)
    edge_r = crop_used(load(faction + "-Edge-Right.tga"), coord["edge"]).resize((22, WINDOW_H - 178), Image.LANCZOS)
    paste(canvas, edge_l, (ox - 4, oy + 150))
    paste(canvas, edge_r, (ox + WINDOW_W - 18, oy + 150))
    bottom = crop_used(load(faction + "-Bottom.tga"), coord["bottom"]).resize((WINDOW_W + 8, 56), Image.LANCZOS)
    paste(canvas, bottom, (ox - 4, oy + WINDOW_H - 40))
    paste(canvas, load(faction + "-Corner-BL.tga").resize((52, 52), Image.LANCZOS), (ox - 8, oy + WINDOW_H - 42))
    paste(canvas, load(faction + "-Corner-BR.tga").resize((52, 52), Image.LANCZOS), (ox + WINDOW_W - 44, oy + WINDOW_H - 42))

    draw = ImageDraw.Draw(canvas)
    tf = font(30, serif=True, bold=True)
    tw = draw.textlength("DuelBook", font=tf)
    draw.text((ox + (WINDOW_W - tw) / 2 + 1, oy + 61), "DuelBook", fill=(0, 0, 0), font=tf)
    draw.text((ox + (WINDOW_W - tw) / 2, oy + 60), "DuelBook", fill=GOLD, font=tf)
    zone = "Stormwind" if theme == "alliance" else "Orgrimmar"
    zf = font(11)
    draw.text((ox + (WINDOW_W - draw.textlength(zone, font=zf)) / 2, oy + 94), zone, fill=MUTED, font=zf)

    header_y = oy + HEADER_BAND + 12
    draw.text((ox + PAD, header_y), "Leagues", fill=GOLD, font=font(15, serif=True, bold=True))
    draw.text((ox + PAD, header_y + TITLE_H + 2), "3 leagues  ·  1 active", fill=MUTED, font=font(10))

    # Nav bar with Leagues active, Ranked locked
    nav_top = oy + WINDOW_H - NAV_BOTTOM - NAV_H
    tabs = [("Ladder", False), ("Ranked", True), ("Leagues", False), ("Recent", False), ("Notifications", False)]
    for i, (label, locked) in enumerate(tabs):
        x = ox + 22 + i * TAB_W
        y = nav_top + 4
        h = NAV_H - 4
        if i == 2:
            draw.rectangle([x, y, x + TAB_W - 1, y + h], fill=ACCENT[theme] + (255,), outline=GOLD)
            draw.line([(x + 16, y + h - 4), (x + TAB_W - 16, y + h - 4)], fill=GOLD, width=2)
            lf = font(11, bold=True)
            lw = draw.textlength(label, font=lf)
            draw.text((x + (TAB_W - lw) / 2, y + 8), label, fill=GOLD, font=lf)
        else:
            color = (120, 116, 108) if locked else (190, 180, 160)
            lf = font(11)
            lw = draw.textlength(label, font=lf)
            shift = -8 if locked else 0
            draw.text((x + (TAB_W - lw) / 2 + shift, y + 8), label, fill=color, font=lf)
            if locked:
                paste(canvas, load("Lock.tga").resize((12, 12), Image.LANCZOS), (int(x + TAB_W / 2 + 22), int(y + 10)))

    # Mock watermark label
    wm = "MOCK PREVIEW — DuelBook 0.9.0 (" + faction + ")"
    wf = font(11)
    draw.text((ox + (WINDOW_W - draw.textlength(wm, font=wf)) / 2, oy + WINDOW_H + 34), wm, fill=(140, 132, 118), font=wf)
    return canvas, draw, ox, oy


def draw_bracket(theme):
    canvas, draw, ox, oy = draw_base(theme)
    cx, cy = ox + PAD, oy + CONTENT_TOP

    draw_btn(draw, cx, cy, 58, 22, "< Back", theme)
    draw.text((cx + 68, cy + 4), "Friday Night Cup", fill=GOLD, font=font(13, bold=True))
    draw_btn(draw, ox + WINDOW_W - PAD - 88, cy, 88, 22, "Export CSV", theme)
    draw.text((cx, cy + 28), "Finished  ·  4 players  ·  Creator", fill=MUTED, font=font(11))

    # Champion banner
    by = cy + 48
    draw.rectangle([cx, by, ox + WINDOW_W - PAD, by + 34], fill=CARD[theme] + (255,), outline=GOLD)
    paste(canvas, load("Laurel-Gold.tga").resize((24, 24), Image.LANCZOS), (cx + 10, by + 5))
    paste(canvas, load("Crown-Gold.tga").resize((18, 18), Image.LANCZOS), (cx + 38, by + 8))
    draw = ImageDraw.Draw(canvas)
    draw.text((cx + 64, by + 9), "CHAMPION: Arthorius", fill=GOLD, font=font(13, bold=True))

    # Round pager
    py = by + 42
    draw_btn(draw, cx, py, 54, 20, "< Prev", theme)
    draw.text((cx + 62, py + 4), "Rounds 1-2 of 2", fill=MUTED, font=font(11))
    draw_btn(draw, cx + 160, py, 54, 20, "Next >", theme)

    # 2 Round columns
    col_y = py + 28
    col_w = 234
    rounds = [
        ("Round 1", [
            ("Arthorius", "Thalenor", "Arthorius"),
            ("Saelindra", "Gromthar", "Saelindra"),
        ]),
        ("Finals", [
            ("Arthorius", "Saelindra", "Arthorius"),
        ]),
    ]
    for ci, (rtitle, matches) in enumerate(rounds):
        rx = cx + ci * (col_w + 18)
        draw.text((rx + 2, col_y), rtitle, fill=GOLD, font=font(11, bold=True))
        for mi, (p1, p2, win) in enumerate(matches):
            my = col_y + 20 + mi * 62
            draw.rectangle([rx, my, rx + col_w, my + 52], fill=CARD[theme] + (255,), outline=LINE)
            draw.text((rx + 10, my + 8), p1, fill=GOLD if win == p1 else MUTED, font=font(11, bold=(win == p1)))
            draw.text((rx + 10, my + 29), p2, fill=GOLD if win == p2 else MUTED, font=font(11, bold=(win == p2)))
            draw_btn(draw, rx + col_w - 52, my + 16, 44, 20, "Reset", theme)

    # Bottom creator bar
    bot_y = oy + WINDOW_H - NAV_BOTTOM - NAV_H - 36
    draw_btn(draw, cx, bot_y, 64, 22, "Sync", theme)
    draw_btn(draw, ox + WINDOW_W - PAD - 74, bot_y, 74, 22, "Delete", theme)
    return canvas.convert("RGB")


def draw_create(theme):
    canvas, draw, ox, oy = draw_base(theme)
    cx, cy = ox + PAD, oy + CONTENT_TOP

    draw_btn(draw, cx, cy, 58, 22, "< Back", theme)
    draw.text((cx + 68, cy + 4), "Create New League", fill=GOLD, font=font(13, bold=True))

    draw.text((cx, cy + 32), "League Name:", fill=TEXT, font=font(11))
    draw.rectangle([cx, cy + 48, cx + 330, cy + 70], fill=CARD[theme] + (255,), outline=LINE)
    draw.text((cx + 8, cy + 53), "Guild Weekend Bracket", fill=TEXT, font=font(11))

    draw.text((cx, cy + 80), "Add Players (2 to 32, Name-Realm):", fill=TEXT, font=font(11))
    draw.rectangle([cx, cy + 96, cx + 190, cy + 118], fill=CARD[theme] + (255,), outline=LINE)
    draw.text((cx + 8, cy + 101), "Kaelen-Forever", fill=MUTED, font=font(11))
    draw_btn(draw, cx + 196, cy + 96, 52, 22, "Add", theme)
    draw_btn(draw, cx + 254, cy + 96, 84, 22, "Add Target", theme)
    draw_btn(draw, cx + 344, cy + 96, 76, 22, "Add Party", theme)

    draw.text((cx, cy + 128), "Roster: 5 / 32 (3 byes added automatically on Start)", fill=MUTED, font=font(11))
    roster = ["Arthorius-Forever", "Saelindra-Forever", "Thalenor-Forever", "Gromthar-Forever", "Vellindra-Forever"]
    for i, name in enumerate(roster):
        ry = cy + 148 + i * 26
        draw.rectangle([cx, ry, ox + WINDOW_W - PAD, ry + 22], fill=CARD[theme] + (255,))
        draw.text((cx + 8, ry + 4), f"{i + 1}.  {name}", fill=TEXT, font=font(11))
        draw_btn(draw, ox + WINDOW_W - PAD - 64, ry + 2, 60, 18, "Remove", theme)

    bot_y = oy + WINDOW_H - NAV_BOTTOM - NAV_H - 36
    draw_btn(draw, cx, bot_y, 128, 26, "Create League", theme, primary=True)
    return canvas.convert("RGB")


def main():
    os.makedirs(OUT_WORKSPACE, exist_ok=True)
    os.makedirs(OUT_DOCS, exist_ok=True)
    shots = {
        "ui-0.9.0-leagues-bracket-alliance.png": draw_bracket("alliance"),
        "ui-0.9.0-leagues-bracket-horde.png": draw_bracket("horde"),
        "ui-0.9.0-leagues-create-alliance.png": draw_create("alliance"),
        "ui-0.9.0-leagues-create-horde.png": draw_create("horde"),
    }
    for name, img in shots.items():
        img.save(os.path.join(OUT_WORKSPACE, name))
        img.save(os.path.join(OUT_DOCS, name))
        print(name, img.size)


if __name__ == "__main__":
    main()
