"""Draws the textures the monuments use (assets/textures/):

- flag_dz.png: the Algerian flag (green and white halves, red crescent and star).
- mon_zellige.png: a band of zellige tiles (stars in blue, green and ochre), repeating.
- mon_lattice.png / mon_lattice_night.png: a moucharabieh lattice over glass
  (Djamaa El Djazair's minaret and its lantern), repeating; lit from inside at night.
- mon_carve.png: carved plaster (interlaced stars), pale, repeating; tinted in the game.
- mon_marble.png: white marble slabs with grey veins, repeating.
- mon_clock.png / mon_clock_night.png: a station clock.
- mon_container.png: the ribbed side of a shipping container, white (tinted in the game).
- casbah_door.png: an old studded door of the Casbah in its arched frame.
- record_shop.png / record_shop_night.png: the corner record shop, an atlas:
  the big yellow sign "RAÏ RECORDS / أسطوانات الراي" (an invented name), the
  fascia, closed roller shutters with posters, a hanging side sign.

    python3 city/tools/make_monuments.py
    python3 city/tools/import_settings.py
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "textures")
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
COND = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
BLACK = "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf"
AR = {"direction": "rtl", "language": "ar"}


def font(size, path=BOLD):
    return ImageFont.truetype(path if os.path.exists(path) else BOLD, size)


def fit(d, text, room, start, path=BOLD, **kw):
    size = start
    while size > 10 and d.textlength(text, font=font(size, path), **kw) > room:
        size -= 1
    return font(size, path)


def save(im, name):
    im.save(os.path.join(OUT, name), optimize=True)
    print(name, im.size)


def star_points(cx, cy, r_out, r_in, n=5, turn=-90.0):
    pts = []
    for i in range(n * 2):
        a = math.radians(turn + i * 180.0 / n)
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def flag():
    s = 4
    w, h = 384 * s, 256 * s
    im = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w // 2, h], fill=(0, 98, 51))
    red = (210, 16, 52)
    cx, cy, r = w / 2, h / 2, h * 0.25
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=red)
    # the crescent: the red disc with a smaller disc cut out, towards the fly
    r2 = r * 0.8
    off = r * 0.25
    half = Image.new("L", (w, h), 0)
    hd = ImageDraw.Draw(half)
    hd.ellipse([cx + off - r2, cy - r2, cx + off + r2, cy + r2], fill=255)
    base = Image.new("RGB", (w, h), (255, 255, 255))
    ImageDraw.Draw(base).rectangle([0, 0, w // 2, h], fill=(0, 98, 51))
    im.paste(base, (0, 0), half)
    d = ImageDraw.Draw(im)
    d.polygon(star_points(cx + r * 0.42, cy, r * 0.5, r * 0.19, 5, 0.0), fill=red)
    save(im.resize((384, 256), Image.LANCZOS), "flag_dz.png")


def zellige():
    s = 4
    n = 256 * s
    im = Image.new("RGB", (n, n), (238, 232, 214))
    d = ImageDraw.Draw(im)
    blue, green, ochre, dark, white = (28, 84, 150), (22, 120, 96), (206, 150, 52), (26, 44, 78), (240, 236, 222)
    cell = n // 2
    for iy in range(-1, 3):
        for ix in range(-1, 3):
            cx, cy = ix * cell + cell / 2, iy * cell + cell / 2
            d.rectangle([cx - cell / 2, cy - cell / 2, cx + cell / 2, cy + cell / 2], fill=blue if (ix + iy) % 2 == 0 else green)
            # an eight-pointed star: two squares turned, then a smaller star
            for turn in (0, 45):
                pts = [(cx + cell * 0.46 * math.cos(math.radians(turn + k * 90)), cy + cell * 0.46 * math.sin(math.radians(turn + k * 90))) for k in range(4)]
                d.polygon(pts, fill=white)
            d.polygon(star_points(cx, cy, cell * 0.36, cell * 0.2, 8, 0), fill=ochre)
            d.polygon(star_points(cx, cy, cell * 0.2, cell * 0.11, 8, 22.5), fill=dark)
            d.ellipse([cx - cell * 0.05, cy - cell * 0.05, cx + cell * 0.05, cy + cell * 0.05], fill=white)
    for iy in range(0, 3):
        for ix in range(0, 3):
            cx, cy = ix * cell, iy * cell
            d.polygon(star_points(cx, cy, cell * 0.17, cell * 0.09, 4, 0), fill=dark)
            d.polygon(star_points(cx, cy, cell * 0.1, cell * 0.05, 4, 45), fill=ochre)
    for k in range(0, n + 1, cell // 4):
        d.line([(k, 0), (k, n)], fill=(214, 206, 186), width=s)
        d.line([(0, k), (n, k)], fill=(214, 206, 186), width=s)
    save(im.resize((256, 256), Image.LANCZOS), "mon_zellige.png")


def lattice_mask(n, s):
    """White where the lattice's bars are."""
    m = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(m)
    cell = n // 4
    wd = int(5.5 * s)
    for iy in range(-1, 5):
        for ix in range(-1, 5):
            cx, cy = ix * cell + cell / 2, iy * cell + cell / 2
            for turn in (0, 45):
                pts = [(cx + cell * 0.62 * math.cos(math.radians(turn + k * 90)), cy + cell * 0.62 * math.sin(math.radians(turn + k * 90))) for k in range(4)]
                d.line(pts + [pts[0]], fill=255, width=wd, joint="curve")
            d.ellipse([cx - cell * 0.16, cy - cell * 0.16, cx + cell * 0.16, cy + cell * 0.16], outline=255, width=wd)
    return m


def lattice():
    s = 4
    n = 256 * s
    mask = lattice_mask(n, s)
    glass = Image.new("RGB", (n, n), (34, 62, 66))
    gd = ImageDraw.Draw(glass)
    for y in range(n):
        k = 0.8 + 0.4 * (y % (n // 2)) / (n // 2)
        gd.line([(0, y), (n, y)], fill=(int(30 * k), int(58 * k), int(64 * k)))
    bars = Image.new("RGB", (n, n), (226, 214, 188))
    shade = mask.filter(ImageFilter.GaussianBlur(s * 2)).point(lambda v: int(v * 0.45))
    dark = Image.new("RGB", (n, n), (10, 20, 22))
    glass = Image.composite(dark, glass, ImageChops.offset(shade, s * 3, s * 3))
    im = Image.composite(bars, glass, mask)
    save(im.resize((256, 256), Image.LANCZOS), "mon_lattice.png")
    lit = Image.new("RGB", (n, n), (255, 214, 150))
    night = Image.composite(Image.new("RGB", (n, n), (40, 30, 18)), lit, mask)
    save(night.resize((256, 256), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6)), "mon_lattice_night.png")


def carve():
    s = 4
    n = 256 * s
    height = Image.new("L", (n, n), 96)
    d = ImageDraw.Draw(height)
    cell = n // 2
    wd = 5 * s
    for iy in range(-1, 3):
        for ix in range(-1, 3):
            cx, cy = ix * cell + cell / 2, iy * cell + cell / 2
            for turn in (0, 45):
                pts = [(cx + cell * 0.6 * math.cos(math.radians(turn + k * 90)), cy + cell * 0.6 * math.sin(math.radians(turn + k * 90))) for k in range(4)]
                d.line(pts + [pts[0]], fill=220, width=wd, joint="curve")
            d.polygon(star_points(cx, cy, cell * 0.26, cell * 0.13, 8, 0), outline=220, width=wd)
            d.ellipse([cx - cell * 0.07, cy - cell * 0.07, cx + cell * 0.07, cy + cell * 0.07], fill=220)
            for k in range(4):
                a = math.radians(45 + k * 90)
                px, py = cx + cell * 0.5 * math.cos(a) * 1.41, cy + cell * 0.5 * math.sin(a) * 1.41
                d.ellipse([px - cell * 0.1, py - cell * 0.1, px + cell * 0.1, py + cell * 0.1], outline=220, width=wd)
    height = height.filter(ImageFilter.GaussianBlur(s * 1.2))
    # light from the top left: the difference with a shifted copy
    a = ImageChops.offset(height, -2 * s, -2 * s)
    b = ImageChops.offset(height, 2 * s, 2 * s)
    relief = ImageChops.add(ImageChops.subtract(a, b, 1.0, 0), Image.new("L", (n, n), 0)).point(lambda v: v)
    light = ImageChops.subtract(a, b, 2.0, 128)
    base = Image.merge("RGB", [height.point(lambda v, k=k: int(k[0] + (v - 96) * k[1])) for k in ((206, 0.2), (198, 0.2), (180, 0.2))])
    out = Image.new("RGB", (n, n))
    lp = light.load()
    bp = base.load()
    op = out.load()
    for y in range(0, n):
        for x in range(0, n):
            k = (lp[x, y] - 128) / 128.0
            r, g, bl = bp[x, y]
            f = 1.0 + 0.55 * k
            op[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(bl * f)))
    del relief
    save(out.resize((256, 256), Image.LANCZOS), "mon_carve.png")


def marble():
    n = 512
    rnd = random.Random(7)
    im = Image.new("RGB", (n, n), (236, 234, 228))
    veins = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(veins)
    for _ in range(11):
        x, y = rnd.uniform(0, n), rnd.uniform(0, n)
        a = rnd.uniform(0, math.tau)
        pts = []
        for _k in range(40):
            pts.append((x, y))
            a += rnd.uniform(-0.35, 0.35)
            x += math.cos(a) * 14
            y += math.sin(a) * 14
        for ox in (0, n):
            for oy in (0, n):
                fill, wd = rnd.randint(50, 120), rnd.choice([1, 2, 2, 4])
                for (ax, ay), (bx, by) in zip(pts, pts[1:]):
                    if abs(ax % n - bx % n) < 100 and abs(ay % n - by % n) < 100:
                        d.line([(ax % n + ox, ay % n + oy), (bx % n + ox, by % n + oy)], fill=fill, width=wd)
    # keep lines whole across the seam: draw wrapped copies, then fold
    veins = veins.filter(ImageFilter.GaussianBlur(2.4))
    fold = Image.new("L", (n, n), 0)
    for ox in (0, n):
        for oy in (0, n):
            fold = ImageChops.lighter(fold, veins.crop((ox, oy, ox + n, oy + n)))
    grey = Image.new("RGB", (n, n), (150, 152, 156))
    im = Image.composite(grey, im, fold.point(lambda v: int(v * 0.6)))
    d = ImageDraw.Draw(im)
    for k in range(0, n, n // 2):
        d.line([(k, 0), (k, n)], fill=(196, 194, 188), width=2)
        d.line([(0, k), (n, k)], fill=(196, 194, 188), width=2)
    save(im, "mon_marble.png")


def clock():
    s = 4
    n = 256 * s
    for name, face, ink in (("mon_clock.png", (244, 240, 228), (30, 30, 34)), ("mon_clock_night.png", (255, 232, 180), (40, 26, 10))):
        im = Image.new("RGB", (n, n), (58, 50, 40) if "night" not in name else (0, 0, 0))
        d = ImageDraw.Draw(im)
        c = n / 2
        d.ellipse([c - n * 0.48, c - n * 0.48, c + n * 0.48, c + n * 0.48], fill=(120, 96, 52) if "night" not in name else (60, 40, 16))
        d.ellipse([c - n * 0.43, c - n * 0.43, c + n * 0.43, c + n * 0.43], fill=face)
        for k in range(60):
            a = math.radians(k * 6)
            r0 = n * (0.33 if k % 5 == 0 else 0.385)
            d.line([(c + r0 * math.sin(a), c - r0 * math.cos(a)), (c + n * 0.41 * math.sin(a), c - n * 0.41 * math.cos(a))], fill=ink, width=(5 if k % 5 == 0 else 2) * s)
        for ang, length, wd in ((305, 0.22, 7), (60, 0.33, 5)):
            a = math.radians(ang)
            d.line([(c - 0.04 * n * math.sin(a), c + 0.04 * n * math.cos(a)), (c + n * length * math.sin(a), c - n * length * math.cos(a))], fill=ink, width=wd * s)
        d.ellipse([c - n * 0.025, c - n * 0.025, c + n * 0.025, c + n * 0.025], fill=ink)
        save(im.resize((256, 256), Image.LANCZOS), name)


def container():
    w, h = 256, 128
    im = Image.new("RGB", (w, h), (236, 236, 232))
    d = ImageDraw.Draw(im)
    for x in range(0, w, 8):
        d.rectangle([x, 6, x + 3, h - 7], fill=(206, 206, 202))
        d.line([(x + 4, 6), (x + 4, h - 7)], fill=(250, 250, 248))
    d.rectangle([0, 0, w, 5], fill=(214, 214, 210))
    d.rectangle([0, h - 6, w, h], fill=(200, 200, 196))
    d.rectangle([0, 0, 3, h], fill=(210, 210, 206))
    d.rectangle([w - 4, 0, w, h], fill=(210, 210, 206))
    rnd = random.Random(3)
    for _ in range(40):
        x, y = rnd.randint(0, w), rnd.randint(8, h - 20)
        d.line([(x, y), (x, y + rnd.randint(4, 18))], fill=(196, 178, 160))
    save(im, "mon_container.png")


def casbah_door():
    s = 2
    w, h = 256 * s, 512 * s
    rnd = random.Random(11)
    im = Image.new("RGB", (w, h), (232, 228, 216))
    d = ImageDraw.Draw(im)
    # the frame: pale stone blocks, a painted blue band round the arch
    for y in range(0, h, 40 * s):
        d.line([(0, y), (w, y)], fill=(204, 198, 182), width=s)
    cx = w / 2
    r = w * 0.36
    top = h * 0.17
    d.pieslice([cx - r - 22 * s, top - 22 * s, cx + r + 22 * s, top + 2 * r + 22 * s], 180, 360, fill=(52, 110, 160))
    d.rectangle([cx - r - 22 * s, top + r, cx + r + 22 * s, h], fill=(52, 110, 160))
    d.pieslice([cx - r - 8 * s, top - 8 * s, cx + r + 8 * s, top + 2 * r + 8 * s], 180, 360, fill=(236, 232, 220))
    d.rectangle([cx - r - 8 * s, top + r, cx + r + 8 * s, h], fill=(236, 232, 220))
    # the door: old planks, darker at the bottom
    door = Image.new("RGB", (w, h), (92, 62, 38))
    dd = ImageDraw.Draw(door)
    for x in range(0, w, 22 * s):
        k = rnd.uniform(0.85, 1.12)
        dd.rectangle([x, 0, x + 22 * s - 2, h], fill=(int(96 * k), int(64 * k), int(38 * k)))
        for _ in range(30):
            y = rnd.randint(0, h)
            dd.line([(x + rnd.randint(2, 20 * s), y), (x + rnd.randint(2, 20 * s), y + rnd.randint(20, 120))], fill=(int(70 * k), int(46 * k), int(28 * k)))
    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    md.pieslice([cx - r, top, cx + r, top + 2 * r], 180, 360, fill=255)
    md.rectangle([cx - r, top + r, cx + r, h], fill=255)
    im.paste(door, (0, 0), mask)
    d = ImageDraw.Draw(im)
    # iron studs in rows, a ring knocker, the hand of Fatma above
    for y in range(int(top + r * 0.9), h - 20 * s, 46 * s):
        for x in range(int(cx - r + 16 * s), int(cx + r - 8 * s), 24 * s):
            d.ellipse([x - 4 * s, y - 4 * s, x + 4 * s, y + 4 * s], fill=(34, 30, 28))
            d.ellipse([x - 3 * s, y - 4 * s, x + 1 * s, y], fill=(96, 90, 84))
    d.line([(cx, top + 10 * s), (cx, h)], fill=(40, 26, 16), width=2 * s)
    ky = h * 0.56
    d.ellipse([cx + 20 * s - 12 * s, ky - 12 * s, cx + 20 * s + 12 * s, ky + 12 * s], outline=(168, 140, 70), width=3 * s)
    d.rectangle([0, h - 14 * s, w, h], fill=(150, 142, 128))
    save(im.resize((256, 512), Image.LANCZOS), "casbah_door.png")


def disc(d, cx, cy, r, label=(200, 40, 40)):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(18, 18, 20))
    for k in (0.86, 0.72, 0.58):
        d.ellipse([cx - r * k, cy - r * k, cx + r * k, cy + r * k], outline=(52, 52, 56), width=max(1, int(r * 0.02)))
    d.ellipse([cx - r * 0.36, cy - r * 0.36, cx + r * 0.36, cy + r * 0.36], fill=label)
    d.ellipse([cx - r * 0.05, cy - r * 0.05, cx + r * 0.05, cy + r * 0.05], fill=(240, 240, 236))


def shutter(d, x0, y0, w, h, rnd):
    for y in range(y0, y0 + h, 12):
        k = rnd.uniform(0.94, 1.04)
        d.rectangle([x0, y, x0 + w, y + 12], fill=(int(150 * k), int(152 * k), int(150 * k)))
        d.line([(x0, y), (x0 + w, y)], fill=(184, 186, 184), width=2)
        d.line([(x0, y + 10), (x0 + w, y + 10)], fill=(104, 106, 104), width=2)
    d.rectangle([x0, y0 + h - 22, x0 + w, y0 + h], fill=(96, 98, 96))
    d.rectangle([x0 + w // 2 - 22, y0 + h - 18, x0 + w // 2 + 22, y0 + h - 8], fill=(60, 60, 60))
    for _ in range(60):
        x, y = rnd.randint(x0, x0 + w), rnd.randint(y0, y0 + h)
        d.line([(x, y), (x, y + rnd.randint(6, 40))], fill=(120, 110, 100))


def poster(im, x, y, w, h, kind, rnd):
    palettes = [((212, 40, 44), (250, 226, 90)), ((24, 110, 90), (246, 240, 220)), ((240, 190, 40), (30, 30, 34)), ((40, 64, 140), (246, 200, 60)), ((230, 110, 40), (250, 244, 228)), ((246, 240, 224), (200, 36, 44))]
    bg, ink = palettes[kind % len(palettes)]
    p = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(p)
    d.rectangle([3, 3, w - 4, h - 4], outline=ink, width=2)
    lines = [("SOIRÉE", "RAÏ"), ("LIVE", "ORAN"), ("K7", "VINYLES"), ("RAÏ", "FESTIVAL"), ("45 T", "33 T"), ("NOUVEAU", "ALBUM")][kind % 6]
    arab = ["سهرة الراي", "وهران", "موسيقى", "مهرجان الراي", "أسطوانات", "جديد"][kind % 6]
    f = fit(d, lines[0], w - 16, int(h * 0.2), BLACK)
    d.text((w / 2, h * 0.14), lines[0], fill=ink, font=f, anchor="mm")
    if kind % 3 == 0:
        disc(d, w / 2, h * 0.47, min(w, h) * 0.26, ink if ink != (30, 30, 34) else (200, 40, 40))
    elif kind % 3 == 1:
        for k in range(7):
            a = math.radians(-90 + (k - 3) * 22)
            d.line([(w / 2, h * 0.62), (w / 2 + math.cos(a) * w * 0.42, h * 0.62 + math.sin(a) * h * 0.34)], fill=ink, width=5)
        d.ellipse([w / 2 - w * 0.14, h * 0.5, w / 2 + w * 0.14, h * 0.5 + w * 0.28], fill=ink)
    else:
        for k in range(5):
            d.rectangle([w * 0.16 + k * w * 0.14, h * 0.32 + (k % 2) * h * 0.06, w * 0.16 + k * w * 0.14 + w * 0.09, h * 0.62], fill=ink)
    f = fit(d, lines[1], w - 16, int(h * 0.17), BLACK)
    d.text((w / 2, h * 0.76), lines[1], fill=ink, font=f, anchor="mm")
    fa = fit(d, arab, w - 20, int(h * 0.11), BOLD, **AR)
    d.text((w / 2, h * 0.91), arab, fill=ink, font=fa, anchor="mm", **AR)
    p = p.rotate(rnd.uniform(-2.5, 2.5), expand=True, fillcolor=None, resample=Image.BICUBIC)
    mask = Image.new("L", (w, h), 255).rotate(0)
    im.paste(p.crop((0, 0, p.width, p.height)), (x, y))
    del mask


def record_shop():
    rnd = random.Random(31)
    W = 1024
    im = Image.new("RGB", (W, W), (60, 56, 50))
    night = Image.new("RGB", (W, W), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    yellow, red, black, cream = (246, 198, 28), (204, 30, 36), (24, 22, 22), (252, 240, 200)
    # --- the big sign: 1024 x 256
    d.rectangle([0, 0, W, 256], fill=black)
    d.rounded_rectangle([8, 8, W - 9, 247], radius=18, fill=yellow)
    n.rounded_rectangle([8, 8, W - 9, 247], radius=18, fill=(210, 160, 16))
    d.rounded_rectangle([18, 18, W - 19, 237], radius=12, outline=red, width=5)
    for dd, s in ((d, 1.0), (n, 0.7)):
        disc(dd, 122, 128, 92, tuple(int(v * s) for v in red))
    f = fit(d, "RAÏ RECORDS", 760, 132, BLACK)
    for off, fill in (((5, 6), black), ((0, 0), red)):
        d.text((232 + off[0], 92 + off[1]), "RAÏ RECORDS", fill=fill, font=f, anchor="lm")
    n.text((232, 92), "RAÏ RECORDS", fill=(190, 24, 20), font=f, anchor="lm")
    ar = "أسطوانات الراي"
    fa = fit(d, ar, 400, 84, BOLD, **AR)
    d.text((W - 44, 190), ar, fill=black, font=fa, anchor="rm", **AR)
    n.text((W - 44, 190), ar, fill=(40, 26, 6), font=fa, anchor="rm", **AR)
    fs = fit(d, "DISQUES · K7 · VINYLES", 320, 30, COND)
    d.text((236, 196), "DISQUES · K7 · VINYLES", fill=black, font=fs, anchor="lm")
    n.text((236, 196), "DISQUES · K7 · VINYLES", fill=(40, 26, 6), font=fs, anchor="lm")
    # bulbs round the sign
    for k in range(40):
        x = 30 + k * (W - 60) / 39
        for y in (14, 242):
            d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=cream)
            n.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 240, 190))
    # --- two closed roller shutters with posters: 448 x 512 each, at y 256
    for i in range(2):
        x0 = i * 448
        shutter(d, x0, 256, 448, 512, rnd)
        slots = [(18, 300, 150, 210), (184, 284, 120, 170), (300, 330, 132, 190), (40, 540, 130, 180), (200, 500, 110, 150), (310, 560, 120, 170)]
        for k, (px, py, pw, ph) in enumerate(slots):
            if rnd.random() < 0.82:
                poster(im, x0 + px, py, pw, ph, k + i * 3, rnd)
        d = ImageDraw.Draw(im)
        # a torn paper strip and some tags
        d.rectangle([x0 + 150, 690, x0 + 300, 720], fill=(228, 220, 200))
        d.text((x0 + 225, 705), "راي", fill=(40, 40, 44), font=font(24), anchor="mm", **AR)
    # --- a hanging side sign: 128 x 512 at x 896
    d.rectangle([896, 256, W, 768], fill=black)
    d.rounded_rectangle([902, 262, W - 7, 761], radius=10, fill=yellow)
    n.rounded_rectangle([902, 262, W - 7, 761], radius=10, fill=(210, 160, 16))
    for k, ch in enumerate("DISQUES"):
        y = 304 + k * 62
        d.text((960, y), ch, fill=red, font=font(56, BLACK), anchor="mm")
        n.text((960, y), ch, fill=(190, 24, 20), font=font(56, BLACK), anchor="mm")
    # --- the fascia above the shutters: 1024 x 128 at y 768
    d.rectangle([0, 768, W, 896], fill=(120, 26, 30))
    n.rectangle([0, 768, W, 896], fill=(40, 8, 8))
    d.rectangle([0, 768, W, 776], fill=yellow)
    d.rectangle([0, 888, W, 896], fill=yellow)
    txt = "DISQUES  ·  CASSETTES  ·  VINYLES"
    f = fit(d, txt, 600, 54, COND)
    d.text((28, 832), txt, fill=yellow, font=f, anchor="lm")
    n.text((28, 832), txt, fill=(255, 214, 90), font=f, anchor="lm")
    ar2 = "أشرطة · أسطوانات"
    fa = fit(d, ar2, 330, 58, BOLD, **AR)
    d.text((W - 28, 832), ar2, fill=cream, font=fa, anchor="rm", **AR)
    n.text((W - 28, 832), ar2, fill=(255, 236, 190), font=fa, anchor="rm", **AR)
    # --- a strip of posters for the walls: 1024 x 128 at y 896
    d.rectangle([0, 896, W, W], fill=(222, 212, 190))
    for k in range(8):
        poster(im, 6 + k * 127, 900, 118, 120, k + 1, rnd)
    save(im, "record_shop.png")
    save(night.filter(ImageFilter.GaussianBlur(1.4)), "record_shop_night.png")


if __name__ == "__main__":
    flag()
    zellige()
    lattice()
    carve()
    marble()
    clock()
    container()
    casbah_door()
    record_shop()
