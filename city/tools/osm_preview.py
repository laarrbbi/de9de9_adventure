"""A picture of a built map, to check it by eye: roads, walkways, parks,
the coast, buildings, places (red) and landmarks (yellow).
    python3 city/tools/osm_preview.py alger /tmp/alger.png [x z half]"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
name = sys.argv[1]
d = os.path.join(HERE, "..", "assets", "maps", name)
meta = json.load(open(os.path.join(d, "map.json")))
paint = np.asarray(Image.open(os.path.join(d, "paint.png")).convert("RGBA")).astype(np.float32)
cover = np.asarray(Image.open(os.path.join(d, "cover.png")).convert("RGB").resize((paint.shape[1], paint.shape[0]))).astype(np.float32)
W, D = meta["size"]
s = meta["texel"]
img = np.zeros(paint.shape[:2] + (3,), np.float32)
img[:] = (214, 204, 186)
img = np.where((cover[:, :, 0] > 100)[..., None], (150, 190, 120), img)
img = np.where((paint[:, :, 2] < 128)[..., None], (236, 226, 200), img)
img = np.where((paint[:, :, 0] < 128)[..., None], (90, 92, 98), img)
img = np.where((paint[:, :, 1] < 6)[..., None] & (paint[:, :, 0] < 128)[..., None], (240, 240, 230), img)
img = np.where((paint[:, :, 3] > 128)[..., None], (70, 130, 180), img)
im = Image.fromarray(img.astype(np.uint8))
dr = ImageDraw.Draw(im)
data = open(os.path.join(d, "city.bin"), "rb").read()
bc = meta["bcell"]
for b in meta["buildings"]:
    v = np.frombuffer(data, np.float32, b["v"][1] // 4, b["v"][0]).reshape(-1, 3)
    idx = np.frombuffer(data, np.int32, b["i"][1] // 4, b["i"][0]).reshape(-1, 3)
    n = np.frombuffer(data, np.float32, b["n"][1] // 4, b["n"][0]).reshape(-1, 3)
    ox, oz = (b["cell"][0] + 0.5) * bc - W / 2, (b["cell"][1] + 0.5) * bc - D / 2
    col = {"alger": (250, 250, 245), "oran": (236, 214, 170), "casbah": (255, 255, 255), "glass": (150, 170, 190), "hotel": (220, 220, 230),
           "constantine": (214, 190, 150), "bejaia": (250, 240, 230)}.get(b["style"], (255, 255, 255))
    for t in idx:
        if n[t[0]][1] > 0.5:
            dr.polygon([((v[k][0] + ox + W / 2) / s, (v[k][2] + oz + D / 2) / s) for k in t], fill=col)
for p in meta["places"] + meta["markers"]:
    x, y = (p["x"] + W / 2) / s, (p["z"] + D / 2) / s
    dr.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(230, 30, 40))
    dr.text((x + 7, y - 6), p["id"], fill=(160, 0, 0))
for p in meta["landmarks"]:
    x, y = (p["x"] + W / 2) / s, (p["z"] + D / 2) / s
    dr.ellipse([x - 7, y - 7, x + 7, y + 7], outline=(255, 200, 0), width=3)
    dr.text((x + 9, y + 4), p["kind"], fill=(120, 90, 0))
x, y = (meta["spawn"][0] + W / 2) / s, (meta["spawn"][2] + D / 2) / s
dr.rectangle([x - 5, y - 5, x + 5, y + 5], fill=(0, 200, 60))
if len(sys.argv) > 5:
    cx, cz, half = float(sys.argv[3]), float(sys.argv[4]), float(sys.argv[5])
    im = im.crop((int((cx - half + W / 2) / s), int((cz - half + D / 2) / s), int((cx + half + W / 2) / s), int((cz + half + D / 2) / s)))
    im = im.resize((1100, 1100), Image.LANCZOS)
else:
    k = 1300 / max(im.size)
    im = im.resize((int(im.size[0] * k), int(im.size[1] * k)), Image.LANCZOS)
im.save(sys.argv[2])
print(im.size)
