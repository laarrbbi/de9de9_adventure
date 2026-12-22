"""Draws what dresses the streets (assets/textures/street_marks.png), a
1024 x 512 picture of eight 256 x 256 pieces:

  row 0: a cast-iron manhole cover, a gutter grate, the "pedestrian
         crossing" road sign, the "stop" sign (قف / STOP)
  row 1: "no parking", "give way", a patch of new tarmac, "bus stop"

The covers, the grate and the patch lie on the road (street_marks.gdshader);
the signs stand on posts (scripts/world/street_dress.gd). The signs are the
plain international shapes, drawn here from nothing.

    python3 city/tools/make_street.py
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "textures", "street_marks.png")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
S = 4          # drawn four times too big, then shrunk: smooth edges
C = 256 * S


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT, size)


def grain(im: Image.Image, amount: int, seed: int) -> Image.Image:
    """Speckles a piece a little, where it is not see-through."""
    rnd = random.Random(seed)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                d = rnd.randint(-amount, amount)
                px[x, y] = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)), a)
    return im


def manhole() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = C // 2
    d.ellipse([m - 118 * S, m - 118 * S, m + 118 * S, m + 118 * S], fill=(58, 56, 54, 255))        # the frame
    d.ellipse([m - 104 * S, m - 104 * S, m + 104 * S, m + 104 * S], fill=(30, 29, 28, 255))        # the gap
    d.ellipse([m - 100 * S, m - 100 * S, m + 100 * S, m + 100 * S], fill=(72, 70, 67, 255))        # the cover
    # a waffle of raised squares, and two lifting holes
    for i in range(-6, 7):
        for j in range(-6, 7):
            x, y = m + i * 15 * S, m + j * 15 * S
            if math.hypot(x - m, y - m) < 86 * S:
                d.rectangle([x - 5 * S, y - 5 * S, x + 5 * S, y + 5 * S], fill=(92, 89, 85, 255))
                d.line([x - 5 * S, y + 5 * S, x + 5 * S, y + 5 * S], fill=(44, 42, 40, 255), width=S)
    d.ellipse([m - 100 * S, m - 100 * S, m + 100 * S, m + 100 * S], outline=(98, 95, 90, 255), width=5 * S)
    for sx in (-1, 1):
        d.ellipse([m + sx * 62 * S - 6 * S, m - 6 * S, m + sx * 62 * S + 6 * S, m + 6 * S], fill=(18, 18, 18, 255))
    return im


def grate() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = 14 * S, 50 * S, 242 * S, 206 * S
    d.rectangle([x0, y0, x1, y1], fill=(60, 58, 55, 255))
    d.rectangle([x0 + 8 * S, y0 + 8 * S, x1 - 8 * S, y1 - 8 * S], fill=(14, 14, 14, 255))
    for k in range(9):
        x = x0 + 16 * S + k * 24 * S
        d.rectangle([x, y0 + 8 * S, x + 12 * S, y1 - 8 * S], fill=(78, 75, 71, 255))
    d.rectangle([x0 + 8 * S, (y0 + y1) // 2 - 5 * S, x1 - 8 * S, (y0 + y1) // 2 + 5 * S], fill=(78, 75, 71, 255))
    return im


def walker(d: ImageDraw.ImageDraw, cx: int, cy: int, k: float, ink) -> None:
    """A walking figure about 100k tall, centred on (cx, cy)."""
    def line(pts, w):
        d.line([(cx + x * k, cy + y * k) for x, y in pts], fill=ink, width=int(w * k), joint="curve")
    d.ellipse([cx - 9 * k, cy - 52 * k, cx + 9 * k, cy - 34 * k], fill=ink)
    line([(0, -30), (-3, 6)], 13)                  # body
    line([(-3, 6), (-18, 30), (-26, 50)], 9)      # back leg
    line([(-3, 6), (12, 28), (20, 50)], 9)        # front leg
    line([(0, -26), (16, -8), (26, 2)], 7)        # front arm
    line([(0, -26), (-14, -10), (-20, 6)], 7)     # back arm


def sign_crossing() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([10 * S, 10 * S, 246 * S, 246 * S], radius=18 * S, fill=(245, 245, 242, 255))
    d.rounded_rectangle([18 * S, 18 * S, 238 * S, 238 * S], radius=12 * S, fill=(22, 84, 164, 255))
    d.polygon([(128 * S, 40 * S), (216 * S, 208 * S), (40 * S, 208 * S)], fill=(245, 245, 242, 255))
    walker(d, 128 * S, 150 * S, 1.02 * S, (20, 20, 22, 255))
    return im


def sign_stop() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = C / 2

    def octagon(r):
        return [(m + r * math.cos(math.radians(22.5 + 45 * i)), m + r * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
    d.polygon(octagon(126 * S), fill=(245, 245, 242, 255))
    d.polygon(octagon(114 * S), fill=(186, 28, 30, 255))
    d.text((m, m - 34 * S), "قف", font=font(86 * S), fill=(245, 245, 242, 255), anchor="mm", direction="rtl", language="ar")
    d.text((m, m + 52 * S), "STOP", font=font(50 * S), fill=(245, 245, 242, 255), anchor="mm")
    return im


def sign_no_parking() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = C // 2
    d.ellipse([m - 122 * S, m - 122 * S, m + 122 * S, m + 122 * S], fill=(245, 245, 242, 255))
    d.ellipse([m - 114 * S, m - 114 * S, m + 114 * S, m + 114 * S], fill=(190, 30, 32, 255))
    d.ellipse([m - 88 * S, m - 88 * S, m + 88 * S, m + 88 * S], fill=(22, 84, 164, 255))
    d.line([m - 66 * S, m - 66 * S, m + 66 * S, m + 66 * S], fill=(190, 30, 32, 255), width=24 * S)
    return im


def sign_give_way() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(8 * S, 28 * S), (248 * S, 28 * S), (128 * S, 240 * S)], fill=(245, 245, 242, 255))
    d.polygon([(22 * S, 36 * S), (234 * S, 36 * S), (128 * S, 224 * S)], fill=(190, 30, 32, 255))
    d.polygon([(64 * S, 60 * S), (192 * S, 60 * S), (128 * S, 174 * S)], fill=(245, 245, 242, 255))
    return im


def patch() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([26 * S, 40 * S, 230 * S, 216 * S], radius=10 * S, fill=(40, 40, 42, 150))
    d.rounded_rectangle([26 * S, 40 * S, 230 * S, 216 * S], radius=10 * S, outline=(24, 24, 26, 190), width=3 * S)
    return im.filter(ImageFilter.GaussianBlur(2 * S))


def sign_bus() -> Image.Image:
    im = Image.new("RGBA", (C, C), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([10 * S, 10 * S, 246 * S, 246 * S], radius=18 * S, fill=(245, 245, 242, 255))
    d.rounded_rectangle([18 * S, 18 * S, 238 * S, 238 * S], radius=12 * S, fill=(22, 84, 164, 255))
    # a bus seen from the side
    d.rounded_rectangle([44 * S, 84 * S, 212 * S, 172 * S], radius=14 * S, fill=(245, 245, 242, 255))
    for k in range(4):
        d.rectangle([56 * S + k * 38 * S, 96 * S, 86 * S + k * 38 * S, 126 * S], fill=(22, 84, 164, 255))
    for x in (82, 174):
        d.ellipse([(x - 16) * S, 158 * S, (x + 16) * S, 190 * S], fill=(245, 245, 242, 255))
        d.ellipse([(x - 8) * S, 166 * S, (x + 8) * S, 182 * S], fill=(22, 84, 164, 255))
    return im


def main() -> None:
    pieces = [manhole(), grate(), sign_crossing(), sign_stop(), sign_no_parking(), sign_give_way(), patch(), sign_bus()]
    sheet = Image.new("RGBA", (1024, 512), (0, 0, 0, 0))
    for i, piece in enumerate(pieces):
        small = piece.resize((256, 256), Image.LANCZOS)
        if i in (0, 1):
            small = grain(small, 7, 40 + i)
        sheet.paste(small, ((i % 4) * 256, (i // 4) * 256))
    sheet.save(OUT, optimize=True)
    print("wrote", OUT, os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
