
#!/usr/bin/env python3
"""Mock previews of DuelBook 0.9.2, built from the owner's in-game screenshots and the addon art."""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MEDIA = os.path.join(ROOT, "DuelBook", "Media")
SHOTS = {
    "horde": "/home/box/agent-data/agents/d9e97d19-2545-4e87-83d0-05022a62edf4/attachments/46e6a82a1d652ba0dfff95878b62386f718b1f588106d951ea829eedc6bc79c9.png",
    "alliance": "/home/box/agent-data/agents/d9e97d19-2545-4e87-83d0-05022a62edf4/attachments/c6838a4d0ed0dd4a5012ef50234b0814365e81e3508653d349a5f10338920d4c.png",
}
GOLD = (232, 195, 106)
TEXT = (240, 230, 205)
MUTED = (184, 170, 140)

def font(size, bold=False, serif=False):
    name = "DejaVuSerif-Bold.ttf" if serif else ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf")
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/" + name, size)

def draw_options(base, box, theme):
    l, t, r, b = box
    panel = (28, 8, 7) if theme == "horde" else (9, 14, 28)
    accent = (184, 37, 32) if theme == "horde" else (47, 111, 214)
    card = (48, 28, 22) if theme == "horde" else (22, 32, 58)
    d = ImageDraw.Draw(base)
    d.rectangle([l, t, r, b], fill=panel, outline=GOLD)
    d.text((l + 16, t + 12), "Options", font=font(22, serif=True), fill=GOLD)
    # Back button
    d.rounded_rectangle([r - 78, t + 12, r - 16, t + 36], radius=2, fill=card, outline=GOLD)
    d.text((r - 62, t + 16), "Back", font=font(13), fill=TEXT)
    tabs = ["Window", "Alerts", "Share", "Bugs", "About"]
    x = l + 16
    for i, name in enumerate(tabs):
        fill = accent if i == 0 else card
        d.rectangle([x, t + 48, x + 72, t + 72], fill=fill, outline=GOLD)
        tw = d.textlength(name, font=font(12, bold=i == 0))
        d.text((x + (72 - tw) / 2, t + 53), name, font=font(12, bold=i == 0), fill=(250, 240, 210) if i == 0 else MUTED)
        x += 80
    d.line([l + 16, t + 80, r - 16, t + 80], fill=GOLD, width=1)

    y = t + 96
    def label(text, yy):
        d.text((l + 16, yy), text, font=font(13), fill=TEXT)

    def slider(yy, pct, value):
        x0, x1 = l + 16, l + 236
        d.rectangle([x0, yy + 6, x1, yy + 10], fill=(12, 8, 6))
        d.rectangle([x0, yy + 6, x0 + int((x1 - x0) * pct), yy + 10], fill=accent)
        tx = x0 + int((x1 - x0) * pct)
        d.rectangle([tx - 6, yy, tx + 6, yy + 16], fill=GOLD)
        d.rectangle([tx - 4, yy + 2, tx + 4, yy + 14], fill=accent)
        d.text((x1 + 12, yy), value, font=font(12), fill=GOLD)

    def check(yy, text, on=True):
        d.rectangle([l + 16, yy, l + 32, yy + 16], outline=GOLD, width=1)
        if on:
            d.rectangle([l + 19, yy + 3, l + 29, yy + 13], fill=accent)
        d.text((l + 40, yy - 1), text, font=font(13), fill=TEXT)

    def button(x, yy, w, text, active=False):
        d.rectangle([x, yy, x + w, yy + 24], fill=accent if active else card, outline=GOLD)
        tw = d.textlength(text, font=font(12))
        d.text((x + (w - tw) / 2, yy + 4), text, font=font(12), fill=(250, 240, 210) if active else TEXT)

    label("Window scale", y)
    slider(y + 24, 0.63, "1.08")
    label("Background opacity", y + 64)
    slider(y + 88, 0.97, "0.98")
    check(y + 128, "Lock window position", False)
    button(l + 16, y + 160, 184, "Reset window position")
    check(y + 200, "Show minimap button", True)
    check(y + 232, "Shoulder armor", True)
    label("Faction theme", y + 268)
    names = ["auto", "horde", "alliance", "neutral"]
    for i, name in enumerate(names):
        button(l + 16 + i * 88, y + 292, 80, name, active=(name == theme))
    d.text((l + 16, y + 328), "Theme: " + theme + " (" + theme + ")", font=font(12), fill=MUTED)
    button(l + 16, y + 360, 184, "Reset toast position")

def main():
    emblem = Image.open(os.path.join(MEDIA, "Horde-Emblem.tga")).convert("RGBA")
    for theme, shot in SHOTS.items():
        im = Image.open(shot).convert("RGBA")
        box = (768, 138, 1179, 735) if theme == "horde" else (736, 82, 1146, 676)
        print(theme, "options", box)
        # Dock options flush against the main window by shifting it left.
        l, t, r, b = box
        # main window right edge is just left of the gap
        main_right = 752 if theme == "horde" else 724
        print(theme, "main right", main_right)
        if theme == "horde":
            em = emblem.resize((78, 78), Image.LANCZOS)
            im.alpha_composite(em, (474 - 39, 142 - 39))
            # 4x close-up of the emblem inside the shield, in the in-game mock.
            zoom = im.crop((474 - 64, 142 - 64, 474 + 64, 142 + 64)).resize((512, 512), Image.NEAREST)
            labeled = Image.new("RGB", (512, 548), (16, 14, 12))
            labeled.paste(zoom.convert("RGB"), (0, 36))
            ImageDraw.Draw(labeled).text((14, 8), "MOCK PREVIEW - 0.9.2 Horde emblem, 4x zoom", font=font(16, bold=True), fill=GOLD)
            labeled.save("/workspace/duelbook/ui-0.9.2-horde-emblem-zoom.png")
        # hovered row highlight
        d = ImageDraw.Draw(im, "RGBA")
        # locate a middle row by scanning is hard; use measured rows
        if theme == "horde":
            hover = (214, 414, 704, 438)
        else:
            hover = (198, 356, 668, 384)
        overlay = Image.new("RGBA", im.size, (0, 0, 0, 0))
        od = ImageDraw.Draw(overlay)
        tint = (184, 37, 32, 70) if theme == "horde" else (47, 111, 214, 70)
        od.rectangle(hover, fill=tint)
        im.alpha_composite(overlay)
        draw_options(im, (main_right + 1, t, main_right + 1 + (r - l), b), theme)
        # banner label
        canvas = Image.new("RGB", (im.width, im.height + 46), (16, 14, 12))
        canvas.paste(im.convert("RGB"), (0, 46))
        dd = ImageDraw.Draw(canvas)
        dd.text((24, 10), "MOCK PREVIEW - DuelBook 0.9.2 - " + theme.title() + " - not an in-game screenshot", font=font(22, bold=True), fill=GOLD)
        out = "/workspace/duelbook/ui-0.9.2-" + theme + ".png"
        canvas.save(out)
        print(out)

if __name__ == "__main__":
    main()
