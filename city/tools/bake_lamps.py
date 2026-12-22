"""Bakes the light of every street lamp of a real city into one small picture,
assets/maps/<city>/lamps.png, so that at night the whole city has its pools
of warm light on the streets and up the walls for the price of one texture
read (ground.gdshader, shell.gdshader), with no real light at all.

Each pixel covers two pixels of the city's paint (2.4 m):
  R   how much lamp light reaches the ground there (square root of it)
  G,B the way to the lamps from there (x and z of the direction to the
      light, 0.5 = none), so walls that face a lamp are lit, walls that turn
      their back are not, and the setts keep their relief.
Buildings stop the light: a lamp does not shine into the next street.

The lit shop windows throw their light on the pavement too: which bays are
shops, and open, is worked out with the same hash as the facade's paint
(Facades.chance in scripts/world/facades.gd, chance() in facade.gdshaderinc).

The lamps are the ones tools/osm_city.py placed (map.json + city.bin), so
run this after baking a city, then tools/import_settings.py.

    python3 tools/bake_lamps.py            # every city
    python3 tools/bake_lamps.py oran
"""
import gzip
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
MAPS = os.path.join(HERE, "..", "assets", "maps")

LAMP_H = 5.0     # a lamp's head above the street
REACH = 22.0     # its light is gone this far away
WALL_PX = 0.6    # metres per pixel of the picture of the walls that stop light
STEP = 0.9       # metres between two tests along a ray
BAY = 3.1        # a facade's bay (facades.gd)
NO_SHOPS = (4, 6, 7)  # the styles without shops: casbah, hotel, depot (Facades.STYLE_NAMES)
M32 = 0xFFFFFFFF


def chance(b: int, face: int, bay_i: int, floor_i: int, salt: int) -> float:
    """Facades.chance(): a number in [0, 1) for one window or shop and one purpose."""
    k = ((b * 73856093) & M32) ^ ((face * 19349663) & M32) ^ (((bay_i + 64) * 83492791) & M32) \
        ^ (((floor_i + 8) * 2654435761) & M32) ^ ((salt * 97531) & M32)
    k ^= k >> 16
    k = (k * 0x7feb352d) & M32
    k ^= k >> 15
    k = (k * 0x846ca68b) & M32
    k ^= k >> 16
    return (k & 0xFFFFFF) / 16777216.0


def bake(city: str) -> None:
    folder = os.path.join(MAPS, city)
    m = json.load(open(os.path.join(folder, "map.json")))
    data = gzip.open(os.path.join(folder, "city.bin")).read()

    def floats(at) -> np.ndarray:
        return np.frombuffer(data, dtype="<f4", count=int(at[1]) // 4, offset=int(at[0]))

    width, depth = m["size"]
    texel = m["texel"] * 2.0
    nx, nz = int(round(width / texel)), int(round(depth / texel))
    sx, sz = width / nx, depth / nz

    # the walls, seen from above
    wx, wz = int(width / WALL_PX), int(depth / WALL_PX)
    walls_im = Image.new("L", (wx, wz), 0)
    draw = ImageDraw.Draw(walls_im)
    cell = m["bcell"]
    for c in m["collision"]:
        f = floats(c["f"]).reshape(-1, 3, 3)
        ox = (c["cell"][0] + 0.5) * cell
        oz = (c["cell"][1] + 0.5) * cell
        px = (f[:, :, 0] + ox) / WALL_PX
        pz = (f[:, :, 2] + oz) / WALL_PX
        for t in range(len(f)):
            pts = [(float(px[t, k]), float(pz[t, k])) for k in range(3)]
            draw.line(pts + pts[:1], fill=255, width=2)
    walls = np.asarray(walls_im) > 0

    props = floats(m["props"]).reshape(-1, 6)
    lamps = []  # x, z, height, strength, reach
    for kind, x, _y, z, yaw, _seed in props:
        if int(kind) == 1:
            lamps.append((x + math.sin(yaw), z + math.cos(yaw), LAMP_H, 1.0, REACH))
        elif int(kind) == 3:  # a palm wrapped in strings of lights
            lamps.append((x, z, 3.0, 0.45, 10.0))

    # the shops whose windows are lit (as facade.gdshaderinc decides it)
    shops = 0
    stride = int(m["walls"]["stride"])
    for at in m["walls"]["cells"].values():
        for w in floats(at).reshape(-1, stride):
            left, right = np.array(w[0:2], np.float64), np.array(w[2:4], np.float64)
            length = float(np.hypot(*(right - left)))
            if length < 0.5 or w[13] < 0.5 or w[6] <= 0.0 or int(w[8]) % 8 in NO_SHOPS:
                continue
            d = (right - left) / length
            out = np.array([-d[1], d[0]])
            nb = max(1, int(math.floor(length / BAY + 0.5)))
            bw = length / nb
            if bw < 2.2:
                continue
            b, face = int(w[11]), int(w[12])
            for k in range(nb):
                if chance(b, face, k, -1, 11) < 0.42:
                    continue  # a door or a closed roller shutter
                is_open = chance(b, face, k, -1, 14)
                if is_open < 0.15:
                    continue
                at_xz = left + d * (k + 0.5) * bw + out * 1.3
                lamps.append((at_xz[0], at_xz[1], 2.2, 0.5 * (0.55 + 0.45 * is_open), 7.5))
                shops += 1

    light = np.zeros((nz, nx), np.float32)
    to_x = np.zeros((nz, nx), np.float32)
    to_z = np.zeros((nz, nx), np.float32)
    for lx, lz, h, strength, reach in lamps:
        gx, gz = lx + width / 2, lz + depth / 2
        r = int(math.ceil(reach / min(sx, sz)))
        cx, cz = int(gx / sx), int(gz / sz)
        x0, x1 = max(0, cx - r), min(nx, cx + r + 1)
        z0, z1 = max(0, cz - r), min(nz, cz + r + 1)
        if x0 >= x1 or z0 >= z1:
            continue
        tx = (np.arange(x0, x1) + 0.5) * sx
        tz = (np.arange(z0, z1) + 0.5) * sz
        dx = tx[None, :] - gx
        dz = tz[:, None] - gz
        dist = np.sqrt(dx * dx + dz * dz)
        fade = 1.0 - np.clip((dist - reach * 0.6) / (reach * 0.4), 0.0, 1.0)
        fade = fade * fade * (3.0 - 2.0 * fade)
        e = strength * h ** 3 / (dist * dist + h * h) ** 1.5 * fade
        # is there a wall between the lamp and this piece of ground? (the
        # last 1.5 m are not tested: a wall must not shade its own face)
        seen = np.ones_like(e, dtype=bool)
        steps = int(reach / STEP)
        for k in range(1, steps + 1):
            s = k * STEP
            t = np.minimum(s, np.maximum(dist - 1.5, 0.0)) / np.maximum(dist, 0.001)
            qx = np.clip(((gx + dx * t) / WALL_PX).astype(np.int32), 0, wx - 1)
            qz = np.clip(((gz + dz * t) / WALL_PX).astype(np.int32), 0, wz - 1)
            seen &= ~walls[qz, qx]
        e = np.where(seen, e, 0.0)
        length = np.sqrt(dist * dist + h * h)
        light[z0:z1, x0:x1] += e
        to_x[z0:z1, x0:x1] += e * (-dx / length)
        to_z[z0:z1, x0:x1] += e * (-dz / length)

    # soften the edges of the shadows a little
    def blur(a: np.ndarray) -> np.ndarray:
        p = np.pad(a, 1, mode="edge")
        return (p[:-2, :-2] + p[:-2, 2:] + p[2:, :-2] + p[2:, 2:] + 2 * (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) + 4 * p[1:-1, 1:-1]) / 16.0

    light, to_x, to_z = blur(light), blur(to_x), blur(to_z)
    safe = np.maximum(light, 1e-5)
    rgb = np.dstack([
        np.sqrt(np.clip(light, 0.0, 1.0)) * 255.0,
        (np.clip(to_x / safe, -1.0, 1.0) * 0.5 + 0.5) * 255.0,
        (np.clip(to_z / safe, -1.0, 1.0) * 0.5 + 0.5) * 255.0,
    ])
    rgb[light < 1e-4, 1:] = 127.5
    out = os.path.join(folder, "lamps.png")
    Image.fromarray(np.round(rgb).astype(np.uint8), "RGB").save(out, optimize=True)
    print("%s: %d lamps, %d lit shops, %dx%d, %d KB, %.1f%% of the ground lit" % (city, len(lamps) - shops, shops, nx, nz, os.path.getsize(out) // 1024, 100.0 * float((light > 0.02).mean())))


if __name__ == "__main__":
    for name in sys.argv[1:] or sorted(os.listdir(MAPS)):
        if os.path.exists(os.path.join(MAPS, name, "map.json")):
            bake(name)
