"""Draws the textures of the city's palms (assets/textures/):

- palm_frond.png: one feather-like frond of a date palm, seen flat: a
  rachis down the middle and many narrow leaflets, see-through around them.
- palm_fan.png: the fan of a Washingtonia palm, pleated, with split tips.
- palm_bark.png / palm_bark_nor.png: trunk bark, with the scars of old
  fronds (diamonds for the date palm), and its normal map.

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


def frond():
    # 1024 x 256: the frond runs left (base) to right (tip) along the middle
    W, H = 1024, 256
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rnd = random.Random(3)
    cy = H / 2
    x = 90
    while x < W - 14:
        t = x / W
        reach = (H / 2 - 6) * (0.45 + 0.55 * math.sin(min(1.0, t * 1.15) * math.pi * 0.85)) * (1.0 - 0.35 * t)
        for side in (-1, 1):
            ang = math.radians(rnd.uniform(38, 55))
            length = reach / math.sin(ang) * rnd.uniform(0.85, 1.0)
            x1 = x + math.cos(ang) * length
            y1 = cy + side * math.sin(ang) * length
            width = max(2, int(7 * (1.0 - 0.5 * t)))
            col = green(rnd, 1.0 + 0.15 * (1 - t))
            d.line([(x, cy), (x1, y1)], fill=col, width=width)
            # a lighter midrib on each leaflet
            d.line([(x, cy), (x + (x1 - x) * 0.9, cy + (y1 - cy) * 0.9)], fill=tuple(min(255, c + 30) for c in col[:3]) + (255,), width=1)
        x += rnd.uniform(6.5, 9.5)
    # the rachis
    d.line([(0, cy), (W - 4, cy)], fill=(150, 140, 90, 255), width=9)
    d.line([(0, cy - 2), (W - 4, cy - 2)], fill=(190, 180, 120, 255), width=2)
    # the bare stalk at the base
    d.rectangle([0, cy - 6, 90, cy + 6], fill=(140, 120, 80, 255))
    im.save(os.path.join(OUT, "palm_frond.png"))


def fan():
    # 512 x 256: a pleated half-round fan filling the picture, its stalk
    # entering at the bottom middle
    W, H = 512, 256
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rnd = random.Random(5)
    cx, cy = W / 2, H - 6
    n = 48
    for i in range(n):
        a0 = math.radians(-178 + 176 * i / n)
        a1 = math.radians(-178 + 176 * (i + 1) / n)
        r = rnd.uniform(0.86, 0.98) * (W / 2 - 4)
        col = green(rnd, 1.05 if i % 2 else 0.86)
        ry = (H - 10) / (W / 2 - 4)
        pts = [(cx, cy), (cx + math.cos(a0) * r * 0.6, cy + math.sin(a0) * r * 0.6 * ry), (cx + math.cos((a0 + a1) / 2) * r, cy + math.sin((a0 + a1) / 2) * r * ry),
               (cx + math.cos(a1) * r * 0.6, cy + math.sin(a1) * r * 0.6 * ry)]
        d.polygon(pts, fill=col)
        tip = (cx + math.cos((a0 + a1) / 2) * r * 1.04, cy + math.sin((a0 + a1) / 2) * r * 1.04 * ry + 5)
        d.line([pts[2], tip], fill=col, width=2)
    d.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], fill=(120, 110, 70, 255))
    im.save(os.path.join(OUT, "palm_fan.png"))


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


def foliage():
    # 512 x 512: a clump of small leaves, dense in the middle, ragged at the
    # edges, lighter on top; cards of it crossed make a tree's crown
    W = 512
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rnd = random.Random(11)
    for i in range(2600):
        a = rnd.uniform(0, math.tau)
        r = (W / 2 - 24) * math.sqrt(rnd.random()) * rnd.uniform(0.7, 1.0)
        x = W / 2 + math.cos(a) * r
        y = W / 2 + math.sin(a) * r * 0.9
        top = 1.0 - (y / W)
        base = rnd.choice([(52, 92, 40), (64, 104, 44), (44, 80, 36), (78, 116, 52), (58, 98, 50)])
        k = 0.75 + 0.5 * top + rnd.uniform(-0.1, 0.1)
        col = tuple(max(0, min(255, int(c * k))) for c in base) + (255,)
        ang = rnd.uniform(0, math.pi)
        L = rnd.uniform(7, 13)
        w = L * 0.45
        dx, dy = math.cos(ang), math.sin(ang)
        pts = [(x - dx * L, y - dy * L), (x - dy * w, y + dx * w), (x + dx * L, y + dy * L), (x + dy * w, y - dx * w)]
        d.polygon(pts, fill=col)
    im.save(os.path.join(OUT, "foliage.png"))


if __name__ == "__main__":
    foliage()
    frond()
    fan()
    bark()
    print("palm textures written to", OUT)
