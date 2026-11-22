"""Draws the small textures the realistic buildings use (assets/textures/):

- signs.png / signs_night.png: 16 shop signs (French and Arabic), 4 x 4,
  each 512 x 128; the night one is what glows after dark.
- shutter.png / shutter_nor.png: one leaf of a louvered shutter (persienne),
  white so each city can paint it its own colour; with its normal map.
- ironwork.png: a wrought-iron balcony railing, 2 m by 1 m, see-through.
- ac.png: the front of an air conditioner's outdoor unit.
- awning.png: striped canvas, white and grey, tinted in the game.
- door.png: a wooden double door with a fanlight.

    python3 city/tools/make_details.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "textures")
SRC_LOGO = os.path.join(ROOT, "..", "..", "de9de9-games", "www", "assets", "de9de9-logo.png")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_COND = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"

SIGNS = [
    ("CAFÉ", "مقهى", (150, 36, 40)), ("PÂTISSERIE", "حلويات", (196, 96, 132)),
    ("De9De9", "دقدق", (231, 70, 78)), ("BOULANGERIE", "مخبزة", (176, 118, 44)),
    ("PHARMACIE", "صيدلية", (30, 128, 70)), ("TAXIPHONE", "هاتف", (40, 80, 150)),
    ("ALIMENTATION GÉNÉRALE", "مواد غذائية", (36, 104, 96)), ("PIZZERIA", "بيتزا", (196, 80, 30)),
    ("COIFFURE", "حلاق", (40, 40, 44)), ("BOUCHERIE", "جزارة", (150, 30, 30)),
    ("LIBRAIRIE", "مكتبة", (60, 70, 120)), ("FAST FOOD", "أكل سريع", (220, 160, 30)),
    ("QUINCAILLERIE", "خردوات", (90, 96, 100)), ("OPTIQUE", "نظارات", (20, 110, 150)),
    ("CYBER", "مقهى انترنت", (60, 40, 110)), ("CRÈMERIE", "ألبان", (70, 140, 190)),
]


def font(size, cond=False):
    return ImageFont.truetype(FONT_COND if cond and os.path.exists(FONT_COND) else FONT, size)


def fit(d, text, room, start, cond=False, **kw):
    size = start
    while size > 12 and d.textlength(text, font=font(size, cond), **kw) > room:
        size -= 1
    return font(size, cond)


def signs():
    W, H = 512, 128
    im = Image.new("RGB", (W * 4, H * 4), (30, 30, 30))
    night = Image.new("RGB", (W * 4, H * 4), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    logo = Image.open(SRC_LOGO).convert("RGB").resize((112, 100)) if os.path.exists(SRC_LOGO) else None
    for i, (fr, ar, color) in enumerate(SIGNS):
        x0, y0 = (i % 4) * W, (i // 4) * H
        # the panel, a little lighter at the top, with a thin pale frame
        for y in range(H):
            k = 1.12 - 0.24 * y / H
            c = tuple(min(255, int(v * k)) for v in color)
            d.line([(x0, y0 + y), (x0 + W, y0 + y)], fill=c)
        d.rectangle([x0 + 3, y0 + 3, x0 + W - 4, y0 + H - 4], outline=(236, 232, 222), width=4)
        n.rectangle([x0 + 8, y0 + 8, x0 + W - 9, y0 + H - 9], fill=tuple(int(v * 0.45) for v in color))
        left = x0 + 18
        if fr == "De9De9" and logo is not None:
            im.paste(logo, (x0 + 12, y0 + 14))
            night.paste(logo.point(lambda v: int(v * 0.8)), (x0 + 12, y0 + 14))
            left = x0 + 132
        mid = x0 + W * 0.58
        f = fit(d, fr, mid - left - 10, 44, cond=True)
        for dd, fill in ((d, (255, 255, 250)), (n, (255, 244, 220))):
            dd.text(((left + mid) / 2, y0 + H / 2), fr, fill=fill, font=f, anchor="mm")
        fa = fit(d, ar, x0 + W - mid - 22, 48, direction="rtl", language="ar")
        for dd, fill in ((d, (255, 255, 250)), (n, (255, 244, 220))):
            dd.text(((mid + x0 + W - 12) / 2, y0 + H / 2 + 2), ar, fill=fill, font=fa, anchor="mm", direction="rtl", language="ar")
        d.line([(mid, y0 + 22), (mid, y0 + H - 22)], fill=(236, 232, 222), width=3)
    im.save(os.path.join(OUT, "signs.png"), optimize=True)
    night.filter(ImageFilter.GaussianBlur(1.2)).save(os.path.join(OUT, "signs_night.png"), optimize=True)


def normal_from_height(hm, strength=3.0):
    w, h = hm.size
    px = hm.load()
    out = Image.new("RGB", (w, h))
    po = out.load()
    for y in range(h):
        for x in range(w):
            dx = (px[(x + 1) % w, y] - px[(x - 1) % w, y]) / 255.0 * strength
            dy = (px[x, (y + 1) % h] - px[x, (y - 1) % h]) / 255.0 * strength
            nx, ny, nz = -dx, dy, 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            po[x, y] = (int((nx / ln * 0.5 + 0.5) * 255), int((ny / ln * 0.5 + 0.5) * 255), int((nz / ln * 0.5 + 0.5) * 255))
    return out


def shutter():
    # one leaf: a frame around angled slats, each lit at its top edge
    W, H = 128, 256
    col = Image.new("L", (W, H), 210)
    hgt = Image.new("L", (W, H), 128)
    d, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)
    rnd = random.Random(4)
    frame = 10
    slat = 9
    for y in range(frame, H - frame, slat):
        for k in range(slat):
            t = k / slat
            d.line([(frame, y + k), (W - frame, y + k)], fill=int(235 - 95 * t))
            dh.line([(frame, y + k), (W - frame, y + k)], fill=int(200 - 150 * t))
    d.rectangle([0, 0, W - 1, H - 1], outline=226, width=frame)
    dh.rectangle([0, 0, W - 1, H - 1], outline=230, width=frame)
    d.line([(frame, H // 2), (W - frame, H // 2)], fill=226, width=8)
    dh.line([(frame, H // 2), (W - frame, H // 2)], fill=230, width=8)
    # a little wear
    px = col.load()
    for y in range(H):
        for x in range(W):
            px[x, y] = max(0, min(255, px[x, y] + rnd.randint(-6, 6)))
    col.convert("RGB").save(os.path.join(OUT, "shutter.png"))
    normal_from_height(hgt.filter(ImageFilter.GaussianBlur(0.8)), 4.0).save(os.path.join(OUT, "shutter_nor.png"))


def ironwork():
    # 2 m wide, 1 m high: rails top and bottom, bars, and a band of rings
    W, H = 512, 256
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    iron = (38, 40, 42, 255)
    d.rectangle([0, 0, W, 12], fill=iron)
    d.rectangle([0, H - 14, W, H], fill=iron)
    d.rectangle([0, 52, W, 58], fill=iron)
    d.rectangle([0, H - 60, W, H - 55], fill=iron)
    step = 32
    for x in range(0, W, step):
        d.rectangle([x + step // 2 - 3, 12, x + step // 2 + 3, H - 14], fill=iron)
        # rings between the upper rails and C-scrolls at the bottom
        d.ellipse([x + 2, 16, x + step - 2, 50], outline=iron, width=5)
        d.arc([x + 4, H - 54, x + step - 4, H - 18], 200, 340, fill=iron, width=5)
        d.arc([x + 4, H - 54, x + step - 4, H - 18], 20, 160, fill=iron, width=5)
    im.save(os.path.join(OUT, "ironwork.png"))


def ac():
    W, H = 128, 96
    im = Image.new("RGB", (W, H), (214, 214, 208))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W - 1, H - 1], outline=(170, 170, 166), width=3)
    cx, cy, r = 46, 48, 36
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(60, 62, 64))
    for k in range(4, r, 6):
        d.ellipse([cx - k, cy - k, cx + k, cy + k], outline=(120, 122, 124), width=1)
    for a in range(0, 360, 45):
        d.line([(cx, cy), (cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a)))], fill=(120, 122, 124), width=1)
    for y in range(14, H - 14, 6):
        d.line([(92, y), (W - 10, y)], fill=(160, 160, 156), width=2)
    im.save(os.path.join(OUT, "ac.png"))


def awning():
    W, H = 128, 128
    im = Image.new("RGB", (W, H), (250, 250, 248))
    d = ImageDraw.Draw(im)
    for x in range(0, W, 32):
        d.rectangle([x, 0, x + 15, H], fill=(150, 150, 150))
    for y in range(H - 20, H, 1):
        pass
    im.filter(ImageFilter.GaussianBlur(0.5)).save(os.path.join(OUT, "awning.png"))


def door():
    W, H = 256, 512
    im = Image.new("RGB", (W, H), (92, 58, 34))
    d = ImageDraw.Draw(im)
    rnd = random.Random(7)
    for x in range(W):
        v = rnd.randint(-10, 10)
        d.line([(x, 0), (x, H)], fill=(92 + v, 58 + v, 34 + v // 2))
    # fanlight
    d.rectangle([12, 12, W - 12, 120], fill=(40, 50, 58))
    for x in range(12, W - 12, 34):
        d.line([(x, 12), (x, 120)], fill=(70, 46, 28), width=5)
    d.rectangle([0, 120, W, 132], fill=(70, 44, 26))
    d.line([(W // 2, 132), (W // 2, H)], fill=(50, 32, 18), width=4)
    for side in (0, 1):
        x0 = 18 + side * (W // 2)
        for y0, y1 in ((150, 300), (318, 490)):
            d.rectangle([x0, y0, x0 + W // 2 - 36, y1], outline=(64, 40, 22), width=6)
            d.rectangle([x0 + 10, y0 + 10, x0 + W // 2 - 46, y1 - 10], outline=(112, 74, 44), width=3)
    d.ellipse([W // 2 - 22, 300, W // 2 - 10, 312], fill=(200, 170, 90))
    d.ellipse([W // 2 + 10, 300, W // 2 + 22, 312], fill=(200, 170, 90))
    im.save(os.path.join(OUT, "door.png"))


if __name__ == "__main__":
    signs()
    shutter()
    ironwork()
    ac()
    awning()
    door()
    print("details written to", OUT)
