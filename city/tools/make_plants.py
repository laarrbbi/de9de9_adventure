"""Draws the bark of the city's palms (assets/textures/):

- palm_bark.png / palm_bark_nor.png: trunk bark, with the scars of old
  fronds (diamonds for the date palm), and its normal map.

The leaves (palm_frond, palm_fan, foliage) are modelled and baked in
Blender: see tools/blender/foliage.py.

    python3 city/tools/make_plants.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "textures")


def green(rnd, light=1.0):
    base = rnd.choice([(74, 112, 52), (86, 124, 58), (66, 104, 50), (98, 130, 62), (80, 118, 66)])
    k = light * rnd.uniform(0.85, 1.1)
    return tuple(max(0, min(255, int(c * k))) for c in base) + (255,)


def bark():
    # 256 x 512, wraps round the trunk: rows of diamond scars
    W, H = 256, 512
    col = Image.new("RGB", (W, H), (120, 98, 72))
    hgt = Image.new("L", (W, H), 100)
    d, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)
    rnd = random.Random(9)
    step_x, step_y = 32, 40
    for row in range(-1, H // step_y + 2):
        off = (row % 2) * step_x / 2
        for k in range(-1, W // step_x + 2):
            x = k * step_x + off
            y = row * step_y
            pts = [(x, y - step_y * 0.55), (x + step_x * 0.5, y), (x, y + step_y * 0.55), (x - step_x * 0.5, y)]
            shade = rnd.randint(-16, 16)
            d.polygon(pts, fill=(128 + shade, 104 + shade, 76 + shade), outline=(70, 56, 42))
            dh.polygon(pts, fill=170 + shade, outline=40)
            d.line([(x - step_x * 0.42, y + 3), (x + step_x * 0.42, y + 3)], fill=(84, 66, 48), width=2)
    px = col.load()
    for y in range(H):
        for x in range(W):
            n = rnd.randint(-8, 8)
            r, g, b = px[x, y]
            px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    col.filter(ImageFilter.GaussianBlur(0.7)).save(os.path.join(OUT, "palm_bark.png"))
    hm = hgt.filter(ImageFilter.GaussianBlur(1.5))
    w, h = hm.size
    hp = hm.load()
    nm = Image.new("RGB", (w, h))
    npx = nm.load()
    for y in range(h):
        for x in range(w):
            dx = (hp[(x + 1) % w, y] - hp[(x - 1) % w, y]) / 255.0 * 4.0
            dy = (hp[x, (y + 1) % h] - hp[x, (y - 1) % h]) / 255.0 * 4.0
            l = math.sqrt(dx * dx + dy * dy + 1.0)
            npx[x, y] = (int((-dx / l * 0.5 + 0.5) * 255), int((dy / l * 0.5 + 0.5) * 255), int((1.0 / l * 0.5 + 0.5) * 255))
    nm.save(os.path.join(OUT, "palm_bark_nor.png"))


if __name__ == "__main__":
    bark()
    print("palm bark written to", OUT)
