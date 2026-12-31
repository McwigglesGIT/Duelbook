#!/usr/bin/env python3
"""League bracket and history mock previews for DuelBook 0.9.2."""
from PIL import Image, ImageDraw, ImageFont

def font(size, bold=False, serif=False):
    name = "DejaVuSerif-Bold.ttf" if serif else ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf")
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)

GOLD = (232, 195, 106)
TEXT = (240, 230, 205)
MUTED = (150, 140, 120)
DIM = (115, 108, 98)
LINE = (120, 96, 52)

def crop_main(path, theme):
    im = Image.open(path).convert("RGB")
    if theme == "horde":
        return im.crop((176, 36, 758, 852))
    return im.crop((150, 36, 724, 800))

def button(d, box, text, fill, outline=GOLD, color=TEXT):
    d.rectangle(box, fill=fill, outline=outline)
    x0, y0, x1, y1 = box
    tw = d.textlength(text, font=font(12))
    d.text((x0 + (x1 - x0 - tw) / 2, y0 + 4), text, font=font(12), fill=color)

def check(d, x, y, color):
    d.line([(x, y + 6), (x + 4, y + 10), (x + 11, y + 1)], fill=color, width=2)

def paint_chrome(im, theme, subtitle):
    d = ImageDraw.Draw(im)
    bg = (28, 10, 8) if theme == "horde" else (10, 16, 34)
    accent = (196, 48, 38) if theme == "horde" else (64, 132, 230)
    card = (46, 24, 18) if theme == "horde" else (18, 28, 54)
    # content area under the title, above the tabs
    top = 268 if theme == "horde" else 236
    bottom = im.size[1] - (150 if theme == "horde" else 140)
    left = 42
    right = im.size[0] - 42
    d.rectangle([left, top, right, bottom], fill=bg)
    # header
    d.text((left + 4, top + 6), "Leagues", font=font(18, serif=True), fill=GOLD)
    d.text((left + 4, top + 30), subtitle, font=font(12), fill=MUTED)
    return d, left, top, right, bottom, accent, card, bg

def bracket(theme, src, dest):
    im = crop_main(src, theme)
    d, left, top, right, bottom, accent, card, bg = paint_chrome(im, theme, "Round 2 of 3, 2 matches left  ·  8 players  ·  Creator")
    button(d, [left + 4, top + 52, left + 72, top + 74], "< Back", card)
    d.text((left + 82, top + 55), "Friday Night Cup", font=font(14, serif=True), fill=GOLD)
    button(d, [right - 96, top + 52, right - 4, top + 74], "Export CSV", card)

    nav_y = top + 86
    button(d, [left + 4, nav_y, left + 64, nav_y + 22], "< Prev", card)
    d.text((left + 74, nav_y + 4), "Quarterfinals", font=font(12), fill=MUTED)
    button(d, [left + 176, nav_y, left + 236, nav_y + 22], "Next >", card)
    button(d, [right - 250, nav_y, right - 136, nav_y + 22], "Match history", card)
    button(d, [right - 128, nav_y, right - 78, nav_y + 22], "Up", card)
    button(d, [right - 72, nav_y, right - 4, nav_y + 22], "Down", card)

    col_w = 220
    gap = 28
    c1 = left + 4
    c2 = c1 + col_w + gap
    y0 = nav_y + 40
    d.text((c1, y0), "Quarterfinals", font=font(12, bold=True), fill=GOLD)
    d.text((c2, y0), "Semifinals", font=font(12, bold=True), fill=GOLD)

    matches = [
        ("Arthorius", "Thalenor", "win1", None),
        ("Saelindra", "Gromthar", "win1", None),
        ("Verylongcharactername", "Lilnoot Noot", "pending", None),
        ("Mnm Ftw", "BYE", "bye", None),
    ]
    card_h = 44 if theme == "horde" else 42
    step = 50 if theme == "horde" else 48
    centers = []
    for i, (p1, p2, state, _) in enumerate(matches):
        y = y0 + 22 + i * step
        d.rectangle([c1, y, c1 + col_w, y + card_h], fill=card, outline=(90, 70, 42))
        if state == "win1":
            d.text((c1 + 8, y + 6), p1, font=font(12, bold=True), fill=accent)
            check(d, c1 + 12 + d.textlength(p1, font=font(12, bold=True)), y + 8, accent)
            d.text((c1 + 8, y + 28), p2, font=font(12), fill=DIM)
            button(d, [c1 + col_w - 54, y + 16, c1 + col_w - 6, y + 40], "Reset", bg)
        elif state == "pending":
            shown = p1 if len(p1) < 18 else p1[:16] + "..."
            d.text((c1 + 8, y + 6), shown, font=font(12), fill=TEXT)
            d.text((c1 + 8, y + 28), p2, font=font(12), fill=TEXT)
            d.text((c1 + col_w - 62, y + 6), "Pending", font=font(11), fill=GOLD)
        else:
            d.text((c1 + 8, y + 6), p1, font=font(12), fill=(160, 150, 132))
            d.text((c1 + 8, y + 28), p2, font=font(12), fill=(160, 150, 132))
            d.text((c1 + col_w - 36, y + 6), "Bye", font=font(11), fill=(160, 150, 132))
        centers.append(y + card_h / 2)

    right_matches = [("Arthorius", "Saelindra", "pending"), ("TBD", "Mnm Ftw", "pending")]
    right_centers = []
    for i, (p1, p2, state) in enumerate(right_matches):
        cy = (centers[i * 2] + centers[i * 2 + 1]) / 2
        y = cy - card_h / 2
        d.rectangle([c2, y, c2 + col_w, y + card_h], fill=card, outline=(90, 70, 42))
        d.text((c2 + 8, y + 6), p1, font=font(12), fill=TEXT if p1 != "TBD" else MUTED)
        d.text((c2 + 8, y + 28), p2, font=font(12), fill=TEXT)
        d.text((c2 + col_w - 62, y + 6), "Pending", font=font(11), fill=GOLD)
        right_centers.append(cy)
        # connectors
        y_a = centers[i * 2]
        y_b = centers[i * 2 + 1]
        x_from = c1 + col_w
        x_mid = c1 + col_w + gap / 2
        d.line([(x_from, y_a), (x_mid, y_a)], fill=LINE, width=1)
        d.line([(x_from, y_b), (x_mid, y_b)], fill=LINE, width=1)
        d.line([(x_mid, y_a), (x_mid, y_b)], fill=LINE, width=1)
        d.line([(x_mid, cy), (c2, cy)], fill=LINE, width=1)

    button(d, [left + 4, bottom - 26, left + 68, bottom - 4], "Sync", card)
    button(d, [left + 76, bottom - 30, left + 190, bottom - 6], "Cancel League", card)
    button(d, [right - 78, bottom - 26, right - 4, bottom - 4], "Delete", card)
    im.save(dest)
    print(dest, im.size)

def history(theme, src, dest):
    im = crop_main(src, theme)
    d, left, top, right, bottom, accent, card, bg = paint_chrome(im, theme, "Champion: Arthorius  ·  8 players  ·  Creator")
    button(d, [left + 4, top + 52, left + 72, top + 74], "< Back", card)
    d.text((left + 82, top + 55), "Friday Night Cup", font=font(14, serif=True), fill=GOLD)
    button(d, [right - 96, top + 52, right - 4, top + 74], "Export CSV", card)
    button(d, [left + 4, top + 86, left + 92, top + 108], "< Bracket", card)
    button(d, [left + 100, top + 86, left + 214, top + 108], "All rounds", card)
    d.text((left + 224, top + 90), "Every decided match", font=font(12), fill=MUTED)

    rows = [
        ("Quarterfinals  ·  Arthorius vs Thalenor  ·  Winner: Arthorius", "Knockout  ·  2026-12-30 20:14:02  ·  Own capture (Tanaris)  ·  Decided", False),
        ("Quarterfinals  ·  Saelindra vs Gromthar  ·  Winner: Saelindra", "Fled  ·  2026-12-30 20:18:41  ·  Report by Saelindra  ·  Decided", False),
        ("Quarterfinals  ·  Lilnoot Noot vs Mnm Ftw  ·  Winner: Lilnoot Noot", "Knockout  ·  2026-12-30 20:22:10  ·  Own capture (Tanaris)  ·  Reset", True),
        ("Quarterfinals  ·  Lilnoot Noot vs Mnm Ftw  ·  Winner: Mnm Ftw", "Fled  ·  2026-12-30 20:31:55  ·  Report by Mnm Ftw  ·  Decided", False),
        ("Semifinals  ·  Arthorius vs Saelindra  ·  Winner: Arthorius", "Knockout  ·  2026-12-30 20:40:18  ·  Own capture (Tanaris)  ·  Decided", False),
    ]
    y = top + 120
    for a, b, reset in rows:
        d.rectangle([left + 4, y, right - 4, y + 40], fill=card, outline=(90, 70, 42))
        d.text((left + 12, y + 6), a, font=font(12), fill=TEXT)
        d.text((left + 12, y + 26), b, font=font(11), fill=(190, 140, 90) if reset else MUTED)
        y += 44
    button(d, [left + 4, bottom - 26, left + 68, bottom - 4], "Sync", card)
    button(d, [right - 78, bottom - 26, right - 4, bottom - 4], "Delete", card)
    im.save(dest)
    print(dest, im.size)

bracket("horde", "/workspace/duelbook/ui-0.9.2-horde.png", "/workspace/duelbook/ui-0.9.2-leagues-bracket-horde.png")
history("horde", "/workspace/duelbook/ui-0.9.2-horde.png", "/workspace/duelbook/ui-0.9.2-leagues-history-horde.png")
bracket("alliance", "/workspace/duelbook/ui-0.9.2-alliance.png", "/workspace/duelbook/ui-0.9.2-leagues-bracket-alliance.png")
