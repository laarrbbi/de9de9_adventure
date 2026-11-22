"""Turns the downloaded Poly Haven files (tools/fetch_assets.py) into the
game's textures in assets/real/:

- skies: each photo sky has its sun taken out (the game draws its own sun,
  where the game's sun is), is scaled to a common brightness and saved as an
  8-bit panorama, light for phones. sky_photos.gd keeps each sky's brightness
  and where its sun was, so the game can turn the sky to match its sun (scripts/world/sky_photos.gd).
- materials: colour, normal (OpenGL) and AO/rough/metal maps, 1k, copied as
  they are.

    python3 tools/prepare_assets.py /tmp/ph/raw
    python3 tools/import_settings.py   # mipmaps, phone compression
"""
import math
import os
import shutil
import sys

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "real")

# How bright the middle of each sky should be, before tonemapping.
SKY_LEVEL = {"morning": 0.9, "noon": 1.0, "afternoon": 1.0, "late": 0.9, "sunset": 0.7, "dusk": 0.3, "night": 0.05}
LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)


def srgb(x: np.ndarray) -> np.ndarray:
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


def prepare_sky(src: str, name: str) -> dict:
    im = cv2.imread(src, cv2.IMREAD_ANYDEPTH | cv2.IMREAD_COLOR)[:, :, ::-1].astype(np.float32)
    h, w, _ = im.shape
    lum = im @ LUMA
    y, x = np.unravel_index(np.argmax(lum), lum.shape)
    u, v = (x + 0.5) / w, (y + 0.5) / h
    sun_phi = (u - 0.5) * 2 * math.pi
    sun_el = (0.5 - v) * math.pi
    # angle of every pixel from the sun
    vs, us = np.mgrid[0:h, 0:w]
    phi = ((us + 0.5) / w - 0.5) * 2 * math.pi
    el = (0.5 - (vs + 0.5) / h) * math.pi
    d = np.stack([np.sin(phi) * np.cos(el), np.sin(el), -np.cos(phi) * np.cos(el)], -1)
    s = np.array([math.sin(sun_phi) * math.cos(sun_el), math.sin(sun_el), -math.cos(sun_phi) * math.cos(sun_el)])
    ang = np.degrees(np.arccos(np.clip(d @ s, -1, 1)))
    sky = lum[: h // 2]
    has_sun = lum.max() > 50 * np.percentile(sky, 99.9)
    if has_sun:
        # Near the sun, dim the light by angle only (the same for every pixel
        # at that angle, so clouds keep their shapes and there is no edge),
        # down to a soft glow that grows from the sky 16° away.
        r = 16.0
        bins = np.arange(0.0, r + 0.5, 0.25)
        idx = np.clip(np.digitize(ang, bins) - 1, 0, len(bins) - 1)
        near = ang < r + 0.5
        prof = np.array([np.median(lum[near & (idx == i)]) if np.any(near & (idx == i)) else 0.0 for i in range(len(bins))])
        prof = np.maximum.accumulate(prof[::-1])[::-1]  # never darker towards the sun
        edge = prof[-2]
        want = edge * (1.0 + 1.5 * np.clip(1.0 - bins / r, 0.0, 1.0) ** 2)
        gain = np.minimum(1.0, want / np.maximum(prof, 1e-6))
        g = np.interp(ang, bins, gain, right=1.0)
        im = im * g[..., None]
        lum = im @ LUMA
        # and the last sparkles of the lens: no pixel brighter than the glow
        cap = np.interp(ang, bins, want, right=1e9) * (1.05 + 20.0 * (ang / r) ** 4)
        im = im * np.minimum(1.0, cap / np.maximum(lum, 1e-6))[..., None]
        lum = im @ LUMA
    mid = float(np.median(lum[: h // 2]))
    im = im * (SKY_LEVEL[name] / mid)
    top = float(np.percentile(im[: h // 2] @ LUMA, 99.95)) * 1.15
    ldr = (srgb(im / top) * 255.0 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(OUT, f"sky_{name}.png"), ldr[:, :, ::-1])
    # the colour of the haze: the sky just above the horizon, all around
    band = im[int(h * 0.475): int(h * 0.497)].reshape(-1, 3).mean(0)
    print(f"sky {name}: sun {'%.1f' % math.degrees(sun_el)}° at {'%.1f' % math.degrees(sun_phi)}°, energy {top:.2f}")
    return {"energy": round(top, 4), "sun_phi": round(sun_phi, 4), "horizon": [round(float(c), 4) for c in band]}


def main() -> None:
    raw = sys.argv[1] if len(sys.argv) > 1 else "/tmp/ph/raw"
    os.makedirs(OUT, exist_ok=True)
    skies = {}
    for name in SKY_LEVEL:
        skies[name] = prepare_sky(os.path.join(raw, f"sky_{name}.hdr"), name)
    with open(os.path.join(HERE, "..", "scripts", "world", "sky_photos.gd"), "w") as f:
        f.write("# Made by tools/prepare_assets.py: for each photo sky, how bright it is,\n"
                "# where its sun was (radians around the horizon) and its haze colour.\n"
                "class_name SkyPhotos\n\nconst SKIES := {\n")
        for name, d in skies.items():
            hz = d["horizon"]
            f.write(f'\t"{name}": {{"energy": {d["energy"]}, "sun_phi": {d["sun_phi"]}, "horizon": Color({hz[0]}, {hz[1]}, {hz[2]})}},\n')
        f.write("}\n")
    for fn in sorted(os.listdir(raw)):
        if not fn.endswith(".jpg"):
            continue
        dst = os.path.join(OUT, fn)
        shutil.copyfile(os.path.join(raw, fn), dst)
    print("materials:", len([f for f in os.listdir(OUT) if f.endswith(".jpg")]))


if __name__ == "__main__":
    main()
