#!/usr/bin/env python3
"""Draw the 0.7.5 ladder, empty-state, and toast mocks."""

from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = "/cursor/stores/bot/duelbook"
ART = {
    "horde": (
        "/tmp/pauldron-art/Horde-Pauldron-Left.png",
        "/tmp/pauldron-art/Horde-Pauldron-Right.png",
    ),
    "alliance": (
        "/tmp/alliance-art/Alliance-Pauldron-Left.png",
        "/tmp/alliance-art/Alliance-Pauldron-Right.png",
    ),
}
THEME = {
    "horde": {"accent": (196, 48, 40), "gold": (212, 168, 72), "title": "Horde"},
    "alliance": {"accent": (62, 122, 214), "gold": (212, 176, 84), "title": "Alliance"},
}

ROWS = [
    ("1", "Zynor Zoldyck", "3", "1", "1542", False),
    ("2", "Be Iii", "1", "0", "1520", True),
    ("3", "Gunner Ftw", "1", "0", "1520", True),
    ("4", "Lilnoot Noot", "2", "1", "1514", True),
    ("5", "Supergreens Express", "2", "2", "1495", True),
    ("6", "Orgreen Bonghammer", "1", "2", "1486", True),
    ("7", "Mmm Ftw", "0", "1", "1480", True),
    ("8", "Quicklynow Havathee", "0", "1", "1480", True),
    ("9", "Urifury Furyan", "0", "2", "1463", True),
]
MEDAL = {1: (212, 176, 72), 2: (176, 180, 188), 3: (176, 112, 64)}


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)


def chamfer(x, y, w, h, cut):
    return [
        (x + cut, y), (x + w - cut, y), (x + w, y + cut), (x + w, y + h - cut),
        (x + w - cut, y + h), (x + cut, y + h), (x, y + h - cut), (x, y + cut),
    ]


def paste_pauldron(img, path, xy, size):
    art = Image.open(path).convert("RGBA").resize((size, size), Image.LANCZOS)
    img.paste(art, xy, art)


def draw_lock(draw, x, y, color):
    draw.rounded_rectangle([x, y + 5, x + 8, y + 11], radius=1, fill=color)
    draw.arc([x + 1, y, x + 7, y + 8], 200, 340, fill=color)


def draw_window(theme_name, empty=False, hover_locked=True):
    theme = THEME[theme_name]
    accent = theme["accent"]
    gold = theme["gold"]
    scale = 1
    ww, wh = 460, (420 if empty else 510)
    pad = 48
    canvas_w = ww + pad * 2
    canvas_h = wh + pad * 2 + (78 if hover_locked else 0)
    img = Image.new("RGBA", (canvas_w * scale, canvas_h * scale), (12, 14, 12, 255))
    draw = ImageDraw.Draw(img)
    # Soft outer shadow.
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    x, y = pad * scale, pad * scale
    W, H = ww * scale, wh * scale
    sd.polygon(chamfer(x + 6, y + 10, W, H, 16), fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(10))
    img = Image.alpha_composite(img, shadow)
    draw = ImageDraw.Draw(img)

    left, right = ART[theme_name]
    paste_pauldron(img, left, (x - 36, y - 18), 72)
    paste_pauldron(img, right, (x + W - 36, y - 18), 72)
    draw = ImageDraw.Draw(img)

    draw.polygon(chamfer(x, y, W, H, 16), fill=(22, 18, 15, 255))
    # Faint top wash.
    wash = Image.new("RGBA", img.size, (0, 0, 0, 0))
    wd = ImageDraw.Draw(wash)
    for i in range(80):
        a = int(28 * (1 - i / 80))
        wd.line([(x + 8, y + 8 + i), (x + W - 8, y + 8 + i)], fill=(255, 236, 210, a))
    img = Image.alpha_composite(img, wash)
    draw = ImageDraw.Draw(img)
    draw.line([(x + 18, y + 64), (x + W - 18, y + 64)], fill=(58, 48, 40, 255))

    title_f = font(28, True)
    section = font(22, True)
    body = font(16)
    meta = font(13)
    tiny = font(12)

    brand = "DuelBook"
    bw = draw.textlength(brand, font=title_f)
    draw.text((x + (W - bw) / 2, y + 14), brand, fill=accent + (255,), font=title_f)
    draw.text((x + W - 78, y + 16), "⚙", fill=(196, 184, 160, 255), font=section)
    draw.text((x + W - 42, y + 14), "×", fill=(214, 204, 188, 255), font=title_f)
    # Short centred rule.
    draw.line([(x + W / 2 - 36, y + 52), (x + W / 2 + 36, y + 52)], fill=accent + (220,), width=2)
    zone = "Tirisfal Glades"
    zw = draw.textlength(zone, font=meta)
    draw.text((x + (W - zw) / 2, y + 68), zone, fill=(132, 124, 112, 255), font=meta)

    draw.text((x + 28, y + 96), "Public Ladder", fill=(236, 226, 210, 255), font=section)
    bracket = "Level 60  v"
    brw = draw.textlength(bracket, font=body)
    draw.text((x + W - 28 - brw, y + 100), bracket, fill=accent + (255,), font=body)
    sub = "No duels yet" if empty else "9 duelists  ·  12 duels today  ·  ratings reset at release"
    draw.text((x + 28, y + 128), sub, fill=(132, 124, 112, 255), font=meta)

    # Watermark.
    mark = Image.new("RGBA", img.size, (0, 0, 0, 0))
    md = ImageDraw.Draw(mark)
    md.ellipse([x + W / 2 - 70, y + 210, x + W / 2 + 70, y + 350], outline=accent + (18,), width=8)
    img = Image.alpha_composite(img, mark)
    draw = ImageDraw.Draw(img)

    if empty:
        draw.ellipse([x + W / 2 - 22, y + 230, x + W / 2 + 22, y + 274], outline=gold + (200,), width=2)
        msg = "No duels in this bracket yet. Challenge someone!"
        mw = draw.textlength(msg, font=body)
        draw.text((x + (W - mw) / 2, y + 292), msg, fill=(168, 158, 142, 255), font=body)
    else:
        headers = [("#", 28), ("Name", 78), ("W", 318), ("L", 356), ("Rating", 392)]
        for text, hx in headers:
            draw.text((x + hx, y + 156), text, fill=(132, 124, 112, 255), font=meta)
        for i, (rank, name, wins, losses, rating, provisional) in enumerate(ROWS):
            ry = y + 180 + i * 28
            if i % 2 == 0:
                draw.rectangle([x + 16, ry - 2, x + W - 16, ry + 24], fill=(36, 30, 26, 255))
            medal = MEDAL.get(i + 1)
            if medal:
                draw.rectangle([x + 16, ry, x + 20, ry + 20], fill=medal + (220,))
            if name == "Mmm Ftw":
                draw.rectangle([x + 16, ry, x + 20, ry + 20], fill=accent + (230,))
            rank_color = medal if medal else (168, 158, 142)
            draw.text((x + 28, ry), rank, fill=rank_color + (255,), font=body)
            draw.ellipse([x + 52, ry + 2, x + 68, ry + 18], outline=(gold if medal else (120, 112, 96)) + (220,))
            name_color = (248, 240, 224) if name == "Mmm Ftw" else (220, 210, 194)
            draw.text((x + 78, ry), name, fill=name_color + (255,), font=body)
            draw.text((x + 322, ry), wins, fill=(200, 190, 174, 255), font=body)
            draw.text((x + 360, ry), losses, fill=(200, 190, 174, 255), font=body)
            rw = draw.textlength(rating, font=body)
            draw.text((x + 430 - rw, ry), rating, fill=(220, 210, 194, 255), font=body)
            if provisional:
                draw.text((x + 432, ry - 2), "?", fill=(120, 112, 100, 255), font=tiny)

    latest = "Zynor Zoldyck defeated Urifury Furyan  ·  1h ago" if not empty else "No duels recorded yet"
    draw.text((x + 28, y + H - 78), "⚔  " + latest, fill=(132, 124, 112, 255), font=meta)

    nav = [("Ladder", False), ("Ranked", True), ("Leagues", True), ("Recent", False), ("Notifications", False)]
    slot = (W - 32) / 5
    for i, (label, locked) in enumerate(nav):
        cx = x + 16 + slot * i + slot / 2
        lw = draw.textlength(label, font=meta)
        color = (accent if i == 0 else ((110, 104, 96) if locked else (176, 166, 150)))
        alpha = 110 if locked else 255
        draw.text((cx - lw / 2, y + H - 48), label, fill=color + (alpha,), font=meta)
        if locked:
            draw_lock(draw, cx + lw / 2 + 6, y + H - 46, (110, 104, 96, 140))
        if i == 0:
            draw.line([(cx - 22, y + H - 26), (cx + 22, y + H - 26)], fill=accent + (255,), width=3)
        if i == 4:
            draw.ellipse([cx + lw / 2 + 4, y + H - 50, cx + lw / 2 + 12, y + H - 42], fill=accent + (255,))

    if hover_locked:
        tip_x, tip_y = x + 120, y + H + 8
        draw.rounded_rectangle([tip_x, tip_y, tip_x + 280, tip_y + 52], radius=4, fill=(16, 12, 10, 255), outline=accent + (255,))
        draw.text((tip_x + 10, tip_y + 6), "Ranked Weekly", fill=gold + (255,), font=meta)
        draw.text((tip_x + 10, tip_y + 26), "Coming soon. Moderated weekly battles", fill=(210, 200, 186, 255), font=tiny)
        draw.text((tip_x + 10, tip_y + 38), "for the top spot.", fill=(210, 200, 186, 255), font=tiny)

    return img.convert("RGB")


def draw_toast(draw, x, y, theme_name, win):
    theme = THEME[theme_name]
    accent = theme["accent"] if win else (150, 96, 88)
    gold = theme["gold"]
    w, h = 360, 108
    draw.polygon(chamfer(x, y, w, h, 10), fill=(24, 20, 17), outline=accent)
    mark = "D U E L B O O K"
    mw = draw.textlength(mark, font=font(11))
    draw.text((x + (w - mw) / 2, y + 8), mark, fill=gold, font=font(11))
    if win:
        draw.text((x + 18, y + 30), "Victory!", fill=gold, font=font(22, True))
        draw.text((x + 18, y + 60), "You beat Gunner Ftw. +18 rating (1538)", fill=(220, 210, 194), font=font(14))
        draw.text((x + 18, y + 82), "New rank: #3 on the Level 60 ladder", fill=accent, font=font(12))
    else:
        draw.text((x + 18, y + 30), "Aww, tough one.", fill=(176, 150, 142), font=font(22, True))
        draw.text((x + 18, y + 64), "Gunner Ftw took this one. -16 rating (1484)", fill=(176, 166, 156), font=font(14))


def draw_toasts():
    img = Image.new("RGB", (860, 560), (12, 14, 12))
    draw = ImageDraw.Draw(img)
    draw.text((36, 20), "DuelBook 0.7.5  ·  duel result toasts", fill=(196, 48, 40), font=font(20, True))
    draw_toast(draw, 40, 70, "horde", True)
    draw_toast(draw, 450, 70, "horde", False)
    draw_toast(draw, 40, 220, "alliance", True)
    draw_toast(draw, 450, 220, "alliance", False)
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(ROOT, "docs"), exist_ok=True)
    shots = {
        "ui-0.7.5-horde.png": draw_window("horde", empty=False, hover_locked=True),
        "ui-0.7.5-alliance.png": draw_window("alliance", empty=False, hover_locked=True),
        "ui-0.7.5-empty.png": draw_window("horde", empty=True, hover_locked=False),
        "ui-0.7.5-toasts.png": draw_toasts(),
    }
    for name, image in shots.items():
        image.save(os.path.join(OUT, name))
        image.save(os.path.join(ROOT, "docs", name))
        print(name, image.size)


if __name__ == "__main__":
    main()
