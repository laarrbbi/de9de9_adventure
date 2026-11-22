"""Builds a city's real map for the game from OpenStreetMap and elevation data.

For each city (see tools/osm_cities.py) it writes assets/maps/<city>/:
  map.json    sizes, places, landmarks, markers, and where each block of
              numbers sits in city.bin
  city.bin    numbers: the height of the ground on a grid, the ground's
              mesh, every building as a mesh ready to draw (walls with what
              the facade shader needs, roofs), their collision, the street
              walls that get close-up details, palms, lamps and trees
  paint.png   what is on the ground, about 1.6 m per pixel: R how far from
              the edge of a road (128 = the kerb), G how far from a road's
              centre line, B how far from the edge of a walkway or stairs,
              A how far from the coast (128 = the quay's edge)
  cover.png   coarser: R parks and gardens, G how built-up it is
  roads.json  the streets as a graph (for traffic, people and street names)

How to get the raw data (about 300 MB, not kept in the repository):
  curl -L -o algeria.osm.pbf https://huggingface.co/datasets/NoeFlandre/osm-geofabrik-raw-pbf-extracts/resolve/main/algeria-latest.osm.pbf
  (a mirror of download.geofabrik.de/africa/algeria-latest.osm.pbf)
  python3 city/tools/osm_city.py /tmp/osm alger      # cuts the city out with
                                                     # `osmium`, then builds
Map data (c) OpenStreetMap contributors, ODbL. Elevation: Mapzen terrain
tiles (SRTM and others) on AWS Open Data.
"""
import hashlib
import io
import json
import math
import os
import subprocess
import sys
import urllib.request

import cv2
import mapbox_earcut
import numpy as np
from PIL import Image
from shapely import STRtree, points
from shapely.geometry import LineString, Point, Polygon, box
from shapely.geometry.polygon import orient
from shapely.ops import polygonize, unary_union

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from osm_cities import CITIES, STYLE_IDS  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "maps")

CELL = 8.0           # metres between two heights of the ground
CHUNK = 32           # the ground is drawn in chunks of 32 x 32 cells (256 m)
BCELL = 256.0        # buildings are drawn in cells this big
WCELL = 96.0         # close-up details come in by cells this big
FLOOR_H = 3.2
GROUND_H = 4.2
SDF_RANGE = 12.0     # metres coded by 127 steps in the paint's R, B, A
CENTRE_RANGE = 8.0

# Width of a road by kind [two-way, one-way], metres.
WIDTHS = {
    "motorway": (14, 9), "trunk": (13, 9), "primary": (12, 8), "secondary": (10.5, 7.5), "tertiary": (9, 6.5),
    "unclassified": (7.5, 5.5), "residential": (7, 5), "living_street": (5.5, 4.5), "service": (4.5, 4),
    "motorway_link": (7, 6), "trunk_link": (7, 6), "primary_link": (7, 6), "secondary_link": (6.5, 5.5), "tertiary_link": (6, 5),
}
WALKS = {"pedestrian": 7.0, "footway": 2.6, "steps": 2.8, "path": 2.0}
MAJOR = ("motorway", "trunk", "primary", "secondary", "tertiary")
NO_SHOPS = ("mosque", "church", "cathedral", "school", "university", "hospital", "government", "public", "civic", "train_station",
            "industrial", "warehouse", "shed", "garage", "garages", "hut", "roof", "hangar", "kiosk", "service", "stadium", "college")
LOW = ("shed", "garage", "garages", "hut", "roof", "hangar", "kiosk", "service", "warehouse", "industrial")


def rnd01(*key) -> float:
    h = hashlib.md5(repr(key).encode()).digest()
    return int.from_bytes(h[:4], "little") / 2 ** 32


class Blob:
    """city.bin: arrays appended one after the other; map.json keeps where."""

    def __init__(self):
        self.parts = []
        self.size = 0

    def add(self, arr: np.ndarray) -> list:
        data = np.ascontiguousarray(arr).tobytes()
        pad = (-len(data)) % 4
        off = self.size
        self.parts.append(data + b"\0" * pad)
        self.size += len(data) + pad
        return [off, len(data)]

    def save(self, path: str) -> None:
        # gzipped: a third of the size in the repository and the app
        import gzip
        with gzip.GzipFile(path, "wb", compresslevel=9, mtime=0) as f:
            for p in self.parts:
                f.write(p)


class City:
    def __init__(self, name: str, raw: str):
        self.name = name
        self.cfg = CITIES[name]
        self.raw = raw
        lat0, lon0 = self.cfg["centre"]
        self.lat0, self.lon0 = lat0, lon0
        phi = math.radians(lat0)
        self.ky = 111132.92 - 559.82 * math.cos(2 * phi) + 1.175 * math.cos(4 * phi)
        self.kx = 111412.84 * math.cos(phi) - 93.5 * math.cos(3 * phi)
        cw, cd = self.cfg["chunks"]  # how many 256 m chunks east-west, north-south
        self.W, self.D = cw * CHUNK * CELL, cd * CHUNK * CELL
        self.nx, self.nz = cw * CHUNK + 1, cd * CHUNK + 1
        self.texel = max(self.W, self.D) / 4096.0
        self.texel = max(1.0, math.ceil(self.texel * 20) / 20)
        self.tw, self.th = int(round(self.W / self.texel)), int(round(self.D / self.texel))
        self.blob = Blob()
        self.meta = {"id": name, "size": [self.W, self.D], "texel": self.texel, "cell": CELL, "chunk": CHUNK,
                     "grid": [self.nx, self.nz], "centre": [lat0, lon0], "credits": "Map data (c) OpenStreetMap contributors"}

    # --- coordinates ------------------------------------------------------------
    def xz(self, lon: float, lat: float) -> tuple:
        return ((lon - self.lon0) * self.kx, -(lat - self.lat0) * self.ky)

    def lonlat(self, x: float, z: float) -> tuple:
        return (self.lon0 + x / self.kx, self.lat0 - z / self.ky)

    def ring(self, coords) -> np.ndarray:
        a = np.asarray(coords, dtype=np.float64)[:, :2]
        return np.stack([(a[:, 0] - self.lon0) * self.kx, -(a[:, 1] - self.lat0) * self.ky], 1)

    def inside(self, x: float, z: float, margin: float = 0.0) -> bool:
        return abs(x) < self.W / 2 - margin and abs(z) < self.D / 2 - margin

    def bbox(self, margin_m: float = 0.0) -> tuple:
        w, d = self.W / 2 + margin_m, self.D / 2 + margin_m
        lon_a, lat_a = self.lonlat(-w, d)
        lon_b, lat_b = self.lonlat(w, -d)
        return (lon_a, lat_a, lon_b, lat_b)

    # --- raw data -----------------------------------------------------------------
    def load(self) -> None:
        pbf = os.path.join(self.raw, self.name + ".osm.pbf")
        gj = os.path.join(self.raw, self.name + ".geojson")
        b = self.bbox(250)
        stamp = os.path.join(self.raw, self.name + ".bbox")
        want = "%.5f,%.5f,%.5f,%.5f" % b
        if not os.path.exists(gj) or not os.path.exists(stamp) or open(stamp).read() != want:
            src = os.path.join(self.raw, "algeria.osm.pbf")
            subprocess.run(["osmium", "extract", "-b", want, src, "-o", pbf, "--overwrite"], check=True)
            subprocess.run(["osmium", "export", pbf, "-o", gj, "--overwrite", "-f", "geojson"], check=True)
            open(stamp, "w").write(want)
        feats = json.load(open(gj))["features"]
        self.lines, self.areas, self.pts = [], [], []
        for f in feats:
            g, p = f["geometry"], f["properties"]
            if g["type"] == "LineString":
                self.lines.append((p, self.ring(g["coordinates"])))
            elif g["type"] == "MultiPolygon":
                for poly in g["coordinates"]:
                    self.areas.append((p, self.ring(poly[0])))
            elif g["type"] == "Point":
                self.pts.append((p, self.xz(*g["coordinates"][:2])))
        print(self.name, "features:", len(self.lines), "lines,", len(self.areas), "areas,", len(self.pts), "points")

    def find(self, name: str):
        """Centre and outline of the thing with this name (areas first)."""
        for p, r in self.areas:
            if name in (p.get("name"), p.get("name:fr"), p.get("name:en")):
                return r.mean(0), r
        for p, pt in self.pts:
            if name in (p.get("name"), p.get("name:fr"), p.get("name:en")):
                return np.array(pt), None
        for p, r in self.lines:
            if name in (p.get("name"), p.get("name:fr"), p.get("name:en")):
                return r[len(r) // 2], None
        raise KeyError("not in the map data: " + name)

    def where(self, at) -> np.ndarray:
        """A place given as "osm:Name", [lat, lon] or {"xz": [x, z]}."""
        if isinstance(at, str):
            return self.find(at[4:] if at.startswith("osm:") else at)[0]
        if isinstance(at, dict):
            return np.array(at["xz"], dtype=np.float64)
        return np.array(self.xz(at[1], at[0]))

    # --- roads ------------------------------------------------------------------------
    def roads(self) -> None:
        self.drive, self.walk = [], []
        for p, r in self.lines:
            k = p.get("highway")
            if not k or p.get("area") == "yes" or len(r) < 2:
                continue
            if p.get("access") in ("private", "no") and k == "service":
                continue
            bridge = p.get("bridge") not in (None, "no")
            tunnel = p.get("tunnel") not in (None, "no")
            name = p.get("name:fr") or p.get("name") or ""
            if k in WIDTHS:
                if k == "service" and p.get("service") in ("parking_aisle", "driveway", "drive-through"):
                    continue
                oneway = p.get("oneway") in ("yes", "1", "true") or p.get("junction") == "roundabout" or k == "motorway"
                w = WIDTHS[k][1 if oneway else 0]
                try:
                    lanes = int(p.get("lanes", "0"))
                    if lanes >= 1:
                        w = max(w if lanes > 1 else 4.0, min(lanes * 3.3 + 1.0, 18.0))
                except ValueError:
                    pass
                self.drive.append({"k": k, "w": float(w), "o": oneway, "n": name, "p": r, "bridge": bridge, "tunnel": tunnel})
            elif k in WALKS:
                self.walk.append({"k": k, "w": WALKS[k], "n": name, "p": r, "bridge": bridge, "tunnel": tunnel})
        self.squares = [r for p, r in self.areas if p.get("highway") == "pedestrian" or p.get("place") == "square"]
        print("roads:", len(self.drive), "to drive,", len(self.walk), "to walk,", len(self.squares), "squares")

    # --- pictures of the map ------------------------------------------------------
    def px(self, pts: np.ndarray, scale: float) -> np.ndarray:
        """World (x, z) to pixels of a picture `scale` m per pixel, fixed point << 4."""
        q = np.empty_like(pts)
        q[:, 0] = (pts[:, 0] + self.W / 2) / scale
        q[:, 1] = (pts[:, 1] + self.D / 2) / scale
        return np.round(q * 16).astype(np.int32)

    def draw_lines(self, items, scale: float, size: tuple, width_of=None, value: int = 255) -> np.ndarray:
        img = np.zeros((size[1], size[0]), np.uint8)
        for it in items:
            w = width_of(it) if width_of else 0.0
            cv2.polylines(img, [self.px(it["p"], scale)], False, value, max(1, int(round(w / scale))), cv2.LINE_AA, 4)
        return img

    def sdf(self, mask: np.ndarray, scale: float, out_size: tuple) -> np.ndarray:
        """Metres to the edge of the white shape (negative inside), at out_size."""
        inside = (mask > 127).astype(np.uint8)
        d_out = cv2.distanceTransform(1 - inside, cv2.DIST_L2, 5)
        d_in = cv2.distanceTransform(inside, cv2.DIST_L2, 5)
        sd = (d_out - d_in) * scale
        sd = np.clip(sd, -SDF_RANGE * 1.5, SDF_RANGE * 1.5)
        # the mask's pixels make stair steps along slanted edges: smooth
        # them out of the distances before shrinking
        sd = cv2.GaussianBlur(sd, (0, 0), 1.3)
        return cv2.resize(sd, out_size, interpolation=cv2.INTER_AREA)

    def land_polygon(self):
        """The land inside the map: its box cut by the coastline (in OSM the
        land is on the left of a coastline's direction)."""
        frame = box(-self.W / 2 - 200, -self.D / 2 - 200, self.W / 2 + 200, self.D / 2 + 200)
        coast = [LineString(r) for p, r in self.lines if p.get("natural") == "coastline"]
        if not coast:
            return frame
        merged = unary_union(coast + [frame.boundary])
        land = []
        for piece in polygonize(merged):
            rp = piece.representative_point()
            best = None
            for line in coast:
                d = line.distance(rp)
                if best is None or d < best[0]:
                    best = (d, line)
            line = best[1]
            s = line.project(rp)
            a = np.array(line.interpolate(max(0.0, s - 1.0)).coords[0])
            b = np.array(line.interpolate(min(line.length, s + 1.0)).coords[0])
            d = b - a
            v = np.array(rp.coords[0]) - a
            # left of a->b seen on a map (x east, north up): with z = -north
            # the cross product's sign flips
            if d[0] * v[1] - d[1] * v[0] < 0:
                land.append(piece)
        out = unary_union(land) if land else frame
        extra = [Polygon(r).buffer(0) for p, r in self.areas if p.get("man_made") in ("pier", "breakwater", "quay") and len(r) >= 4]
        extra += [LineString(r).buffer(4.0) for p, r in self.lines if p.get("man_made") in ("pier", "breakwater", "groyne") and len(r) >= 2
                  and not np.allclose(r[0], r[-1])]
        return unary_union([out] + extra)

    def paint(self) -> None:
        s2 = self.texel / 2
        big = (self.tw * 2, self.th * 2)
        out = (self.tw, self.th)
        flat = [r for r in self.drive if not r["bridge"] and not r["tunnel"]]
        road = self.draw_lines(flat, s2, big, lambda r: r["w"])
        self.sd_road = self.sdf(road, s2, out)
        centre_items = [r for r in flat if not r["o"] and r["w"] >= 6.5 and r["k"] != "service"]
        centre = self.draw_lines(centre_items, s2, big)
        d_centre = cv2.distanceTransform((centre < 100).astype(np.uint8), cv2.DIST_L2, 5) * s2
        d_centre = cv2.resize(np.minimum(d_centre, CENTRE_RANGE * 1.5), out, interpolation=cv2.INTER_AREA)
        walk = self.draw_lines([r for r in self.walk if not r["tunnel"]], s2, big, lambda r: r["w"])
        for r in self.squares:
            cv2.fillPoly(walk, [self.px(r, s2)], 255, cv2.LINE_AA, 4)
        self.sd_walk = self.sdf(walk, s2, out)
        steps = self.draw_lines([r for r in self.walk if r["k"] == "steps"], s2, big, lambda r: r["w"] + 1.0)
        self.steps = cv2.resize(steps, out, interpolation=cv2.INTER_AREA)
        self.land = self.land_polygon()
        land = np.zeros((big[1], big[0]), np.uint8)
        polys = [self.land] if self.land.geom_type == "Polygon" else list(self.land.geoms)
        for poly in polys:
            cv2.fillPoly(land, [self.px(np.asarray(poly.exterior.coords), s2)], 255, cv2.LINE_AA, 4)
            for hole in poly.interiors:
                cv2.fillPoly(land, [self.px(np.asarray(hole.coords), s2)], 0, cv2.LINE_AA, 4)
        self.sd_land = self.sdf(land, s2, out)

        def code(sd):
            return np.clip(128.0 + sd / SDF_RANGE * 127.0, 0, 255).astype(np.uint8)

        rgba = np.dstack([code(self.sd_road), np.clip(d_centre / CENTRE_RANGE * 255.0, 0, 255).astype(np.uint8), code(self.sd_walk), code(self.sd_land)])
        Image.fromarray(rgba, "RGBA").save(os.path.join(self.dir, "paint.png"), optimize=True)
        self.meta["paint"] = [self.tw, self.th]

    def sample(self, img: np.ndarray, x, z, scale: float):
        """The value of a picture of the map at world points (nearest pixel)."""
        u = np.clip(((np.asarray(x) + self.W / 2) / scale).astype(np.int32), 0, img.shape[1] - 1)
        v = np.clip(((np.asarray(z) + self.D / 2) / scale).astype(np.int32), 0, img.shape[0] - 1)
        return img[v, u]

    # --- the ground's height ------------------------------------------------------------
    def dem(self) -> np.ndarray:
        """Heights (m) at the grid's points, from terrain tiles."""
        zoom = 13
        n = 2 ** zoom

        def tile_xy(lon, lat):
            x = (lon + 180.0) / 360.0 * n
            y = (1.0 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2.0 * n
            return x, y

        lon_a, lat_a, lon_b, lat_b = self.bbox(300)
        x0, y1 = tile_xy(lon_a, lat_a)
        x1, y0 = tile_xy(lon_b, lat_b)
        tx0, tx1, ty0, ty1 = int(x0), int(x1), int(y0), int(y1)
        cache = os.path.join(self.raw, "dem")
        os.makedirs(cache, exist_ok=True)
        mosaic = np.zeros(((ty1 - ty0 + 1) * 256, (tx1 - tx0 + 1) * 256), np.float32)
        for ty in range(ty0, ty1 + 1):
            for tx in range(tx0, tx1 + 1):
                path = os.path.join(cache, f"{zoom}_{tx}_{ty}.png")
                if not os.path.exists(path):
                    url = f"https://elevation-tiles-prod.s3.amazonaws.com/terrarium/{zoom}/{tx}/{ty}.png"
                    req = urllib.request.Request(url, headers={"User-Agent": "de9de9-city-maps"})
                    with urllib.request.urlopen(req, timeout=60) as r, open(path, "wb") as f:
                        f.write(r.read())
                im = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
                h = im[:, :, 0] * 256.0 + im[:, :, 1] + im[:, :, 2] / 256.0 - 32768.0
                mosaic[(ty - ty0) * 256:(ty - ty0 + 1) * 256, (tx - tx0) * 256:(tx - tx0 + 1) * 256] = h
        gx = np.linspace(-self.W / 2, self.W / 2, self.nx)
        gz = np.linspace(-self.D / 2, self.D / 2, self.nz)
        lon = self.lon0 + gx / self.kx
        lat = self.lat0 - gz / self.ky
        px = ((lon + 180.0) / 360.0 * n - tx0) * 256.0 - 0.5
        py = ((1.0 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2.0 * n - ty0) * 256.0 - 0.5
        mx, my = np.meshgrid(px.astype(np.float32), py.astype(np.float32))
        return cv2.remap(mosaic, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)

    def heights(self) -> None:
        size = (self.nx, self.nz)
        h = np.maximum(self.dem(), 0.0)
        h = cv2.GaussianBlur(h, (0, 0), self.cfg.get("smooth", 20.0) / CELL)
        # Streets are level from side to side: the ground near a street takes
        # the street's height (itself smoothed along the street), and goes
        # back to the hill's own shape 40 m away.
        flat = [r for r in self.drive + self.walk if not r["bridge"] and not r["tunnel"]]
        mask = self.draw_lines(flat, CELL, size, lambda r: max(r["w"], CELL)) > 60
        for r in self.squares:
            sq = np.zeros((self.nz, self.nx), np.uint8)
            cv2.fillPoly(sq, [self.px(r, CELL)], 255, cv2.LINE_8, 4)
            mask |= sq > 0
        m = mask.astype(np.float32)
        hr = h * m
        for _ in range(self.cfg.get("street_smooth", 5)):
            num = cv2.blur(hr * m, (3, 3))
            den = cv2.blur(m, (3, 3))
            hr = np.where(mask, num / np.maximum(den, 1e-6), 0.0)
        dist, labels = cv2.distanceTransformWithLabels((~mask).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
        lut = np.zeros(int(labels.max()) + 1, np.float32)
        lut[labels[mask]] = hr[mask]
        near = lut[labels]
        t = np.clip((dist * CELL - 6.0) / 34.0, 0.0, 1.0)
        t = t * t * (3 - 2 * t)
        h = near * (1 - t) + h * t
        # A gorge cut by a river (Constantine): the ground drops steeply to
        # the river along the canyon's line.
        gorge = self.cfg.get("gorge")
        if gorge:
            line = [r for p, r in self.lines if gorge["osm"] in (p.get("name"), p.get("name:fr"), p.get("name:en"))]
            line += [r for p, r in self.lines if p.get("waterway") == "river" and gorge.get("rivers", True)]
            canyon = np.zeros((self.nz, self.nx), np.uint8)
            for r in line[:1] if not gorge.get("rivers", True) else line:
                cv2.polylines(canyon, [self.px(r, CELL)], False, 255, 1, cv2.LINE_8, 4)
            d = cv2.distanceTransform((canyon == 0).astype(np.uint8), cv2.DIST_L2, 5) * CELL
            # only where the river really runs between high banks
            rim = cv2.dilate(h, np.ones((9, 9), np.uint8)) - h
            deep = np.clip(rim / 25.0, 0.0, 1.0)
            deep = cv2.GaussianBlur(cv2.dilate(deep, np.ones((7, 7), np.uint8)), (0, 0), 3.0)
            t = np.clip(1.0 - d / (gorge["half"] * 2.2), 0.0, 1.0)
            cut = gorge["depth"] * t * t * (3 - 2 * t) * deep
            h = h - cut
        # Landmarks stand on level ground.
        gx, gz = np.meshgrid(np.linspace(-self.W / 2, self.W / 2, self.nx), np.linspace(-self.D / 2, self.D / 2, self.nz))
        for lm in self.landmarks:
            if "ramp_ends" in lm:
                a, b = lm["ramp_ends"]
                ab = b - a
                L2 = float(ab @ ab)
                t = np.clip(((gx - a[0]) * ab[0] + (gz - a[1]) * ab[1]) / L2, 0.0, 1.0)
                d = np.hypot(gx - (a[0] + ab[0] * t), gz - (a[1] + ab[1] * t))
                ha = float(h[min(self.nz - 1, int((a[1] + self.D / 2) / CELL)), min(self.nx - 1, int((a[0] + self.W / 2) / CELL))])
                hb = float(h[min(self.nz - 1, int((b[1] + self.D / 2) / CELL)), min(self.nx - 1, int((b[0] + self.W / 2) / CELL))])
                line = ha + (hb - ha) * t - 0.4
                w = np.clip((d - 12.0) / 14.0, 0.0, 1.0)
                w = w * w * (3 - 2 * w)
                h = line * (1 - w) + h * w
                continue
            pad = lm.get("pad", 0.0)
            if pad <= 0:
                continue
            d = np.hypot(gx - lm["x"], gz - lm["z"])
            base = float(h.flat[np.argmin(d)])
            if "lift" in lm:
                base += lm["lift"]
            t = np.clip((d - pad) / lm.get("pad_blend", 30.0), 0.0, 1.0)
            t = t * t * (3 - 2 * t)
            h = base * (1 - t) + h * t
        h = cv2.GaussianBlur(h, (0, 0), 0.8)
        # The sea: land stays at least `quay` m above the water right up to
        # the coast (the shader cuts the ground at the coastline, a wall goes
        # down to the water); the sea floor is only under open water.
        land = self.sample(self.sd_land, gx, gz, self.texel)
        quay = self.cfg.get("quay", 1.8)
        h = np.where(land < 40.0, np.maximum(h, quay), -6.0)
        self.h = h.astype(np.float32)
        self.meta["heights"] = self.blob.add(self.h)
        self.meta["quay"] = quay
        print("heights: %.0f to %.0f m" % (self.h.min(), self.h.max()))

    def height(self, x, z):
        """The ground's height at world points, as the game computes it."""
        fx = np.clip((np.asarray(x, dtype=np.float64) + self.W / 2) / CELL, 0, self.nx - 1.001)
        fz = np.clip((np.asarray(z, dtype=np.float64) + self.D / 2) / CELL, 0, self.nz - 1.001)
        ix, iz = fx.astype(np.int32), fz.astype(np.int32)
        tx, tz = fx - ix, fz - iz
        h = self.h
        a, b, c, d = h[iz, ix], h[iz, ix + 1], h[iz + 1, ix], h[iz + 1, ix + 1]
        return (a * (1 - tx) + b * tx) * (1 - tz) + (c * (1 - tx) + d * tx) * tz

    def terrain(self) -> None:
        """The ground's mesh: for every chunk, 33 x 33 points (and a lighter
        9 x 9 for far away), placed from the chunk's centre."""
        h = self.h
        gx = np.linspace(-self.W / 2, self.W / 2, self.nx).astype(np.float32)
        gz = np.linspace(-self.D / 2, self.D / 2, self.nz).astype(np.float32)
        dx = np.gradient(h, CELL, axis=1)
        dz = np.gradient(h, CELL, axis=0)
        nrm = np.dstack([-dx, np.ones_like(h), -dz])
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        X, Z = np.meshgrid(gx, gz)
        pos = np.dstack([X, h, Z]).astype(np.float32)
        cw, cd = self.cfg["chunks"]
        hi_v, hi_n, lo_v, lo_n = [], [], [], []
        for cz in range(cd):
            for cx in range(cw):
                sl = (slice(cz * CHUNK, (cz + 1) * CHUNK + 1), slice(cx * CHUNK, (cx + 1) * CHUNK + 1))
                centre = np.array([gx[cx * CHUNK + CHUNK // 2], 0.0, gz[cz * CHUNK + CHUNK // 2]], np.float32)
                p = pos[sl] - centre
                hi_v.append(p.reshape(-1, 3))
                hi_n.append(nrm[sl].reshape(-1, 3))
                lo_v.append(p[::4, ::4].reshape(-1, 3))
                lo_n.append(nrm[sl][::4, ::4].reshape(-1, 3))
        self.meta["terrain"] = {"chunks": [cw, cd], "v": self.blob.add(np.concatenate(hi_v).astype(np.float32)),
                                "n": self.blob.add(np.concatenate(hi_n).astype(np.float32)),
                                "lv": self.blob.add(np.concatenate(lo_v).astype(np.float32)),
                                "ln": self.blob.add(np.concatenate(lo_n).astype(np.float32))}

    # --- places and landmarks ----------------------------------------------------------
    def snap(self, p: np.ndarray, reach: float = 150.0) -> np.ndarray:
        """The spot at the side of the nearest street to p, to stand or stop at."""
        best = None
        for r in self.drive:
            if r["bridge"] or r["tunnel"] or r["k"] in ("motorway", "trunk", "motorway_link", "trunk_link"):
                continue
            pts = r["p"]
            if np.min(np.abs(pts - p).sum(1)) > reach * 3:
                continue
            line = LineString(pts)
            d = line.distance(Point(p))
            if best is None or d < best[0]:
                best = (d, line, r)
        if best is None or best[0] > reach:
            return p
        d, line, r = best
        q = np.array(line.interpolate(line.project(Point(p))).coords[0])
        if d < 1e-3:
            return q
        return q + (p - q) / d * min(d, r["w"] / 2 + 1.5)

    def open_side(self, rect: np.ndarray) -> tuple:
        """Of a footprint's four sides, the one with the most open ground in
        front of it (a square, a wide street): [direction angle, its width]."""
        best = None
        centre = rect.mean(0)
        for i in range(4):
            a, b = rect[i], rect[(i + 1) % 4]
            mid = (a + b) / 2
            n = mid - centre
            n /= max(np.hypot(*n), 1e-6)
            free = 0.0
            for d in np.arange(4.0, 90.0, 2.0):
                q = mid + n * d
                if not self.inside(q[0], q[1]) or self.sample(self.prelim, q[0], q[1], 2.0) > 0:
                    break
                free = d
            score = free * (1.0 + 0.02 * float(np.hypot(*(b - a))))
            if best is None or score > best[0]:
                best = (score, math.atan2(n[0], n[1]), float(np.hypot(*(b - a))))
        return best[1], best[2]

    def places(self) -> None:
        cfg = self.cfg
        # where buildings are, roughly, before any is removed
        self.prelim = np.zeros((int(self.D / 2), int(self.W / 2)), np.uint8)
        for p, r in self.areas:
            if p.get("building") and len(r) >= 4:
                cv2.fillPoly(self.prelim, [self.px(r, 2.0)], 255, cv2.LINE_8, 4)
        self.landmarks = []
        self.landmark_bridges = []
        for src in cfg.get("landmarks", []):
            lm = dict(src)
            if "bridge" in lm:
                # a named bridge: placed on its real span, its deck along the landmark's X
                name = lm.pop("bridge")
                ways = [r for r in self.drive if r["n"] == name]
                if not ways:
                    print("bridge not found:", name)
                    continue
                ends = np.array([q for r in ways for q in (r["p"][0], r["p"][-1])])
                dist = np.hypot(ends[:, None, 0] - ends[None, :, 0], ends[:, None, 1] - ends[None, :, 1])
                i, j = np.unravel_index(np.argmax(dist), dist.shape)
                a, b = ends[i], ends[j]
                lm["x"], lm["z"] = float((a[0] + b[0]) / 2), float((a[1] + b[1]) / 2)
                lm["span"] = round(float(dist[i, j]), 1)
                lm["yaw"] = round(math.atan2(-(b[1] - a[1]), b[0] - a[0]), 4)
                lm["ends"] = [a, b]
                self.landmark_bridges.append(name)
                self.landmarks.append(lm)
                continue
            at = lm.pop("at")
            centre = self.where(at)
            outline = None
            if isinstance(at, str):
                outline = self.find(at.replace("osm:", ""))[1]
            lm["x"], lm["z"] = float(centre[0]), float(centre[1])
            rect = None
            if outline is not None and len(outline) >= 4:
                lm["outline"] = Polygon(outline)
                rect = np.asarray(Polygon(outline).minimum_rotated_rectangle.exterior.coords)[:4]
                c = rect.mean(0)
                lm["x"], lm["z"] = float(c[0]), float(c[1])
            face = lm.pop("face", None)
            want = None
            if face == "open" and rect is not None:
                want, width = self.open_side(rect)
                lm["w"] = round(width, 1)
                lm["d"] = round(float(Polygon(rect).area) / max(width, 1.0), 1)
            elif isinstance(face, (int, float)):
                # a compass bearing: 0 north, 90 east
                want = math.atan2(math.sin(math.radians(face)), -math.cos(math.radians(face)))
                if rect is not None:
                    # line up with the footprint's nearest side
                    best = None
                    for i in range(4):
                        e = rect[(i + 1) % 4] - rect[i]
                        for sgn in (1, -1):
                            a = math.atan2(e[1] * sgn, -e[0] * sgn)
                            diff = abs((a - want + math.pi) % (2 * math.pi) - math.pi)
                            if best is None or diff < best[0]:
                                best = (diff, a, float(np.hypot(*e)))
                    want = best[1]
                    lm["w"] = round(best[2], 1)
                    lm["d"] = round(float(Polygon(rect).area) / max(best[2], 1.0), 1)
            if want is not None:
                # a landmark faces -Z before its yaw
                lm["yaw"] = round(math.atan2(-math.sin(want), -math.cos(want)), 4)
                if "ramp" in lm:
                    # a stepped street going down the way it faces: `at` is
                    # its middle, its origin is its top
                    length = lm.pop("ramp")
                    d = np.array([math.sin(want), math.cos(want)])
                    mid = np.array([lm["x"], lm["z"]])
                    lm["ramp_ends"] = [mid - d * length / 2, mid + d * length / 2]
                    lm["clear_at"] = mid
                    lm["x"], lm["z"] = float(lm["ramp_ends"][0][0]), float(lm["ramp_ends"][0][1])
                    lm["length"] = length
            self.landmarks.append(lm)
        self.place_list = []
        for pl in cfg.get("places", []):
            p = self.where(pl["at"])
            if pl.get("snap", True):
                p = self.snap(p)
            self.place_list.append({"id": pl["id"], "name": pl["name"], "x": float(p[0]), "z": float(p[1])})
        self.markers = []
        for mk in cfg.get("markers", []):
            p = self.snap(self.where(mk["at"]))
            self.markers.append({"kind": mk["kind"], "id": mk["id"], "x": float(p[0]), "z": float(p[1])})

    def finish_places(self) -> None:
        self.own_outlines = [lm["outline"] for lm in self.landmarks if "outline" in lm]
        self.clear_zones = [Point(*(lm["clear_at"] if "clear_at" in lm else (lm["x"], lm["z"]))).buffer(lm["clear"]) for lm in self.landmarks if lm.get("clear", 0) > 0]
        for lm in self.landmarks:
            lm.pop("outline", None)
            if "ends" in lm:
                # a bridge's deck: level with the ground at its two ends
                a, b = lm.pop("ends")
                lm["y"] = round(float((self.height(a[0], a[1]) + self.height(b[0], b[1])) / 2), 2)
                t = np.linspace(0.0, 1.0, 30)
                under = self.height(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                lm["depth"] = round(float(max(lm["y"] - under.min(), 6.0)), 1)
                lm["x"], lm["z"] = round(lm["x"], 2), round(lm["z"], 2)
                continue
            lm["y"] = round(float(self.height(lm["x"], lm["z"])), 2)
            if "ramp_ends" in lm:
                a, b = lm.pop("ramp_ends")
                lm.pop("clear_at", None)
                lm["drop"] = round(float(max(self.height(a[0], a[1]) - self.height(b[0], b[1]), 2.0)), 1)
            lm["x"], lm["z"] = round(lm["x"], 2), round(lm["z"], 2)
        for it in self.place_list + self.markers:
            it["y"] = round(float(self.height(it["x"], it["z"])), 2)
            it["x"], it["z"] = round(it["x"], 2), round(it["z"], 2)
        sp = self.snap(self.where(self.cfg["spawn"]))
        # the car waits on the street next to where Nemla starts
        best = None
        for r in self.drive:
            if r["bridge"] or r["tunnel"] or r["k"] in ("motorway", "trunk", "service"):
                continue
            line = LineString(r["p"])
            d = line.distance(Point(sp))
            if best is None or d < best[0]:
                best = (d, line, r)
        d, line, r = best
        s = line.project(Point(sp))
        a = np.array(line.interpolate(max(0.0, s - 2)).coords[0])
        b = np.array(line.interpolate(min(line.length, s + 2)).coords[0])
        q = np.array(line.interpolate(min(line.length, s + 6)).coords[0])
        dirv = (b - a) / max(np.hypot(*(b - a)), 1e-6)
        right = np.array([-dirv[1], dirv[0]])  # to the right of a->b on the map (z = south)
        car = q + right * (r["w"] / 2 - 1.3)
        yaw = math.atan2(-dirv[0], -dirv[1])
        # Nemla starts on the pavement beside the car, looking along the street
        on = np.array(line.interpolate(s).coords[0])
        sp = on + right * (r["w"] / 2 + 1.0)
        self.meta["spawn_yaw"] = round(yaw, 3)
        self.keep_free = [car, sp] + [np.array([it["x"], it["z"]]) for it in self.place_list + self.markers]
        self.meta["spawn"] = [round(float(sp[0]), 2), round(float(self.height(sp[0], sp[1])), 2), round(float(sp[1]), 2)]
        self.meta["car"] = [round(float(car[0]), 2), round(float(self.height(car[0], car[1])), 2), round(float(car[1]), 2), round(yaw, 3)]
        self.meta["landmarks"] = self.landmarks
        self.meta["places"] = self.place_list
        self.meta["markers"] = self.markers

    # --- buildings ----------------------------------------------------------------------
    def fill_blocks(self, existing: list, keep_clear: list) -> list:
        """Where the map data has streets but no buildings (much of Oran's
        centre, parts of Constantine and Béjaïa), builds the blocks as such
        towns are built: a row of buildings side by side all round each
        block, a courtyard in the middle. Returns [(polygon, floors)]."""
        frame = box(-self.W / 2 + 12, -self.D / 2 + 12, self.W / 2 - 12, self.D / 2 - 12)
        space = [LineString(r["p"]).buffer(r["w"] / 2 + 2.6) for r in self.drive if not r["tunnel"]]
        space += [LineString(r["p"]).buffer(r["w"] / 2 + 0.8) for r in self.walk if not r["tunnel"]]
        space += [Polygon(r).buffer(1.0) for r in self.squares if len(r) >= 4]
        space += [LineString(r).buffer(5.0) for p, r in self.lines if p.get("railway") in ("rail", "tram") and len(r) >= 2]
        for p, r in self.areas:
            if len(r) < 4 or p.get("building"):
                continue
            if p.get("leisure") or p.get("natural") or p.get("man_made") or p.get("military") or p.get("railway") or p.get("aeroway") \
                    or p.get("landuse") in ("grass", "forest", "cemetery", "industrial", "military", "railway", "construction", "brownfield", "harbour",
                                            "port", "meadow", "farmland", "orchard", "quarry", "recreation_ground", "village_green", "religious") \
                    or p.get("amenity") in ("school", "university", "college", "hospital", "parking", "place_of_worship", "bus_station", "fuel", "grave_yard",
                                            "marketplace", "police", "fire_station", "kindergarten"):
                poly = Polygon(r)
                if poly.is_valid and poly.area > 60:
                    space.append(poly)
        space += keep_clear
        free = self.land.intersection(frame).difference(unary_union(space))
        blocks = [g for g in getattr(free, "geoms", [free]) if g.geom_type == "Polygon"]
        tree = STRtree(existing) if existing else None
        lo, hi = self.cfg["floors"]
        out = []
        for bi, blk in enumerate(blocks):
            if not 450.0 <= blk.area <= 26000.0:
                continue
            near = [existing[i] for i in tree.query(blk)] if tree is not None else []
            covered = sum(b.intersection(blk).area for b in near)
            if covered > 0.2 * blk.area:
                continue
            shape = blk.buffer(-0.3)
            if near:
                shape = shape.difference(unary_union([b.buffer(2.5) for b in near]))
            shape = max(getattr(shape, "geoms", [shape]), key=lambda g: g.area, default=None)
            if shape is None or shape.geom_type != "Polygon" or shape.area < 400:
                continue
            c = shape.centroid
            if float(np.ptp(self.height(*np.asarray(shape.exterior.coords).T))) > 22.0:
                continue  # too steep a block: left as a hillside
            shape = orient(shape.simplify(1.5), 1.0)
            if shape.geom_type != "Polygon":
                continue
            depth = 10.5 + rnd01(self.name, "bd", bi) * 4.0
            base_floors = lo + int(rnd01(self.name, "bf", bi) * (hi - lo + 0.999))
            ring = np.asarray(shape.exterior.coords)
            placed = []
            for i in range(len(ring) - 1):
                a, b = ring[i], ring[i + 1]
                L = float(np.hypot(*(b - a)))
                if L < 7.0:
                    continue
                d = (b - a) / L
                inward = np.array([-d[1], d[0]])
                count = max(1, int(round(L / (13.0 + rnd01(self.name, "bl", bi, i) * 7.0))))
                for k in range(count):
                    p0 = a + d * (L * k / count)
                    p1 = a + d * (L * (k + 1) / count)
                    lot = Polygon([p0, p1, p1 + inward * depth, p0 + inward * depth]).intersection(shape)
                    for prev in placed:
                        if lot.is_empty:
                            break
                        if prev.intersects(lot):
                            lot = lot.difference(prev)
                    lot = max(getattr(lot, "geoms", [lot]), key=lambda g: g.area if g.geom_type == "Polygon" else 0.0, default=None)
                    if lot is None or lot.is_empty or lot.geom_type != "Polygon" or lot.area < 45.0:
                        continue
                    lot = lot.simplify(0.3)
                    if lot.geom_type != "Polygon" or not lot.is_valid:
                        continue
                    placed.append(lot)
                    floors = max(2, base_floors + int(rnd01(self.name, "bv", bi, i, k) * 2.4) - 1)
                    out.append((lot, floors))
        print("blocks built by rule: %d buildings" % len(out))
        return out

    def buildings(self) -> None:
        cfg = self.cfg
        districts = []
        for dcfg in cfg.get("districts", []):
            outline = self.find(dcfg["osm"])[1] if "osm" in dcfg else self.ring([[p[1], p[0]] for p in dcfg["polygon"]])
            districts.append((Polygon(outline).buffer(dcfg.get("grow", 0.0)), dcfg))
        self.old_zones = [zone for zone, dcfg in districts if dcfg.get("setts")]
        # sheds, warehouses and the port: plain walls, few windows
        for p, r in self.areas:
            if p.get("landuse") in ("industrial", "harbour", "port", "railway", "military") or p.get("industrial") == "port" and len(r) >= 4:
                zone = Polygon(r)
                if zone.is_valid and zone.area > 400:
                    districts.append((zone, {"style": "depot", "floors": (1, 3)}))
        clear = [(z, True) for z in self.clear_zones]
        clear += [(z.buffer(3.0), None) for z in self.own_outlines]
        polys, info = [], []
        seen = set()
        for p, r in self.areas:
            b = p.get("building")
            if not b or b == "no" or len(r) < 4:
                continue
            if p.get("location") == "underground" or p.get("building:part"):
                continue
            c = r.mean(0)
            if not self.inside(c[0], c[1], 6.0):
                continue
            key = (round(c[0], 1), round(c[1], 1), len(r))
            if key in seen:
                continue
            seen.add(key)
            poly = Polygon(r)
            if not poly.is_valid:
                poly = poly.buffer(0)
                if poly.geom_type != "Polygon":
                    continue
            poly = poly.simplify(0.35)
            if poly.geom_type != "Polygon" or poly.area < 14.0 or poly.area > 80000.0:
                continue
            if any((zone.intersects(poly) if lm else zone.contains(poly.centroid)) for zone, lm in clear):
                continue
            if self.land.geom_type and not self.land.contains(poly.centroid):
                continue
            polys.append(orient(poly, 1.0))
            info.append(p)
        made = self.fill_blocks(list(polys), [zone for zone, lm in clear])
        for lot, floors in made:
            polys.append(orient(lot, 1.0))
            info.append({"building": "yes", "building:levels": str(floors)})
        tree = STRtree(polys)
        print("buildings:", len(polys))
        # a landmark that hangs on a street corner: the nearest building's corner
        for lm in self.landmarks:
            if not lm.get("corner"):
                continue
            here = Point(lm["x"], lm["z"])
            best = None
            for i in tree.query(here.buffer(45.0)):
                ring = np.asarray(polys[i].exterior.coords)[:-1]
                c = np.asarray(polys[i].centroid.coords[0])
                for v in ring:
                    out = v - c
                    probe = v + out / max(np.hypot(*out), 1e-6) * 3.0
                    if self.sample(self.sd_road, probe[0], probe[1], self.texel) > 6.0 and self.sample(self.sd_walk, probe[0], probe[1], self.texel) > 6.0:
                        continue  # not a street corner
                    d = float(np.hypot(v[0] - lm["x"], v[1] - lm["z"]))
                    if best is None or d < best[0]:
                        best = (d, v, out / max(np.hypot(*out), 1e-6))
            if best:
                d, v, out = best
                lm["x"], lm["z"] = round(float(v[0] + out[0] * 0.15), 2), round(float(v[1] + out[1] * 0.15), 2)
                lm["y"] = round(float(self.height(lm["x"], lm["z"])), 2)
                lm["yaw"] = round(math.atan2(-out[0], -out[1]), 4)
        self.flags = []
        style_names = list(STYLE_IDS)
        cells, col_cells, wall_cells = {}, {}, {}
        centres = []
        lo, hi = cfg["floors"]
        weights = cfg["styles"]
        total_w = sum(weights.values())
        n_walls = 0
        for bi, (poly, tags) in enumerate(zip(polys, info)):
            ring = np.asarray(poly.exterior.coords)[:-1]
            n = len(ring)
            c = np.asarray(poly.centroid.coords[0])
            kind = tags.get("building", "yes")
            district = next((d for zone, d in districts if zone.contains(poly.centroid)), None)
            # how many floors
            r1, r2, r3 = rnd01(self.name, bi, 1), rnd01(self.name, bi, 2), rnd01(self.name, bi, 3)
            dlo, dhi = (district["floors"] if district and "floors" in district else (lo, hi))
            floors = None
            try:
                floors = int(float(tags["building:levels"]))
            except (KeyError, ValueError):
                try:
                    floors = int(round(float(str(tags["height"]).split()[0]) / FLOOR_H))
                except (KeyError, ValueError):
                    pass
            if kind in LOW and not (district and "style" in district):
                district = {"style": "depot", "floors": (1, 2)}
                dlo, dhi = 1, 2
            if floors is None:
                if kind in LOW or poly.area < 40:
                    floors = 1 + int(r1 * 1.6)
                elif poly.area > 3000:
                    floors = min(dlo, 3) + int(r1 * 2.0)
                elif poly.area < 85:
                    floors = max(1, dlo - 2 + int(r1 * 2.5))
                else:
                    floors = dlo + int(r1 * (dhi - dlo + 0.999))
            floors = max(1, min(floors, 32))
            # which style
            if district and "style" in district:
                style = district["style"]
            elif floors >= 11:
                style = "glass" if r2 < 0.5 else "hotel"
            else:
                x = r2 * total_w
                style = style_names[0]
                for s, wgt in weights.items():
                    x -= wgt
                    if x <= 0:
                        style = s
                        break
            no_shops = kind in NO_SHOPS or tags.get("amenity") in ("place_of_worship", "school", "university", "hospital") or style in ("casbah", "hotel", "depot") \
                or floors < 2
            tint = int(r3 * 5)
            shutter = int(rnd01(self.name, bi, 4) * 3)
            base = float(np.min(self.height(ring[:, 0], ring[:, 1]))) - 0.4
            top_ground = float(np.max(self.height(ring[:, 0], ring[:, 1])))
            g = 0.0 if no_shops else GROUND_H
            ups = max(1, floors - (0 if no_shops else 1))
            height = g + ups * FLOOR_H + 0.4
            # a building on a slope is as tall as it must be on its high side
            height = max(height, top_ground - base + 2.6)
            edges = [(ring[i], ring[(i + 1) % n]) for i in range(n)]
            mids = np.array([(a + b) / 2 for a, b in edges])
            lens = np.array([np.hypot(*(b - a)) for a, b in edges])
            nrm = np.array([[b[1] - a[1], -(b[0] - a[0])] for a, b in edges]) / np.maximum(lens, 1e-6)[:, None]
            probe = mids + nrm * 1.8
            hit = tree.query(points(probe), predicate="within")
            blocked = np.zeros(n, bool)
            for wi, pj in zip(hit[0], hit[1]):
                if pj != bi:
                    blocked[wi] = True
            sd_r = self.sample(self.sd_road, probe[:, 0], probe[:, 1], self.texel)
            sd_w = self.sample(self.sd_walk, probe[:, 0], probe[:, 1], self.texel)
            near_street = (np.minimum(sd_r, sd_w) < 9.0) & ~blocked
            shop_here = near_street & (not no_shops) & (lens >= 3.0)
            cell = (int((c[0] + self.W / 2) // BCELL), int((c[1] + self.D / 2) // BCELL))
            origin = np.array([(cell[0] + 0.5) * BCELL - self.W / 2, 0.0, (cell[1] + 0.5) * BCELL - self.D / 2])
            m = cells.setdefault((cell, style), {"v": [], "n": [], "uv": [], "uv2": [], "c": [], "i": [], "count": 0})
            col = col_cells.setdefault(cell, [])
            for wi, (a, b) in enumerate(edges):
                L = float(lens[wi])
                if L < 0.05:
                    continue
                nx_, nz_ = nrm[wi]
                flags = (1 if shop_here[wi] else 0) + (2 if near_street[wi] else 0) + (4 if L < 2.4 else 0) + (16 if g > 0 else 0)
                # seen from outside: b is on the left (u = 0), a on the right (u = L)
                top = base + height + 0.9
                quad = [(b[0], base, b[1]), (b[0], top, b[1]), (a[0], top, a[1]), (a[0], base, a[1])]
                k0 = m["count"]
                for (x, y, z), uv in zip(quad, [(0.0, 0.0), (0.0, height + 0.9), (L, height + 0.9), (L, 0.0)]):
                    m["v"].append((x - origin[0], y, z - origin[2]))
                    m["n"].append((nx_, 0.0, nz_))
                    m["uv"].append(uv)
                    m["uv2"].append((L, height))
                    m["c"].append((bi % 2048, tint + 8 * shutter, wi % 64, flags))
                m["i"] += [k0, k0 + 1, k0 + 2, k0, k0 + 2, k0 + 3]
                m["count"] += 4
                col += [(b[0] - origin[0], base, b[1] - origin[2]), (b[0] - origin[0], top, b[1] - origin[2]), (a[0] - origin[0], top, a[1] - origin[2]),
                        (b[0] - origin[0], base, b[1] - origin[2]), (a[0] - origin[0], top, a[1] - origin[2]), (a[0] - origin[0], base, a[1] - origin[2])]
                if shop_here[wi] and L >= 7.0 and rnd01(self.name, "flag", bi, wi) < self.cfg.get("flags", 0.05):
                    # an Algerian flag hanging over the street
                    self.flags.append((5, mids[wi][0] + nx_ * 0.2, base + g + FLOOR_H * 0.55, mids[wi][1] + nz_ * 0.2, math.atan2(-nx_, -nz_), bi))
                if near_street[wi] and L >= 2.8 and style not in ("glass", "depot"):
                    wc = (int((mids[wi][0] + self.W / 2) // WCELL), int((mids[wi][1] + self.D / 2) // WCELL))
                    wall_cells.setdefault(wc, []).append((b[0], b[1], a[0], a[1], base, height, g, ups, STYLE_IDS[style], tint, shutter, bi % 2048,
                                                          wi % 64, 1.0 if shop_here[wi] else 0.0))
                    n_walls += 1
            # the roof
            tri = mapbox_earcut.triangulate_float64(ring, np.array([n], dtype=np.uint32)).reshape(-1, 3)
            k0 = m["count"]
            roof_y = base + height
            for x, z in ring:
                m["v"].append((x - origin[0], roof_y, z - origin[2]))
                m["n"].append((0.0, 1.0, 0.0))
                m["uv"].append((x, z))
                m["uv2"].append((0.0, height))
                m["c"].append((bi % 2048, tint + 8 * shutter, 0, 8))
            for t in tri:
                p0, p1, p2 = ring[t[0]], ring[t[1]], ring[t[2]]
                cross = (p1[0] - p0[0]) * (p2[1] - p0[1]) - (p1[1] - p0[1]) * (p2[0] - p0[0])
                # clockwise seen from above (x east, z south): cross > 0
                order = (t[0], t[1], t[2]) if cross > 0 else (t[0], t[2], t[1])
                m["i"] += [k0 + order[0], k0 + order[1], k0 + order[2]]
                col += [(ring[j][0] - origin[0], roof_y, ring[j][1] - origin[2]) for j in order]
            m["count"] += n
            centres.append((c[0], roof_y, c[1], min(math.sqrt(poly.area), 30.0), float(STYLE_IDS[style]), float(bi)))
        out = []
        for (cell, style), m in sorted(cells.items()):
            entry = {"cell": list(cell), "style": style, "nv": m["count"],
                     "v": self.blob.add(np.asarray(m["v"], np.float32)), "n": self.blob.add(np.asarray(m["n"], np.float32)),
                     "uv": self.blob.add(np.asarray(m["uv"], np.float32)), "uv2": self.blob.add(np.asarray(m["uv2"], np.float32)),
                     "c": self.blob.add(np.asarray(m["c"], np.float32)), "i": self.blob.add(np.asarray(m["i"], np.int32))}
            out.append(entry)
        self.meta["buildings"] = out
        self.meta["bcell"] = BCELL
        self.meta["collision"] = [{"cell": list(cell), "f": self.blob.add(np.asarray(faces, np.float32))} for cell, faces in sorted(col_cells.items())]
        self.meta["walls"] = {"cell": WCELL, "stride": 14,
                              "cells": {"%d,%d" % cell: self.blob.add(np.asarray(w, np.float32)) for cell, w in sorted(wall_cells.items())}}
        self.meta["roofs"] = self.blob.add(np.asarray(centres, np.float32))
        self.building_polys = polys
        mask = np.zeros((int(self.D), int(self.W)), np.uint8)
        for poly in polys:
            cv2.fillPoly(mask, [self.px(np.asarray(poly.exterior.coords), 1.0)], 255, cv2.LINE_8, 4)
        self.bmask = mask
        print("building cells:", len(out), " street walls:", n_walls, " triangles:", sum(len(m["i"]) for m in cells.values()) // 3)

    # --- parks, palms, lamps, trees ----------------------------------------------------------
    def cover(self) -> None:
        scale = self.texel * 4
        size = (self.tw // 4, self.th // 4)
        park = np.zeros((size[1], size[0]), np.uint8)
        self.park_polys = []
        for p, r in self.areas:
            green = p.get("leisure") in ("park", "garden", "pitch") or p.get("landuse") in ("grass", "forest", "cemetery", "meadow", "village_green", "recreation_ground") \
                or p.get("natural") in ("wood", "scrub", "grassland", "heath")
            if green and len(r) >= 4:
                cv2.fillPoly(park, [self.px(r, scale)], 255, cv2.LINE_AA, 4)
                if p.get("leisure") in ("park", "garden") or p.get("natural") == "wood" or p.get("landuse") == "forest":
                    poly = Polygon(r)
                    if poly.is_valid and poly.area > 150:
                        self.park_polys.append((poly, p.get("natural") == "wood" or p.get("landuse") == "forest"))
        park = cv2.GaussianBlur(park, (0, 0), 1.0)
        built = cv2.resize(self.bmask, size, interpolation=cv2.INTER_AREA).astype(np.float32)
        road = (cv2.resize(self.sd_road, size, interpolation=cv2.INTER_AREA) < 2.0).astype(np.float32) * 255.0
        walk = (cv2.resize(self.sd_walk, size, interpolation=cv2.INTER_AREA) < 2.0).astype(np.float32) * 255.0
        urban = cv2.GaussianBlur(np.maximum(np.maximum(built, road), walk), (0, 0), 28.0 / scale)
        urban = np.clip(urban * 3.2, 0, 255).astype(np.uint8)
        steps = cv2.resize(self.steps, size, interpolation=cv2.INTER_AREA)
        # old quarters, where the streets are stone setts, not asphalt
        old = np.zeros((size[1], size[0]), np.uint8)
        for zone in self.old_zones:
            for poly in ([zone] if zone.geom_type == "Polygon" else list(zone.geoms)):
                cv2.fillPoly(old, [self.px(np.asarray(poly.exterior.coords), scale)], 255, cv2.LINE_AA, 4)
        old = cv2.GaussianBlur(old, (0, 0), 1.5)
        rgba = np.dstack([park, urban, steps, old])
        Image.fromarray(rgba, "RGBA").save(os.path.join(self.dir, "cover.png"), optimize=True)
        self.park_mask, self.cover_scale = park, scale

    def free(self, p: np.ndarray, off_road: float = 0.6) -> bool:
        """True if a tree or lamp can stand at p: on land, not in a building
        nor on a road."""
        if not self.inside(p[0], p[1], 12.0):
            return False
        if self.sample(self.bmask, p[0], p[1], 1.0) > 0:
            return False
        if self.sample(self.sd_road, p[0], p[1], self.texel) < off_road:
            return False
        return self.sample(self.sd_land, p[0], p[1], self.texel) < -1.5

    def props(self) -> None:
        out = []  # kind (0 palm, 1 lamp, 2 tree, 3 palm wrapped in lights, 4 parked car), x, y, z, yaw, seed
        palms = self.cfg.get("palms", ("primary", "secondary", "trunk"))
        named = [n.lower() for n in self.cfg.get("palm_streets", [])]
        festive = [n.lower() for n in self.cfg.get("light_palms", [])]
        parked = 0
        for ri, r in enumerate(self.drive):
            # cars parked along the kerb, in runs, away from the crossings
            if r["bridge"] or r["tunnel"] or r["k"] not in ("residential", "tertiary", "unclassified", "secondary", "living_street") or r["w"] < 6.0:
                continue
            line = LineString(r["p"])
            if line.length < 34:
                continue
            sides = (1, -1) if (r["w"] >= 9.0 and not r["o"]) else (1,)
            for side in sides:
                s = 13.0
                while s < line.length - 13.0:
                    run = rnd01(self.name, "run", ri, side, int(s / 38.0))
                    if run < self.cfg.get("parked", 0.5) and rnd01(self.name, "car", ri, side, int(s)) < 0.8:
                        a = np.array(line.interpolate(s - 1).coords[0])
                        b = np.array(line.interpolate(s + 1).coords[0])
                        d = (b - a) / max(np.hypot(*(b - a)), 1e-6)
                        right = np.array([-d[1], d[0]])
                        p = np.array(line.interpolate(s).coords[0]) + right * side * (r["w"] / 2 - 1.05)
                        if self.inside(p[0], p[1], 14.0) and self.sample(self.sd_land, p[0], p[1], self.texel) < -2.0:
                            f = d * side
                            out.append((4, p[0], 0, p[1], math.atan2(-f[0], -f[1]), ri * 131 + int(s)))
                            parked += 1
                    s += 5.6 + rnd01(self.name, "gap", ri, int(s)) * 1.6
        seed = 0
        for r in self.drive:
            if r["bridge"] or r["tunnel"] or r["k"].endswith("_link") or r["k"] in ("service", "motorway"):
                continue
            line = LineString(r["p"])
            if line.length < 12:
                continue
            is_palm = r["k"] in palms or any(nm in r["n"].lower() for nm in named if nm)
            every = 24.0 if (is_palm or r["k"] in MAJOR) else 28.0
            s = 9.0 + rnd01(self.name, "l", seed) * 8
            side = 1
            while s < line.length - 6:
                a = np.array(line.interpolate(s - 1).coords[0])
                b = np.array(line.interpolate(s + 1).coords[0])
                d = (b - a) / max(np.hypot(*(b - a)), 1e-6)
                right = np.array([-d[1], d[0]])
                p = np.array(line.interpolate(s).coords[0]) + right * side * (r["w"] / 2 + 0.9)
                if self.free(p):
                    # the lamp's arm reaches over the street
                    out.append((1, p[0], 0, p[1], math.atan2(-right[0] * side, -right[1] * side), seed))
                if is_palm:
                    for sd in (-1, 1):
                        q = np.array(line.interpolate(min(s + 8, line.length)).coords[0]) + right * sd * (r["w"] / 2 + 2.2)
                        if self.free(q, 1.2) and rnd01(self.name, "p", seed, sd) < 0.85:
                            lit = any(nm in r["n"].lower() for nm in festive if nm)
                            out.append((3 if lit else 0, q[0], 0, q[1], 0, seed * 2 + (sd > 0)))
                elif r["k"] in ("residential", "tertiary", "unclassified") and rnd01(self.name, "t", seed) < self.cfg.get("street_trees", 0.25):
                    q = np.array(line.interpolate(min(s + 12, line.length)).coords[0]) - right * side * (r["w"] / 2 + 1.8)
                    if self.free(q, 1.2):
                        out.append((2, q[0], 0, q[1], 0, seed))
                side = -side
                s += every
                seed += 1
        # lamps along the pedestrian streets too, on alternate sides
        for wi, r in enumerate(self.walk):
            if r["k"] != "pedestrian" or r["bridge"] or r["tunnel"]:
                continue
            line = LineString(r["p"])
            s = 8.0
            side = 1
            while s < line.length - 6:
                a = np.array(line.interpolate(s - 1).coords[0])
                b = np.array(line.interpolate(s + 1).coords[0])
                d = (b - a) / max(np.hypot(*(b - a)), 1e-6)
                right = np.array([-d[1], d[0]])
                p = np.array(line.interpolate(s).coords[0]) + right * side * (r["w"] / 2 - 0.6)
                if self.inside(p[0], p[1], 12.0) and self.sample(self.bmask, p[0], p[1], 1.0) == 0 and self.sample(self.sd_road, p[0], p[1], self.texel) > 0.6:
                    out.append((1, p[0], 0, p[1], math.atan2(-right[0] * side, -right[1] * side), 500000 + wi * 50 + int(s)))
                side = -side
                s += 26.0
        for poly, wood in self.park_polys:
            count = int(min(poly.area / (90.0 if wood else 160.0), 260))
            minx, minz, maxx, maxz = poly.bounds
            for k in range(count):
                p = np.array([minx + rnd01(self.name, "px", seed, k) * (maxx - minx), minz + rnd01(self.name, "pz", seed, k) * (maxz - minz)])
                if poly.contains(Point(p)) and self.free(p, 1.5):
                    out.append((0 if (not wood and rnd01(self.name, "pk", seed, k) < 0.3) else 2, p[0], 0, p[1], 0, seed + k))
            seed += count
        # wild trees on the hills, away from the town
        wild = self.cfg.get("wild_trees", 0)
        k = 0
        placed = 0
        while placed < wild and k < wild * 12:
            p = np.array([(rnd01(self.name, "wx", k) - 0.5) * self.W, (rnd01(self.name, "wz", k) - 0.5) * self.D])
            k += 1
            if self.free(p, 6.0) and self.sample(self.sd_road, p[0], p[1], self.texel) > 10 and self.sample(self.sd_walk, p[0], p[1], self.texel) > 4:
                out.append((2, p[0], 0, p[1], 0, 90000 + k))
                placed += 1
        arr = np.asarray(out, np.float32).reshape(-1, 6)
        # no parked car where Nemla's own car waits, nor on the places to reach
        keep = np.ones(len(arr), bool)
        for q in self.keep_free:
            keep &= ~((arr[:, 0] == 4) & (np.hypot(arr[:, 1] - q[0], arr[:, 3] - q[1]) < 9.0))
        arr = arr[keep]
        arr[:, 2] = self.height(arr[:, 1], arr[:, 3])
        if self.flags:
            arr = np.concatenate([arr, np.asarray(self.flags, np.float32).reshape(-1, 6)])
        self.meta["props"] = self.blob.add(arr)
        print("props: %d palms, %d lamps, %d trees, %d parked cars" % (((arr[:, 0] == 0) | (arr[:, 0] == 3)).sum(), (arr[:, 0] == 1).sum(), (arr[:, 0] == 2).sum(), parked))

    # --- the street graph --------------------------------------------------------------------
    def graph(self) -> None:
        """Streets cut at their crossings: nodes, and edges between two nodes
        with the points in between. Heights follow the ground; bridges run
        straight from one end to the other."""
        ways = [dict(r, walk=False) for r in self.drive if not r["tunnel"]] + [dict(r, walk=True, o=False) for r in self.walk if not r["tunnel"]]
        count = {}
        for w in ways:
            for i, p in enumerate(w["p"]):
                key = (round(p[0], 1), round(p[1], 1))
                count[key] = count.get(key, 0) + (2 if i in (0, len(w["p"]) - 1) else 1)
        nodes, node_xyz, edges, bridges = {}, [], [], []

        def node(p):
            key = (round(p[0], 1), round(p[1], 1))
            if key not in nodes:
                nodes[key] = len(node_xyz)
                node_xyz.append([round(float(p[0]), 1), 0.0, round(float(p[1]), 1)])
            return nodes[key]

        for w in ways:
            pts = w["p"]
            if not any(self.inside(p[0], p[1], 20.0) for p in pts):
                continue
            start = 0
            for i in range(1, len(pts)):
                key = (round(pts[i][0], 1), round(pts[i][1], 1))
                if i == len(pts) - 1 or count.get(key, 0) > 1:
                    seg = pts[start:i + 1]
                    if all(self.inside(p[0], p[1], 14.0) for p in seg) and np.hypot(*(seg[-1] - seg[0])) + len(seg) > 2.5:
                        e = {"a": node(seg[0]), "b": node(seg[-1]), "k": w["k"], "w": round(w["w"], 1), "o": 1 if w.get("o") else 0,
                             "walk": 1 if w["walk"] else 0, "n": w["n"], "br": 1 if w["bridge"] else 0, "pts": seg}
                        edges.append(e)
                    start = i
        ys = self.height(np.array([n[0] for n in node_xyz]), np.array([n[2] for n in node_xyz]))
        for n, y in zip(node_xyz, ys):
            n[1] = round(float(y), 2)
        # bridge heights: chains of bridge edges run level between the ground at their two ends
        badj = {}
        for ei, e in enumerate(edges):
            if e["br"]:
                badj.setdefault(e["a"], []).append(ei)
                badj.setdefault(e["b"], []).append(ei)
        # an inner node of a bridge: its height is between its neighbours' (solved by relaxing)
        inner = {nd for nd, es in badj.items() if len(es) >= 2}
        for _ in range(60):
            for nd in inner:
                tot, wsum = 0.0, 0.0
                for ei in badj[nd]:
                    e = edges[ei]
                    other = e["b"] if e["a"] == nd else e["a"]
                    L = max(float(np.hypot(*(e["pts"][-1] - e["pts"][0]))), 1.0)
                    tot += node_xyz[other][1] / L
                    wsum += 1.0 / L
                node_xyz[nd][1] = round(tot / wsum, 2)
        out_edges = []
        for e in edges:
            pts = e.pop("pts")
            ya, yb = node_xyz[e["a"]][1], node_xyz[e["b"]][1]
            if e["br"]:
                d = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
                y = ya + (yb - ya) * d / max(d[-1], 1e-6)
                if e["n"] in self.landmark_bridges:
                    pass  # this bridge is a landmark with its own deck
                elif not e["walk"] or e["w"] >= 2.5:
                    bridges.append({"w": e["w"], "walk": e["walk"], "n": e["n"], "p": [[round(float(p[0]), 1), round(float(h), 2), round(float(p[1]), 1)] for p, h in zip(pts, y)]})
            else:
                y = self.height(pts[:, 0], pts[:, 1])
            e["p"] = [v for p, h in zip(pts[1:-1], y[1:-1]) for v in (round(float(p[0]), 1), round(float(h), 2), round(float(p[1]), 1))]
            out_edges.append(e)
        rivers = []
        for p, r in self.lines:
            if p.get("waterway") == "river" and len(r) >= 2:
                pts = np.asarray([q for q in r if self.inside(q[0], q[1], 10.0)])
                if len(pts) >= 2:
                    y = self.height(pts[:, 0], pts[:, 1])
                    rivers.append([[round(float(q[0]), 1), round(float(hh), 2), round(float(q[1]), 1)] for q, hh in zip(pts, y)])
        self.meta["rivers"] = rivers
        tram = []
        for p, r in self.lines:
            if p.get("railway") == "tram" and len(r) >= 2:
                pts = [q for q in r if self.inside(q[0], q[1], 20.0)]
                if len(pts) >= 2:
                    pts = np.asarray(pts)
                    y = self.height(pts[:, 0], pts[:, 1])
                    tram.append([[round(float(q[0]), 1), round(float(h), 2), round(float(q[1]), 1)] for q, h in zip(pts, y)])
        with open(os.path.join(self.dir, "roads.json"), "w") as f:
            json.dump({"nodes": node_xyz, "edges": out_edges, "bridges": bridges, "tram": tram}, f, separators=(",", ":"), ensure_ascii=False)
        print("graph: %d nodes, %d edges, %d bridge spans, %d tram lines" % (len(node_xyz), len(out_edges), len(bridges), len(tram)))

    def coast(self) -> None:
        """The coastline as lines of points, for the quay wall and its edge."""
        frame = box(-self.W / 2 + 2, -self.D / 2 + 2, self.W / 2 - 2, self.D / 2 - 2)
        lines = []
        polys = [self.land] if self.land.geom_type == "Polygon" else list(self.land.geoms)
        for poly in polys:
            for ring in [poly.exterior] + list(poly.interiors):
                part = ring.simplify(0.8).intersection(frame)
                for g in ([part] if part.geom_type == "LineString" else getattr(part, "geoms", [])):
                    if g.geom_type == "LineString" and g.length > 6:
                        pts = np.asarray(g.coords)
                        y = self.height(pts[:, 0], pts[:, 1])
                        lines.append([[round(float(p[0]), 1), round(float(max(h, self.meta["quay"])), 2), round(float(p[1]), 1)] for p, h in zip(pts, y)])
        self.meta["coast"] = lines
        print("coast: %d lines" % len(lines))

    def build(self) -> None:
        self.dir = os.path.join(OUT, self.name)
        os.makedirs(self.dir, exist_ok=True)
        self.load()
        self.roads()
        self.places()
        self.paint()
        self.heights()
        self.terrain()
        self.finish_places()
        self.buildings()
        self.cover()
        self.props()
        self.graph()
        self.coast()
        for key in ("name", "plate", "lamp", "tiles", "setts"):
            if key in self.cfg:
                self.meta[key] = self.cfg[key]
        self.blob.save(os.path.join(self.dir, "city.bin"))
        with open(os.path.join(self.dir, "map.json"), "w") as f:
            json.dump(self.meta, f, separators=(",", ":"), ensure_ascii=False)
        print(self.name, "done: city.bin %.1f MB, %.1f MB gzipped" % (self.blob.size / 1e6, os.path.getsize(os.path.join(self.dir, "city.bin")) / 1e6))


if __name__ == "__main__":
    raw = sys.argv[1] if len(sys.argv) > 1 else "/tmp/osm"
    for name in (sys.argv[2:] or list(CITIES)):
        City(name, raw).build()
