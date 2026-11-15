# Draws the textures of De9De9 City: building facades for each city's style
# (with a night mask that lights some windows), shop fronts with French and
# Arabic signs, the Algiers waterfront arcades, the Grande Poste front, and
# the ground (asphalt, pavements, plazas, cobbles, grass, sand, rock).
#
#   python3 city/tools/make_textures.py
#
# A facade texture is 2 bays by 2 floors (6 m by 6.4 m) so neighbouring
# windows differ; the game maps it in world space, so every building's
# windows line up floor by floor, like a Haussmann street.
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'textures')
SRC_LOGO = os.path.join(ROOT, '..', '..', 'de9de9-games', 'www', 'assets', 'de9de9-logo.png')
os.makedirs(OUT, exist_ok=True)
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
BAY = 256  # pixels per bay (3 m) and per floor (3.2 m)
LIT = (255, 206, 128)


def font(size):
    return ImageFont.truetype(FONT, size)


def noisy(size, color, amount=10, seed=1):
    rnd = random.Random(seed)
    im = Image.new('RGB', size, color)
    px = im.load()
    for y in range(size[1]):
        for x in range(size[0]):
            d = rnd.randint(-amount, amount)
            r, g, b = px[x, y]
            px[x, y] = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)))
    return im.filter(ImageFilter.GaussianBlur(0.6))


def save(im, name):
    im.save(os.path.join(OUT, name + '.png'), optimize=True)


# One facade style: wall colour, shutters, balconies, window shape.
STYLES = {
    'alger': dict(wall=(243, 241, 234), shutter=(47, 111, 176), frame=(250, 250, 248), balcony=True, arch=False, cornice=(214, 210, 200)),
    'oran': dict(wall=(231, 207, 162), shutter=(61, 107, 79), frame=(246, 238, 220), balcony=True, arch=True, cornice=(204, 178, 132)),
    'constantine': dict(wall=(200, 166, 122), shutter=(107, 74, 47), frame=(222, 196, 158), balcony=False, arch=True, cornice=(168, 136, 98), stone=True),
    'bejaia': dict(wall=(246, 244, 238), shutter=(79, 138, 91), frame=(255, 255, 255), balcony=True, arch=False, cornice=(220, 214, 204)),
}


def facade(name, s, seed):
    rnd = random.Random(seed)
    w, h = BAY * 2, BAY * 2
    im = noisy((w, h), s['wall'], 6, seed)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d = ImageDraw.Draw(im)
    n = ImageDraw.Draw(night)
    if s.get('stone'):
        for y in range(0, h, 32):
            off = 0 if (y // 32) % 2 else 40
            d.line([(0, y), (w, y)], fill=s['cornice'], width=2)
            for x in range(off, w, 80):
                d.line([(x, y), (x, y + 32)], fill=s['cornice'], width=2)
    for fy in range(2):
        top = fy * BAY
        # the floor's cornice line and its shadow
        d.rectangle([0, top, w, top + 7], fill=s['cornice'])
        d.rectangle([0, top + 7, w, top + 10], fill=tuple(int(c * 0.85) for c in s['wall']))
        for bx in range(2):
            cx = bx * BAY + BAY // 2
            ww, wh = 78, 150
            x0, y0 = cx - ww // 2, top + 46
            x1, y1 = x0 + ww, y0 + wh
            closed = rnd.random() < 0.3
            lit = not closed and rnd.random() < 0.55
            # frame
            d.rectangle([x0 - 8, y0 - 8, x1 + 8, y1 + 4], fill=s['frame'])
            if s['arch']:
                d.pieslice([x0 - 8, y0 - 48, x1 + 8, y0 + 32], 180, 360, fill=s['frame'])
                d.pieslice([x0, y0 - 40, x1, y0 + 24], 180, 360, fill=(48, 60, 72))
            d.rectangle([x0, y0, x1, y1], fill=(43, 58, 72))
            d.line([(cx, y0), (cx, y1)], fill=s['frame'], width=4)
            d.line([(x0, y0 + 55), (x1, y0 + 55)], fill=s['frame'], width=3)
            if lit:
                n.rectangle([x0 + 3, y0 + 3, x1 - 3, y1 - 3], fill=LIT)
                if s['arch']:
                    n.pieslice([x0 + 2, y0 - 38, x1 - 2, y0 + 22], 180, 360, fill=LIT)
                d.rectangle([x0 + 3, y0 + 3, x1 - 3, y1 - 3], fill=(70, 86, 98))
            # shutters: open on each side, or closed over the window
            sh = s['shutter']
            dark = tuple(int(c * 0.75) for c in sh)
            boxes = [[x0, y0, x1, y1]] if closed else [[x0 - 46, y0, x0 - 8, y1], [x1 + 8, y0, x1 + 46, y1]]
            for b in boxes:
                d.rectangle(b, fill=sh)
                for yy in range(b[1] + 6, b[3], 9):
                    d.line([(b[0] + 3, yy), (b[2] - 3, yy)], fill=dark, width=2)
                if closed:
                    d.line([(cx, b[1]), (cx, b[3])], fill=dark, width=3)
            if s['balcony']:
                by = y1 - 54
                d.rectangle([x0 - 22, y1, x1 + 22, y1 + 8], fill=(150, 150, 146))
                d.rectangle([x0 - 22, by, x1 + 22, by + 4], fill=(32, 34, 36))
                for xx in range(x0 - 20, x1 + 22, 9):
                    d.line([(xx, by), (xx, y1)], fill=(32, 34, 36), width=2)
                for xx in range(x0 - 10, x1 + 12, 26):
                    d.ellipse([xx - 7, by + 14, xx + 7, by + 30], outline=(32, 34, 36), width=2)
    save(im, 'facade_' + name)
    save(night, 'facade_' + name + '_night')


def casbah():
    rnd = random.Random(7)
    w, h = BAY * 2, BAY * 2
    im = noisy((w, h), (242, 239, 230), 9, 7)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    for i in range(5):
        x, y = rnd.randint(30, w - 70), rnd.randint(30, h - 80)
        d.rectangle([x, y, x + 36, y + 44], fill=(52, 60, 66))
        for xx in range(x + 6, x + 36, 9):
            d.line([(xx, y), (xx, y + 44)], fill=(120, 110, 96), width=2)
        if rnd.random() < 0.5:
            n.rectangle([x + 2, y + 2, x + 34, y + 42], fill=LIT)
    d.rectangle([200, 380, 270, 512], fill=(110, 70, 42))
    d.ellipse([200, 350, 270, 410], fill=(110, 70, 42))
    for yy in range(392, 512, 14):
        d.line([(204, yy), (266, yy)], fill=(88, 54, 32), width=2)
    save(im, 'facade_casbah')
    save(night, 'facade_casbah_night')


def glass():
    w, h = BAY * 2, BAY * 2
    im = Image.new('RGB', (w, h), (63, 120, 172))
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    rnd = random.Random(3)
    for y in range(0, h, 64):
        for x in range(0, w, 64):
            shade = rnd.randint(-14, 18)
            d.rectangle([x + 3, y + 3, x + 61, y + 61], fill=(70 + shade, 132 + shade, 186 + shade))
            if rnd.random() < 0.4:
                n.rectangle([x + 4, y + 4, x + 60, y + 60], fill=(210, 230, 255))
    for x in range(0, w, 64):
        d.line([(x, 0), (x, h)], fill=(200, 214, 226), width=4)
    for y in range(0, h, 64):
        d.line([(0, y), (w, y)], fill=(200, 214, 226), width=6)
    save(im, 'facade_glass')
    save(night, 'facade_glass_night')


def hotel():
    w, h = BAY * 2, BAY * 2
    im = noisy((w, h), (244, 242, 236), 4, 5)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    rnd = random.Random(5)
    for fy in range(2):
        y = fy * BAY + 70
        d.rectangle([0, y, w, y + 110], fill=(56, 74, 90))
        for x in range(0, w, 64):
            d.line([(x, y), (x, y + 110)], fill=(230, 230, 226), width=6)
            if rnd.random() < 0.5:
                n.rectangle([x + 4, y + 4, x + 60, y + 106], fill=LIT)
        d.rectangle([0, y + 110, w, y + 130], fill=(214, 212, 204))
    save(im, 'facade_hotel')
    save(night, 'facade_hotel_night')


SHOPS = [
    ('CAFÉ', 'مقهى', (176, 48, 52)), ('PÂTISSERIE', 'حلويات', (210, 120, 150)),
    ('De9De9', 'دقدق', (231, 70, 78)), ('BOULANGERIE', 'مخبزة', (196, 140, 60)),
    ('PHARMACIE', 'صيدلية', (46, 140, 80)), ('TAXIPHONE', 'هاتف', (52, 92, 160)),
    ('ALIMENTATION', 'مواد غذائية', (60, 120, 110)), ('PIZZERIA', 'بيتزا', (200, 90, 40)),
]


def shops(name, seed, wall):
    rnd = random.Random(seed)
    w, h = BAY * 4, BAY
    im = noisy((w, h), wall, 5, seed)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    picks = rnd.sample(SHOPS, 4)
    for i, (fr, ar, color) in enumerate(picks):
        x0 = i * BAY + 14
        x1 = x0 + BAY - 28
        closed = rnd.random() < 0.25
        d.rectangle([x0, 70, x1, 250], fill=(40, 46, 52))
        if closed:
            for yy in range(74, 250, 8):
                d.line([(x0, yy), (x1, yy)], fill=(150, 152, 150), width=4)
        else:
            d.rectangle([x0 + 8, 82, x1 - 8, 250], fill=(92, 104, 110))
            d.rectangle([x0 + 8, 82, x1 - 8, 250], outline=(220, 220, 214), width=3)
            n.rectangle([x0 + 10, 84, x1 - 10, 248], fill=(255, 220, 160))
            for k in range(3):
                d.rectangle([x0 + 20 + k * 70, 170, x0 + 70 + k * 70, 200], fill=(rnd.randint(120, 240), rnd.randint(80, 200), rnd.randint(60, 160)))
            # striped awning
            for k in range(0, x1 - x0, 24):
                d.polygon([(x0 + k, 70), (x0 + k + 24, 70), (x0 + k + 18, 104), (x0 + k - 6, 104)], fill=color if (k // 24) % 2 == 0 else (250, 248, 240))
        # the sign
        d.rectangle([x0, 14, x1, 62], fill=color)
        n.rectangle([x0, 14, x1, 62], fill=tuple(min(255, int(c * 1.2)) for c in color))
        if fr == 'De9De9' and os.path.exists(SRC_LOGO):
            logo = Image.open(SRC_LOGO).convert('RGB').resize((54, 48))
            im.paste(logo, (x0 + 8, 14))
        # French on the left, Arabic on the right, each fitted to its half
        half = (x1 - x0) // 2 - 10
        left = x0 + (62 if fr == 'De9De9' else 6)
        for text, cx, kw in ((fr, (left + x0 + half) / 2 + 4, {}), (ar, x0 + half + 10 + half / 2, dict(direction='rtl', language='ar'))):
            size = 22
            room = (x0 + half - left) if kw == {} else half
            while size > 10 and d.textlength(text, font=font(size), **kw) > room:
                size -= 1
            d.text((cx, 38), text, fill=(255, 255, 255), font=font(size), anchor='mm', **kw)
    save(im, 'shops_' + name)
    save(night, 'shops_' + name + '_night')


def arcades():
    w, h = BAY * 2, BAY
    im = noisy((w, h), (244, 242, 236), 5, 11)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    for i in range(2):
        x0 = i * BAY + 26
        x1 = x0 + BAY - 52
        d.rectangle([x0, 110, x1, h], fill=(70, 66, 60))
        d.pieslice([x0, 40, x1, 180], 180, 360, fill=(70, 66, 60))
        n.rectangle([x0 + 20, 140, x1 - 20, h], fill=(255, 200, 130))
        d.rectangle([x0 + 20, 140, x1 - 20, h], fill=(120, 108, 92))
    d.rectangle([0, 0, w, 14], fill=(214, 210, 200))
    save(im, 'arcades')
    save(night, 'arcades_night')


def grande_poste():
    # The neo-Moorish front: three great horseshoe arches, smaller arched
    # windows above, blue zellige and crenellations.
    w, h = 1024, 512
    im = noisy((w, h), (246, 243, 236), 4, 13)
    night = Image.new('RGB', (w, h), (0, 0, 0))
    d, n = ImageDraw.Draw(im), ImageDraw.Draw(night)
    for x in range(0, w, 32):
        d.rectangle([x, 0, x + 18, 22], fill=(236, 232, 222))
    d.rectangle([0, 34, w, 46], fill=(48, 110, 150))
    for x in range(0, w, 22):
        d.polygon([(x, 34), (x + 11, 46), (x + 22, 34)], fill=(220, 190, 90))
    for i in range(9):
        cx = 70 + i * 110
        d.rectangle([cx - 24, 80, cx + 24, 170], fill=(52, 64, 78))
        d.pieslice([cx - 30, 52, cx + 30, 112], 180, 360, fill=(52, 64, 78))
        d.arc([cx - 34, 48, cx + 34, 116], 180, 360, fill=(48, 110, 150), width=5)
        n.rectangle([cx - 20, 84, cx + 20, 166], fill=(255, 214, 150))
    d.rectangle([0, 186, w, 198], fill=(48, 110, 150))
    for i, cx in enumerate([230, 512, 794]):
        d.ellipse([cx - 120, 220, cx + 120, 440], fill=(244, 240, 232), outline=(48, 110, 150), width=8)
        d.rectangle([cx - 100, 320, cx + 100, h], fill=(244, 240, 232))
        d.ellipse([cx - 100, 236, cx + 100, 420], fill=(58, 64, 70))
        d.rectangle([cx - 86, 330, cx + 86, h], fill=(58, 64, 70))
        n.ellipse([cx - 92, 244, cx + 92, 412], fill=(255, 196, 120))
        n.rectangle([cx - 80, 330, cx + 80, h], fill=(255, 196, 120))
        for k in range(cx - 80, cx + 81, 32):
            d.rectangle([k, 360, k + 14, h], fill=(90, 70, 50))
    for x in (60, 370, 654, 964):
        d.rectangle([x - 14, 210, x + 14, h], fill=(232, 226, 214))
        for y in range(220, h, 30):
            d.rectangle([x - 10, y, x + 10, y + 12], fill=(48, 110, 150))
    save(im, 'grande_poste')
    save(night, 'grande_poste_night')


def ground(name, color, amount, seed, lines=None):
    im = noisy((256, 256), color, amount, seed)
    d = ImageDraw.Draw(im)
    if lines == 'tiles':
        for k in range(0, 256, 64):
            d.line([(k, 0), (k, 256)], fill=tuple(c - 22 for c in color), width=2)
            d.line([(0, k), (256, k)], fill=tuple(c - 22 for c in color), width=2)
    elif lines == 'big':
        for k in range(0, 256, 128):
            d.line([(k, 0), (k, 256)], fill=tuple(c - 18 for c in color), width=3)
            d.line([(0, k), (256, k)], fill=tuple(c - 18 for c in color), width=3)
    elif lines == 'cobble':
        rnd = random.Random(seed)
        for y in range(0, 256, 24):
            off = (y // 24) % 2 * 16
            for x in range(-16 + off, 256, 32):
                c = tuple(max(0, v + rnd.randint(-20, 14)) for v in color)
                d.rounded_rectangle([x + 2, y + 2, x + 30, y + 22], 6, fill=c, outline=tuple(v - 40 for v in color))
    elif lines == 'rock':
        rnd = random.Random(seed)
        for y in range(0, 256, 18):
            d.line([(0, y + rnd.randint(-4, 4)), (256, y + rnd.randint(-4, 4))], fill=tuple(c - 26 for c in color), width=3)
    save(im, 'ground_' + name)


def logo():
    if not os.path.exists(SRC_LOGO):
        print('no logo at', SRC_LOGO)
        return
    im = Image.open(SRC_LOGO).convert('RGBA')
    px = im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            if r > 235 and g > 235 and b > 235:
                px[x, y] = (255, 255, 255, 0)
    im.save(os.path.join(OUT, 'logo.png'))


for i, (name, style) in enumerate(STYLES.items()):
    facade(name, style, 10 + i)
casbah()
glass()
hotel()
shops('light', 21, (240, 236, 226))
shops('cream', 22, (226, 204, 160))
arcades()
grande_poste()
ground('asphalt', (62, 65, 70), 9, 31)
ground('sidewalk', (206, 199, 184), 8, 32, 'tiles')
ground('plaza', (232, 226, 214), 5, 33, 'big')
ground('cobble', (168, 150, 126), 6, 34, 'cobble')
ground('grass', (98, 150, 74), 16, 35)
ground('sand', (227, 207, 156), 10, 36)
ground('rock', (138, 111, 85), 14, 37, 'rock')
ground('concrete', (169, 164, 155), 7, 38, 'big')
logo()
print('textures written to', OUT)
