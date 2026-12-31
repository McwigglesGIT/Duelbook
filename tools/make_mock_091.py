#!/usr/bin/env python3
"""Mock preview of the DuelBook 0.9.1 Horde ladder header."""
import os
from PIL import Image, ImageDraw
import make_mock_077 as m

SCALE = 2

def panel(past=False):
    im = m.draw_window("horde", empty=True).convert("RGBA")
    ox, oy = 70, 70
    # Redraw at double size for a readable preview.
    im = im.resize((im.width * SCALE, im.height * SCALE), Image.LANCZOS)
    d = ImageDraw.Draw(im)

    def box(x, y, w, h):
        return [(ox+x)*SCALE, (oy+y)*SCALE, (ox+x+w)*SCALE, (oy+y+h)*SCALE]

    def text(x, y, value, size=12, fill=(236, 220, 180), serif=False, bold=False, right=False):
        f = m.font(size*SCALE, serif=serif, bold=bold)
        tw = d.textlength(value, font=f) / SCALE
        if right:
            x -= tw
        d.text(((ox+x)*SCALE, (oy+y)*SCALE), value, font=f, fill=fill)

    # Clear the old header and body, keeping the ornate side edges.
    d.rectangle(box(30, 138, 500, 470), fill=m.PANEL["horde"] + (255,))
    d.rectangle(box(18, 560, 524, 44), fill=m.PANEL["horde"] + (255,))

    text(36, 144, "Public Ladder", 15, serif=True, bold=True)
    text(510, 145, "Level 50-59 (you)", 12, fill=(220, 180, 90), right=True)
    chev = m.load("Chevron.tga").resize((24, 24), Image.LANCZOS)
    im.alpha_composite(chev, ((ox+512)*SCALE, (oy+145)*SCALE))

    text(36, 172, "Season 1  ·  0 duelists  ·  0 duels today  ·  ratings reset at release", 10, fill=(178, 163, 138))
    pts = [(386,168),(522,168),(524,170),(524,184),(522,186),(386,186),(384,184),(384,170)]
    pts = [(388,168),(520,168),(524,172),(524,182),(520,186),(388,186),(384,182),(384,172)]
    d.polygon([((ox+x)*SCALE,(oy+y)*SCALE) for x,y in pts], fill=(32,27,21), outline=m.GOLD)
    label = "Back to Ladder" if past else "Past Seasons"
    f = m.font(11*SCALE)
    tw = d.textlength(label, font=f)/SCALE
    text(454-tw/2, 171, label, 11, fill=m.GOLD)

    if past:
        text(38, 200, "Past Seasons Top 3  ·  50-59", 13, fill=m.GOLD, serif=True)
        text(40, 232, "No past seasons archived yet.", 12, fill=(178,163,138))
    else:
        text(138, 390, "No duels in this bracket yet. Challenge someone!", 12, fill=(200,190,170))

    tabs = ["Ladder", "Ranked", "Leagues", "Recent", "Notifications"]
    twid = (560-44)//5
    for i, name in enumerate(tabs):
        x = 22+i*twid
        if i == 0:
            d.rectangle(box(x,568,twid-1,34), fill=m.ACCENT["horde"], outline=m.GOLD)
        f = m.font(11*SCALE, bold=(i==0))
        ww = d.textlength(name,font=f)/SCALE
        text(x+(twid-ww)/2,578,name,11,fill=m.GOLD if i==0 else ((120,116,108) if i==1 else (190,180,160)),bold=(i==0))

    crop = im.crop((0, 0, im.width, (oy+640+20)*SCALE))
    out = Image.new("RGB", (crop.width, crop.height+60), (16,14,12))
    out.paste(crop.convert("RGB"),(0,60))
    dd=ImageDraw.Draw(out)
    caption="MOCK PREVIEW — 0.9.1 — " + ("Past Seasons view" if past else "Public Ladder")
    dd.text((40,14),caption,font=m.font(26,bold=True),fill=m.GOLD)
    return out

def main():
    a,b=panel(False),panel(True)
    out=Image.new("RGB",(a.width+b.width,a.height),(16,14,12))
    out.paste(a,(0,0)); out.paste(b,(a.width,0))
    path="/workspace/duelbook/ui-0.9.1-ladder-header-horde.png"
    out.save(path)
    out.save(os.path.join(m.ROOT,"docs",os.path.basename(path)))
    print(path,out.size)

if __name__=="__main__":
    main()
