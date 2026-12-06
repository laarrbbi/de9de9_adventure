# De9De9 City: every vehicle of the game, modelled from nothing in Blender.
#
#   blender -b -noaudio -P city/tools/blender/cars.py                 (writes city/assets/models/*.glb)
#   blender -b -noaudio -P city/tools/blender/cars.py -- --only suv --render /tmp/cars --no-export
#
# Original, generic designs (a small hatchback, a 1990s saloon, a compact
# SUV, a low coupe, a minibus, a tram): no real make's shape, no badge.
#
# How a car is made:
#   1. a cage: a box of quads bent into the car's form. Sections ("stations")
#      from nose to tail, each a ring of points from the sill up the side
#      (rows) and over the bonnet, roof or boot to the centre line; the nose
#      and the tail are closed by a grid. The windscreen, the windows, the
#      lamps, the grille... are cage faces with a tag;
#   2. one level of Catmull-Clark subdivision gives the smooth form;
#   3. the tagged faces are inset (window frames, lamp bezels), door lines
#      are cut along marked edges, the wheel arches are cut with a boolean,
#      and small parts (mirrors, handles, wipers) are added;
#   4. ambient occlusion is baked into the vertex colours;
#   5. the PARKED version is the cage itself, its points moved onto the
#      smooth surface: the same car in a few hundred triangles.
#
# Everything is written in the game's axes (x right, y up, z back: a car
# faces -z) and turned into Blender's (z up, the car facing +y) by V().
# In each .glb: `body`, `wheel` (one wheel, at the origin, its outer face
# towards -x: a left wheel), `parked`, and empties `wheel_fl/rl/fr/rr`,
# `plate_front`, `plate_rear` that say where things go (and, in
# berline.glb, `taxi_sign`: a taxi is the saloon with a sign on its roof).
import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models"))

# name, colour, metallic, roughness. The game replaces them by name
# (car_models.gd); here they serve the preview renders.
MATERIALS = [
    ("paint", (0.80, 0.80, 0.78), 0.45, 0.32),
    ("glass", (0.03, 0.045, 0.055), 0.3, 0.04),
    ("lamp_front", (0.93, 0.95, 0.96), 0.3, 0.12),
    ("lamp_rear", (0.62, 0.05, 0.07), 0.1, 0.2),
    ("lamp_sign", (0.98, 0.86, 0.35), 0.0, 0.4),
    ("glass_lit", (0.05, 0.07, 0.085), 0.3, 0.05),
    # the rest: one surface in the game, coloured by a palette (REST)
    ("trim", (0.045, 0.05, 0.055), 0.0, 0.62),
    ("chrome", (0.78, 0.79, 0.80), 0.95, 0.2),
    ("tyre", (0.03, 0.032, 0.035), 0.0, 0.9),
    ("rim", (0.60, 0.62, 0.64), 0.9, 0.32),
    ("interior", (0.07, 0.07, 0.075), 0.0, 0.9),
    ("band", (0.17, 0.70, 0.69), 0.1, 0.4),
    ("red", (0.78, 0.07, 0.10), 0.1, 0.4),
    ("white", (0.93, 0.93, 0.91), 0.1, 0.4),
    ("amber", (0.95, 0.55, 0.1), 0.1, 0.25),
    ("grey", (0.30, 0.31, 0.32), 0.2, 0.6),
    ("plate_w", (0.93, 0.93, 0.91), 0.0, 0.5),
    ("plate_y", (0.95, 0.78, 0.12), 0.0, 0.5),
    ("bellows", (0.10, 0.10, 0.11), 0.0, 0.95),
    ("plastic", (0.10, 0.105, 0.11), 0.0, 0.78),
    ("lens_w", (0.93, 0.95, 0.96), 0.3, 0.12),
    ("lens_r", (0.62, 0.05, 0.07), 0.1, 0.2),
]
M = {m[0]: i for i, m in enumerate(MATERIALS)}
# Materials merged into the surface "rest": each face's UV points at its
# swatch in a 16 x 1 palette (the same list is in car_models.gd).
REST = ["trim", "chrome", "tyre", "rim", "interior", "band", "red", "white", "amber", "grey", "plate_w", "plate_y", "bellows", "plastic", "lens_w", "lens_r"]


def V(x, y, z):
    """Game axes to Blender's."""
    return Vector((x, -z, y))


def game(v):
    return (v.x, v.z, -v.y)


def interp(poly, z):
    return float(np.interp(z, [p[0] for p in poly], [p[1] for p in poly]))


def materials():
    out = []
    for name, col, metal, rough in MATERIALS:
        m = bpy.data.materials.get(name)
        if m is None:
            m = bpy.data.materials.new(name)
            m.use_nodes = True
            b = m.node_tree.nodes["Principled BSDF"]
            b.inputs["Base Color"].default_value = (*col, 1.0)
            b.inputs["Metallic"].default_value = metal
            b.inputs["Roughness"].default_value = rough
            if name == "paint":
                b.inputs["Coat Weight"].default_value = 0.8
                b.inputs["Coat Roughness"].default_value = 0.08
            m.diffuse_color = (*col, 1.0)
        out.append(m)
    return out


def to_object(bm, name):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    for m in materials():
        me.materials.append(m)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def evaluated(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    return bm


def drop(ob):
    me = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)


# ---------------------------------------------------------------- the cage
def deck(x2, yc, lift=0.0, dzt=0.0, dz0=0.0, y1k=0.8, x1k=0.5):
    """The top of a station over the bonnet or the boot: its edge at x2 (at
    the belt's height + lift), its centre at height yc; dzt moves it along
    the car, dz0 moves the centre further (a bowed edge)."""
    return ("deck", x2, yc, lift, dzt, dz0, y1k, x1k)


def roof(zt, yr, rw, fall=0.06, dz0=0.0, x1k=0.55, y1k=0.2):
    """The top of a station under the roof: the roof rail at z = zt, half
    width rw, `fall` below the roof's centre (height yr)."""
    return ("roof", zt, yr, rw, fall, dz0, x1k, y1k)


def top_points(t, xb, yb, zb):
    if t[0] == "deck":
        _, x2, yc, lift, dzt, dz0, y1k, x1k = t
        y2 = yb + lift
        z2 = zb + dzt
        return [(x2, y2, z2), (x2 * x1k, y2 + (yc - y2) * y1k, z2 + dz0 * 0.75), (0.0, yc, z2 + dz0)]
    _, zt, yr, rw, fall, dz0, x1k, y1k = t
    return [(rw, yr - fall, zt), (rw * x1k, yr - fall * y1k, zt + dz0 * 0.75), (0.0, yr, zt + dz0)]


class Cage:
    """The cage of one body. S: rows (name, [(z, y)...], dx), hw [(z, half
    width)...], stations [(z, top)...], nose and tail (how far each row of
    the end rings sits back from the corner), bow_f and bow_r (how far the
    middle of the nose and tail stands out), cap_f and cap_b (where the
    columns of the end grids are, as fractions of the half width)."""

    def __init__(self, S):
        self.S = S
        self.bm = bm = bmesh.new()
        self.tag = bm.faces.layers.int.new("tag")
        self.crease = bm.edges.layers.float.new("crease_edge")
        self.mark = bm.edges.layers.int.new("mark")
        bm.faces.layers.int.new("kind")
        rows = S["rows"]
        self.R = R = len(rows)
        st = S["stations"]
        self.n = n = len(st)
        self.K = R + 3
        P = {}
        for i, (z, top) in enumerate(st):
            hw = interp(S["hw"], z)
            for r, (_, prof, dx) in enumerate(rows):
                zz = z + (S["nose"][r] if i == 0 else S["tail"][r] if i == n - 1 else 0.0)
                P[(i, r)] = (hw + dx, interp(prof, z), zz)
            xb, yb, zb = P[(i, R - 1)]
            pts = top_points(top, xb, yb, zb)
            if i == 0:
                pts = [(x, y, zb - S["bow_f"] * (1 - (x / xb) ** 2)) for x, y, _ in pts]
            if i == n - 1:
                pts = [(x, y, zb + S["bow_r"] * (1 - (x / xb) ** 2)) for x, y, _ in pts]
            for j, p in enumerate(pts):
                P[(i, R + j)] = p
        self.P = P
        C = {}
        for end, i in (("F", 0), ("B", n - 1)):
            bow = -S["bow_f"] if end == "F" else S["bow_r"]
            cols = S["cap_f"] if end == "F" else S["cap_b"]
            for r in range(R - 1):
                xr, yr, zr = P[(i, r)]
                fr = cols.get(r, cols["*"])
                for c in range(3):
                    x = fr[c] * xr
                    C[(end, r, c)] = (x, yr, zr + bow * (1 - (x / xr) ** 2))
        self.C = C
        self.verts = {}
        self.faces = {}
        for side in (1, -1):
            for i in range(n - 1):
                for k in range(self.K - 1):
                    self._quad([self.vert(side, i, k), self.vert(side, i + 1, k), self.vert(side, i + 1, k + 1), self.vert(side, i, k + 1)], ("S", side, i, k))
            for end in "FB":
                for r in range(R - 1):
                    for c in range(3):
                        self._quad([self.capvert(end, side, r, c), self.capvert(end, side, r, c + 1), self.capvert(end, side, r + 1, c + 1), self.capvert(end, side, r + 1, c)],
                                   (end, side, r, c))
        bm.normal_update()
        for f in bm.faces:
            c = f.calc_center_median()
            g = game(c)
            if f.normal.dot(c - V(0.0, 0.45, g[2] * 0.9)) < 0:
                f.normal_flip()
        self.names = []
        for sel, name in S.get("tags", []):
            if name not in self.names:
                self.names.append(name)
            for f in self.select(sel):
                f[self.tag] = self.names.index(name) + 1
        for sel, value in S.get("marks", []):
            for e in self.edges(sel):
                e[self.mark] = value
        for sel, value in S.get("creases", []):
            for e in self.edges(sel):
                e[self.crease] = value
        S["_tags"] = self.names

    def vert(self, side, i, k):
        x, y, z = self.P[(i, k)]
        key = ("S", side if x > 1e-6 else 0, i, k)
        if key not in self.verts:
            self.verts[key] = self.bm.verts.new(V(side * x, y, z))
        return self.verts[key]

    def capvert(self, end, side, r, c):
        i = 0 if end == "F" else self.n - 1
        if c == 3:
            return self.vert(side, i, r)
        if r == self.R - 1:
            return self.vert(side, i, self.R + 2 - c)
        x, y, z = self.C[(end, r, c)]
        key = (end, side if x > 1e-6 else 0, r, c)
        if key not in self.verts:
            self.verts[key] = self.bm.verts.new(V(side * x, y, z))
        return self.verts[key]

    def _quad(self, vs, key):
        if len(set(vs)) < 4:
            return
        self.faces[key] = self.bm.faces.new(vs)

    def select(self, sel):
        """Faces: ("S", i0, i1, k0, k1) the body between stations i0..i1 and
        ring points k0..k1; ("F" or "B", r0, r1, c0, c1) the nose or the
        tail between rows r0..r1 and columns c0..c1. A last "L" or "R"
        keeps one side."""
        sides = (1, -1)
        if sel[-1] in ("L", "R"):
            sides = (1,) if sel[-1] == "R" else (-1,)
            sel = sel[:-1]
        kind, a0, a1, b0, b1 = sel
        out = []
        for side in sides:
            for a in range(a0, a1):
                for b in range(b0, b1):
                    f = self.faces.get((kind, side, a, b))
                    if f is not None:
                        out.append(f)
        return out

    def edges(self, sel):
        """Edges: ("ring", i, k0, k1) across the car at station i;
        ("long", k, i0, i1) along the car on ring point k; ("caprow", end,
        r, c0, c1) and ("capcol", end, c, r0, r1) on the nose or tail."""
        sides = (1, -1)
        if sel[-1] in ("L", "R"):
            sides = (1,) if sel[-1] == "R" else (-1,)
            sel = sel[:-1]
        out = []
        for side in sides:
            pairs = []
            if sel[0] == "ring":
                _, i, k0, k1 = sel
                pairs = [(self.vert(side, i, k), self.vert(side, i, k + 1)) for k in range(k0, k1)]
            elif sel[0] == "long":
                _, k, i0, i1 = sel
                pairs = [(self.vert(side, i, k), self.vert(side, i + 1, k)) for i in range(i0, i1)]
            elif sel[0] == "caprow":
                _, end, r, c0, c1 = sel
                pairs = [(self.capvert(end, side, r, c), self.capvert(end, side, r, c + 1)) for c in range(c0, c1)]
            elif sel[0] == "capcol":
                _, end, c, r0, r1 = sel
                pairs = [(self.capvert(end, side, r, c), self.capvert(end, side, r + 1, c)) for r in range(r0, r1)]
            for a, b in pairs:
                e = self.bm.edges.get((a, b))
                if e is not None and e not in out:
                    out.append(e)
        return out


def smooth_form(cage, lod):
    """The cage's smooth form: one level of subdivision, or (lod) the cage
    itself with its points moved onto the smooth surface, and without the
    loops named in lod_dissolve where they part nothing."""
    bm = cage.bm
    loose = []
    if lod:
        for sel in cage.S.get("lod_dissolve", []):
            loose += cage.edges(sel)
    bm.verts.index_update()
    count = len(bm.verts)
    ob = to_object(bm, "cage")
    mod = ob.modifiers.new("sub", "SUBSURF")
    mod.levels = 1
    fine = evaluated(ob)
    drop(ob)
    if not lod:
        bm.free()
        return fine
    fine.verts.ensure_lookup_table()
    bm.verts.ensure_lookup_table()
    for i in range(count):
        bm.verts[i].co = fine.verts[i].co
    fine.free()
    tag = cage.tag
    loose = [e for e in set(loose) if e.is_valid and len(e.link_faces) == 2 and e.link_faces[0][tag] == e.link_faces[1][tag]]
    bmesh.ops.dissolve_edges(bm, edges=loose, use_verts=True)
    return bm


def components(faces):
    todo = set(faces)
    out = []
    while todo:
        f = todo.pop()
        comp = [f]
        stack = [f]
        while stack:
            g = stack.pop()
            for e in g.edges:
                for h in e.link_faces:
                    if h in todo:
                        todo.remove(h)
                        comp.append(h)
                        stack.append(h)
        out.append(comp)
    return out


def detail(bm, S, lod):
    """Tagged faces take their material; windows, lamps and grilles are
    inset: a frame (ring) round a panel that sits a little deeper."""
    tag = bm.faces.layers.int.get("tag")
    names = S["_tags"]
    ops = S["ops"]
    groups = {}
    for f in bm.faces:
        if f[tag]:
            groups.setdefault(names[f[tag] - 1], []).append(f)
    for name, fs in groups.items():
        op = ops[name.rstrip("0123456789")]
        for f in fs:
            f.material_index = M[op["mat"]]
    for name, fs in groups.items():
        op = ops[name.rstrip("0123456789")]
        width = op.get("lod_inset", 0.0) if lod else op.get("inset", 0.0)
        if width <= 0.0:
            continue
        for comp in components(fs):
            r = bmesh.ops.inset_region(bm, faces=comp, thickness=width, depth=op.get("depth", 0.0), use_even_offset=True, use_boundary=True)
            for f in r["faces"]:
                f.material_index = M[op.get("ring", "paint")]
                f[tag] = 0


def grooves(bm):
    """Door, bonnet and boot lines: marked edges become thin dark strips
    (1), rubbing strips wider ones (2)."""
    mark = bm.edges.layers.int.get("mark")
    for value, width, mat in ((1, 0.0055, "trim"), (2, 0.02, "trim"), (3, 0.012, "chrome")):
        es = [e for e in bm.edges if e[mark] == value]
        if es:
            bmesh.ops.bevel(bm, geom=es, offset=width, offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=False, material=M[mat])


def close_bottom(bm, mat="trim"):
    kind = bm.faces.layers.int.get("kind")
    be = [e for e in bm.edges if e.is_boundary]
    r = bmesh.ops.holes_fill(bm, edges=be, sides=0)
    for f in r["faces"]:
        f.material_index = M[mat]
        f[kind] = 1
    bmesh.ops.triangulate(bm, faces=r["faces"])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def cylinder_x(bm, x0, x1, y, z, radius, segs, mat):
    """A closed cylinder along x (game axes), for cutting a wheel arch; x0
    is its end inside the car."""
    kind = bm.faces.layers.int.get("kind")
    rings = []
    for x in (x0, x1):
        rings.append([bm.verts.new(V(x, y + radius * math.cos(a), z + radius * math.sin(a))) for a in [math.tau * (j + 0.5) / segs for j in range(segs)]])
    fs = []
    for j in range(segs):
        fs.append(bm.faces.new([rings[0][j], rings[0][(j + 1) % segs], rings[1][(j + 1) % segs], rings[1][j]]))
        fs[-1][kind] = 2
    fs.append(bm.faces.new(rings[0]))
    fs[-1][kind] = 3
    fs.append(bm.faces.new(list(reversed(rings[1]))))
    for f in fs:
        f.material_index = M[mat]
    return fs


def cut_arches(bm, S, lod):
    """Cuts the wheel arches (their walls stay, dark), drops the floor that
    closed the body for the cut, and gives each arch its lip."""
    cutter = bmesh.new()
    cutter.faces.layers.int.new("kind")
    w = S["wheel"]
    segs = 10 if lod else 24
    for z in S["axles"]:
        for side in (1, -1):
            x = S["W"] / 2
            cylinder_x(cutter, side * (x - w.get("well", 0.34)), side * (x + 0.4), w["r"] + w.get("arch_up", 0.0), z, w["r"] + w.get("gap", 0.05), segs, "trim")
    bmesh.ops.recalc_face_normals(cutter, faces=cutter.faces)
    a = to_object(bm, "a")
    b = to_object(cutter, "b")
    mod = a.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = b
    out = evaluated(a)
    drop(a)
    drop(b)
    bm.free()
    cutter.free()
    kind = out.faces.layers.int.get("kind")
    gone = [f for f in out.faces if f[kind] == 1 or (lod and f[kind] == 3)]
    bmesh.ops.delete(out, geom=gone, context="FACES")
    lip = S.get("arch_lip")
    if lip and not lod:
        es = [e for e in out.edges if len(e.link_faces) == 2 and sorted(f[kind] for f in e.link_faces) == [0, 2]]
        r = bmesh.ops.bevel(out, geom=es, offset=lip[0], offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=False, material=M[lip[1]])
    return out


# ------------------------------------------------------------------- parts
def box(bm, centre, size, mat, yaw=0.0, pitch=0.0, roll=0.0, taper=(1.0, 1.0), skip=()):
    """A box (game axes): size (x, y, z); taper narrows its far end (+z) in
    x and y; skip names faces to leave out ("x-", "y+", ...)."""
    cx, cy, cz = centre
    sx, sy, sz = size
    cyw, syw = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cr, sr = math.cos(roll), math.sin(roll)
    pts = {}
    for ix in (-1, 1):
        for iy in (-1, 1):
            for iz in (-1, 1):
                tx = taper[0] if iz > 0 else 1.0
                ty = taper[1] if iz > 0 else 1.0
                x, y, z = ix * sx / 2 * tx, iy * sy / 2 * ty, iz * sz / 2
                x, y = x * cr - y * sr, x * sr + y * cr
                y, z = y * cp - z * sp, y * sp + z * cp
                x, z = x * cyw + z * syw, -x * syw + z * cyw
                pts[(ix, iy, iz)] = bm.verts.new(V(cx + x, cy + y, cz + z))
    mid = V(cx, cy, cz)
    made = []
    for axis, name in ((0, "x"), (1, "y"), (2, "z")):
        for s in (-1, 1):
            if name + ("+" if s > 0 else "-") in skip:
                continue
            a, b = [k for k in range(3) if k != axis]
            ring = []
            for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                key = [0, 0, 0]
                key[axis] = s
                key[a] = u
                key[b] = v
                ring.append(pts[tuple(key)])
            f = bm.faces.new(ring)
            f.normal_update()
            if f.normal.dot(f.calc_center_median() - mid) < 0:
                f.normal_flip()
            f.material_index = M[mat]
            made.append(f)
    return made


def chamfer(bm, faces, width):
    """Cuts the edges of a box's faces."""
    es = list({e for f in faces for e in f.edges})
    mat = faces[0].material_index if faces else 0
    r = bmesh.ops.bevel(bm, geom=es, offset=width, offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    for f in r["faces"]:
        f.material_index = mat
    return r["faces"]


def bar(bm, p0, p1, width, thick, mat, up=(0, 1, 0)):
    """A thin box from p0 to p1 (game axes)."""
    a, b = V(*p0), V(*p1)
    d = (b - a).normalized()
    side = d.cross(V(*up)).normalized()
    u = side.cross(d)
    mid = (a + b) / 2
    ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    va = [bm.verts.new(a + side * (i * width / 2) + u * (j * thick / 2)) for i, j in ring]
    vb = [bm.verts.new(b + side * (i * width / 2) + u * (j * thick / 2)) for i, j in ring]
    fs = [bm.faces.new([va[k], va[(k + 1) % 4], vb[(k + 1) % 4], vb[k]]) for k in range(4)]
    fs += [bm.faces.new(va), bm.faces.new(vb)]
    for f in fs:
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - mid) < 0:
            f.normal_flip()
        f.material_index = M[mat]
    return fs


def quad(bm, pts, mat, towards):
    """A quad through pts (game axes) that faces `towards` (a direction)."""
    f = bm.faces.new([bm.verts.new(V(*p)) for p in pts])
    f.normal_update()
    if f.normal.dot(V(*towards)) < 0:
        f.normal_flip()
    f.material_index = M[mat]
    return f


def surface_at(bvh, x, y, z, direction):
    """Where the ray from (x, y, z) (game axes) meets the body."""
    hit = bvh.ray_cast(V(x, y, z), V(*direction).normalized(), 5.0)
    return game(hit[0]) if hit[0] is not None else None


def add_parts(bm, S, lod):
    """Mirrors, door handles, wipers, plates' backing, roof rails..."""
    bvh = BVHTree.FromBMesh(bm)
    half = S["W"] / 2
    for part in S.get("parts", []):
        kind = part[0]
        if kind == "mirror":
            _, z, y = part
            for side in (1, -1):
                p = surface_at(bvh, side * (half + 0.5), y, z, (-side, 0, 0))
                if p is None:
                    continue
                x = p[0]
                if lod:
                    box(bm, (x + side * 0.085, y + 0.02, z + 0.01), (0.15, 0.1, 0.07), S.get("mirror_mat", "paint"), yaw=side * 0.25, taper=(1.0, 1.0))
                    continue
                box(bm, (x + side * 0.03, y - 0.02, z), (0.09, 0.03, 0.05), "trim", skip=("x-" if side > 0 else "x+",))
                made = box(bm, (x + side * 0.125, y + 0.015, z + 0.012), (0.155, 0.105, 0.07), S.get("mirror_mat", "paint"), yaw=side * 0.3, taper=(0.9, 0.86))
                for f in made:
                    if f.normal.dot(V(0, 0, 1)) > 0.8:
                        f.material_index = M["glass"]
                chamfer(bm, made, 0.014)
        elif kind == "handle" and not lod:
            _, z, y = part
            for side in (1, -1):
                p = surface_at(bvh, side * (half + 0.5), y, z, (-side, 0, 0))
                if p is None:
                    continue
                made = box(bm, (p[0] + side * 0.006, y, z), (0.036, 0.036, 0.17), S.get("handle_mat", "trim"), skip=("x-" if side > 0 else "x+",))
                chamfer(bm, [f for f in made if abs(f.normal.x) > 0.8], 0.01)
        elif kind == "wiper" and not lod:
            # from (x0, z0) to (x1, z1), lying on the glass
            _, a, b = part
            pa = surface_at(bvh, a[0], 3.0, a[1], (0, -1, 0))
            pb = surface_at(bvh, b[0], 3.0, b[1], (0, -1, 0))
            if pa is None or pb is None:
                continue
            bar(bm, (pa[0], pa[1] + 0.016, pa[2]), (pb[0], pb[1] + 0.016, pb[2]), 0.022, 0.016, "trim", up=(0, 1, -0.6))
        elif kind == "rail" and not lod:
            _, x, z0, z1 = part
            for side in (1, -1):
                pts = []
                for k in range(5):
                    z = z0 + (z1 - z0) * k / 4
                    q = surface_at(bvh, side * x, 4.0, z, (0, -1, 0))
                    if q is not None:
                        pts.append((q[0], q[1] + (0.012 if k in (0, 4) else 0.045), q[2]))
                for a, b in zip(pts, pts[1:]):
                    bar(bm, a, b, 0.04, 0.03, S.get("rail_mat", "trim"))
        elif kind == "plate":
            # the backing of a number plate (the game puts the plate itself)
            _, end, y = part
            direction = (0, 0, 1) if end == "F" else (0, 0, -1)
            p = surface_at(bvh, 0.0, y, -9.0 if end == "F" else 9.0, direction)
            if p is None:
                continue
            S["_plate_" + end] = (0.0, y, p[2])
            if lod:
                d = 0.012 if end == "B" else -0.012
                quad(bm, [(-0.26, y - 0.06, p[2] + d), (0.26, y - 0.06, p[2] + d), (0.26, y + 0.06, p[2] + d), (-0.26, y + 0.06, p[2] + d)],
                     "plate_y" if end == "B" else "plate_w", (0, 0, 1 if end == "B" else -1))
        elif kind == "exhaust" and not lod:
            _, x, y, z = part
            box(bm, (x, y, z), (0.075, 0.055, 0.16), "chrome", skip=("z-",))
            quad(bm, [(x - 0.03, y - 0.02, z + 0.079), (x + 0.03, y - 0.02, z + 0.079), (x + 0.03, y + 0.02, z + 0.079), (x - 0.03, y + 0.02, z + 0.079)], "trim", (0, 0, 1))
        elif kind == "sign":
            pass
        elif kind == "box":
            _, centre, size, mat = part[:4]
            if not lod or (len(part) > 4 and part[4]):
                box(bm, centre, size, mat)


# ------------------------------------------------------------------ wheels
def wheel_mesh(w, lod):
    """A left wheel at the origin, its axle along x and its face towards
    -x: a tyre, a rim with spokes over a dark back."""
    bm = bmesh.new()
    R = w["r"]
    width = w["w"]
    rim = w["rim"]
    segs = 10 if lod else 16
    out = width / 2

    def revolve(profile, mat):
        # points (u outwards along the axle, radius); the outside is on the
        # right of the way the profile goes
        rings = []
        for u, r in profile:
            if r < 1e-6:
                rings.append([bm.verts.new(V(-u, 0, 0))])
            else:
                rings.append([bm.verts.new(V(-u, r * math.cos(a), r * math.sin(a))) for a in [math.tau * j / segs for j in range(segs)]])
        for k in range(len(profile) - 1):
            du = profile[k + 1][0] - profile[k][0]
            dr = profile[k + 1][1] - profile[k][1]
            nu, nr = dr, -du
            a, b = rings[k], rings[k + 1]
            for j in range(segs):
                j1 = (j + 1) % segs
                if len(a) == 1:
                    vs = [a[0], b[j], b[j1]]
                elif len(b) == 1:
                    vs = [a[j], b[0], a[j1]]
                else:
                    vs = [a[j], b[j], b[j1], a[j1]]
                f = bm.faces.new(vs)
                f.normal_update()
                am = math.tau * (j + 0.5) / segs
                want = V(-nu, nr * math.cos(am), nr * math.sin(am))
                if f.normal.dot(want) < 0:
                    f.normal_flip()
                f.material_index = M[mat]

    if lod:
        f = bm.faces.new([bm.verts.new(V(-(out - 0.012), rim * math.cos(a), rim * math.sin(a))) for a in [math.tau * j / segs for j in range(segs)]])
        f.normal_update()
        if f.normal.x > 0:
            f.normal_flip()
        f.material_index = M["rim"]
        revolve([(out - 0.012, rim), (out - 0.03, R - 0.012), (-out + 0.03, R)], "tyre")
        return bm
    face = out - w.get("dish", 0.05)
    # the tyre: sidewall, shoulder, tread, and a little of the inner side
    revolve([(out - 0.016, rim), (out, rim + (R - rim) * 0.5), (out - 0.03, R - 0.008), (-out + 0.03, R - 0.004), (-out, rim + 0.02)], "tyre")
    # the rim: its lip, the barrel going in, the dark back
    revolve([(out - 0.016, rim), (out - 0.022, rim - 0.014), (face - 0.012, rim - 0.03)], "rim")
    revolve([(face - 0.012, 0.0), (face - 0.012, rim - 0.03)], w.get("back", "trim"))
    # spokes over the back, and the hub
    n = w.get("spokes", 5)
    hub = w.get("hub", 0.055)
    w0 = w.get("spoke_in", 0.05)
    w1 = w.get("spoke_out", 0.04)
    r1 = rim - 0.024
    for s in range(n):
        a = math.tau * s / n + 0.3
        ca, sa = math.cos(a), math.sin(a)

        def at(r, t, u):
            return (-u, r * ca - t * sa, r * sa + t * ca)

        top0, top1 = face + 0.012, face + 0.004
        quad(bm, [at(hub * 0.8, -w0 / 2, top0), at(r1, -w1 / 2, top1), at(r1, w1 / 2, top1), at(hub * 0.8, w0 / 2, top0)], "rim", (-1, 0, 0))
        for t in (-1, 1):
            quad(bm, [at(hub * 0.8, t * w0 / 2, top0), at(r1, t * w1 / 2, top1), at(r1, t * w1 / 2, face - 0.012), at(hub * 0.8, t * w0 / 2, face - 0.012)],
                 "rim", (0, -t * sa, t * ca))
    revolve([(face + 0.02, 0.0), (face + 0.02, hub * 0.7), (face + 0.012, hub), (face - 0.012, hub + 0.004)], w.get("hub_mat", "rim"))
    return bm


# ----------------------------------------------------------- finishing off
def shade(bm, angle=38.0):
    """Smooth faces, with sharp edges where materials meet or the surface
    turns."""
    hard = {M["glass"], M["lamp_front"], M["lamp_rear"], M["glass_lit"], M["lamp_sign"]}
    limit = math.radians(angle)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        fs = e.link_faces
        if len(fs) != 2:
            continue
        a, b = fs[0].material_index, fs[1].material_index
        e.smooth = not ((a != b and (a in hard or b in hard)) or fs[0].normal.angle(fs[1].normal, 0.0) > limit)


def bake_ao(ob, occluders, rays=24, reach=0.6, floor=0.28, encode=False):
    """Ambient occlusion into the vertex colours: dark under the sills, in
    the arches, round the glass. occluders: (object, offset) that shade it.
    With `encode` the shade is stored sRGB-encoded: a parked car's vertex
    colour is multiplied by its copy's paint, an sRGB colour, and the game
    decodes the product."""
    vs = []
    polys = []
    for o, off in occluders:
        base = len(vs)
        me = o.data
        vs += [v.co + off for v in me.vertices]
        polys += [[base + i for i in p.vertices] for p in me.polygons]
    base = len(vs)
    vs += [Vector((-50, -50, 0)), Vector((50, -50, 0)), Vector((50, 50, 0)), Vector((-50, 50, 0))]
    polys.append([base, base + 1, base + 2, base + 3])
    bvh = BVHTree.FromPolygons(vs, polys)
    dirs = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(rays):
        t = (i + 0.5) / rays
        r = math.sqrt(t)
        dirs.append((r * math.cos(golden * i), r * math.sin(golden * i), math.sqrt(1 - t)))
    me = ob.data
    me.calc_normals_split()
    col = me.color_attributes.get("Col") or me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    cache = {}
    for loop in me.loops:
        n = loop.normal
        key = (loop.vertex_index, round(n.x, 1), round(n.y, 1), round(n.z, 1))
        if key not in cache:
            p = me.vertices[loop.vertex_index].co + n * 0.012
            t1 = n.orthogonal().normalized()
            t2 = n.cross(t1)
            hits = 0.0
            for dx, dy, dz in dirs:
                d = t1 * dx + t2 * dy + n * dz
                h = bvh.ray_cast(p, d, reach)
                if h[0] is not None:
                    hits += 1.0 - 0.5 * h[3] / reach
            open_ = 1.0 - hits / rays
            cache[key] = floor + (1.0 - floor) * open_ ** 1.3
        v = cache[key]
        if encode:
            v = 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
        col.data[loop.index].color = (v, v, v, 1.0)
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    me.color_attributes.active_color_index = me.color_attributes.find("Col")


def finish(bm, name, angle=38.0):
    shade(bm, angle)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    ob = to_object(bm, name)
    bm.free()
    me = ob.data
    me.use_auto_smooth = True
    me.auto_smooth_angle = math.pi
    return ob


def triangles(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


def merge_rest(ob):
    """For the game: the palette materials become one, `rest`, each face's
    UV at its swatch; unused materials go."""
    me = ob.data
    uv = me.uv_layers.new(name="UVMap")
    rest = bpy.data.materials.get("rest")
    if rest is None:
        rest = bpy.data.materials.new("rest")
        rest.use_nodes = True
    names = [m.name for m in me.materials]
    used = sorted({p.material_index for p in me.polygons})
    keep = []
    for i in used:
        n = "rest" if names[i] in REST else names[i]
        if n not in keep:
            keep.append(n)
    index = []
    for p in me.polygons:
        n = names[p.material_index]
        u = (REST.index(n) + 0.5) / 16.0 if n in REST else 0.5
        for li in p.loop_indices:
            uv.data[li].uv = (u, 0.5)
        index.append(keep.index("rest" if n in REST else n))
    me.materials.clear()  # (this sets every face's material to the first)
    for n in keep:
        me.materials.append(rest if n == "rest" else bpy.data.materials[n])
    me.polygons.foreach_set("material_index", index)
    me.update()


def empty(name, pos):
    e = bpy.data.objects.new(name, None)
    e.location = V(*pos)
    bpy.context.scene.collection.objects.link(e)
    return e


# --------------------------------------------------------------- a vehicle
def build_body(S, lod):
    cage = Cage(S)
    bm = smooth_form(cage, lod)
    detail(bm, S, lod)
    if not lod:
        grooves(bm)
    if S["axles"]:
        close_bottom(bm)
        bm = cut_arches(bm, S, lod)
    add_parts(bm, S, lod)
    return bm


def merge(into, bm, turn=False, move=(0.0, 0.0, 0.0)):
    """Adds bm to `into`, turned half round and moved (game axes)."""
    if turn:
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"))
    bmesh.ops.translate(bm, verts=bm.verts, vec=V(*move))
    tmp = bpy.data.meshes.new("tmp")
    bm.to_mesh(tmp)
    bm.free()
    into.from_mesh(tmp)
    bpy.data.meshes.remove(tmp)


def build_tram():
    """Three cars joined by bellows, white with a red band: a cab at each
    end, doors and a long band of windows, gear and a pantograph on the roof."""
    bm = bmesh.new()
    bm.faces.layers.int.new("tag")
    bm.faces.layers.int.new("kind")
    step = 10.4
    for end, move, turn in ((True, -step, False), (False, 0.0, False), (True, step, True)):
        merge(bm, build_body(tram_car(end), False), turn, (0.0, 0.0, move))
    for z in (-step / 2, step / 2):
        box(bm, (0.0, 1.72, z), (2.36, 2.7, 0.46), "bellows", skip=("z+", "z-", "y-"))
        box(bm, (0.0, 0.42, z), (2.2, 0.3, 0.9), "bellows", skip=("y+",))
    for z in (-step - 2.6, -step + 2.6, -2.6, 2.6, step - 2.6, step + 2.6):
        box(bm, (0.0, 0.22, z), (2.3, 0.3, 2.0), "bellows", skip=("y+",))
    for z, length in ((-step, 4.6), (0.0, 2.2), (step, 4.6)):
        made = box(bm, (0.0, 3.27, z + (2.2 if z == 0.0 else 0.4 * (1 if z < 0 else -1))), (1.7, 0.3, length), "grey", skip=("y-",))
        chamfer(bm, [f for f in made if f.normal.z > 0.8], 0.06)
    # the pantograph, on the middle car
    box(bm, (0.0, 3.2, -1.6), (1.2, 0.12, 1.5), "grey", skip=("y-",))
    for side in (1, -1):
        bar(bm, (side * 0.45, 3.26, -1.0), (side * 0.3, 3.62, -1.7), 0.05, 0.05, "trim")
        bar(bm, (side * 0.3, 3.62, -1.7), (side * 0.38, 4.0, -1.15), 0.045, 0.045, "trim")
    bar(bm, (-0.75, 4.0, -1.15), (0.75, 4.0, -1.15), 0.09, 0.04, "trim")
    body = finish(bm, "body")
    bake_ao(body, [(body, Vector((0, 0, 0)))], reach=1.0)
    return body


def taxi_sign(S):
    """The roof sign of a taxi (it lights up at night), an object of its own."""
    bm = bmesh.new()
    y = S["H"] - 0.02
    box(bm, (0.0, y + 0.012, 0.25), (0.5, 0.03, 0.2), "trim", skip=("y-",))
    made = box(bm, (0.0, y + 0.085, 0.25), (0.56, 0.13, 0.16), "lamp_sign", skip=("y-",))
    chamfer(bm, [f for f in made if f.normal.z > 0.8], 0.025)
    ob = finish(bm, "taxi_sign", 30.0)
    bake_ao(ob, [(ob, Vector((0, 0, 0)))], floor=0.6)
    return ob


def wheel_places(S):
    w = S["wheel"]
    x = S["W"] / 2 - w.get("inset", 0.02) - w["w"] / 2
    f, r = S["axles"]
    return {"wheel_fl": (-x, w["r"], f), "wheel_rl": (-x, w["r"], r), "wheel_fr": (x, w["r"], f), "wheel_rr": (x, w["r"], r)}


def add_wheels(bm, S, lod):
    """Four wheels into bm (the parked car's)."""
    for name, pos in wheel_places(S).items():
        wb = wheel_mesh(S["wheel"], lod)
        if pos[0] > 0:
            bmesh.ops.rotate(wb, verts=wb.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"))
        bmesh.ops.translate(wb, verts=wb.verts, vec=V(*pos))
        tmp = bpy.data.meshes.new("tmp")
        wb.to_mesh(tmp)
        wb.free()
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)


def build_car(S):
    """body, wheel, parked (or None) and the empties of one car."""
    body = finish(build_body(S, False), "body")
    wheel = finish(wheel_mesh(S["wheel"], False), "wheel", 50.0)
    places = wheel_places(S)
    occ = [(body, Vector((0, 0, 0)))] + [(wheel, V(*p)) for p in places.values()]
    bake_ao(body, occ)
    bake_ao(wheel, [(wheel, Vector((0, 0, 0)))], floor=0.4)
    parked = None
    if S.get("parked", False):
        pb = build_body(S, True)
        add_wheels(pb, S, True)
        for f in pb.faces:
            # a parked car's lamps do not light: plain lenses, in the palette
            if f.material_index == M["lamp_front"]:
                f.material_index = M["lens_w"]
            elif f.material_index == M["lamp_rear"]:
                f.material_index = M["lens_r"]
        parked = finish(pb, "parked", 44.0)
        bake_ao(parked, [(parked, Vector((0, 0, 0)))], floor=0.35, encode=True)
    empties = [empty(n, p) for n, p in places.items()]
    empties.append(empty("plate_front", S.get("_plate_F", (0, 0.45, -S["L"] / 2))))
    empties.append(empty("plate_rear", S.get("_plate_B", (0, 0.45, S["L"] / 2))))
    return body, wheel, parked, empties


def bounds(ob):
    cs = [game(v.co) for v in ob.data.vertices]
    lo = [min(c[i] for c in cs) for i in range(3)]
    hi = [max(c[i] for c in cs) for i in range(3)]
    return lo, hi


# ------------------------------------------------------------------ render
def setup_render(samples=24, size=(640, 400)):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    nt = world.node_tree
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "PREETHAM"
    sky.sun_direction = Vector((-0.45, 0.55, 0.7)).normalized()
    sky.turbidity = 3.0
    bg = nt.nodes["Background"]
    bg.inputs["Strength"].default_value = 0.55
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    scene.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 2.6
    sun.angle = math.radians(3)
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = Vector((-0.45, 0.55, 0.7)).to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(so)
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.2, 0.2, 0.2, 1)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.85
    gb = bmesh.new()
    bmesh.ops.create_grid(gb, x_segments=1, y_segments=1, size=80)
    gme = bpy.data.meshes.new("ground")
    gb.to_mesh(gme)
    gme.materials.append(gm)
    scene.collection.objects.link(bpy.data.objects.new("ground", gme))
    cam = bpy.data.cameras.new("cam")
    cam.lens = 42
    co = bpy.data.objects.new("cam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    return co


VIEWS = {
    "f34": ((-3.1, 1.45, -5.3), (0.0, 0.62, 0.0)),
    "side": ((-7.6, 1.05, 0.0), (0.0, 0.66, 0.0)),
    "r34": ((3.3, 1.55, 5.5), (0.0, 0.62, 0.0)),
    "rear": ((0.0, 2.3, 7.6), (0.0, 0.75, 0.0)),
    "front": ((0.0, 1.2, -7.2), (0.0, 0.66, 0.0)),
    "top": ((-3.0, 6.5, 3.5), (0.0, 0.4, 0.0)),
}


def render_views(cam, out, name, scale=1.0, views=None):
    for view, (eye, look) in VIEWS.items():
        if views and view not in views:
            continue
        e = V(eye[0] * scale, eye[1] * scale, eye[2] * scale)
        t = V(look[0], look[1] * scale, look[2])
        cam.location = e
        cam.rotation_euler = (t - e).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.render.filepath = os.path.join(out, "%s_%s.png" % (name, view))
        bpy.ops.render.render(write_still=True)


def show_backfaces():
    """Preview only: faces seen from behind turn pink (inside-out faces)."""
    for m in bpy.data.materials:
        if not m.use_nodes or m.name in ("ground",):
            continue
        nt = m.node_tree
        out = [n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"][0]
        b = nt.nodes.get("Principled BSDF")
        if b is None:
            continue
        mix = nt.nodes.new("ShaderNodeMixShader")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (1, 0, 0.8, 1)
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        nt.links.new(geo.outputs["Backfacing"], mix.inputs["Fac"])
        nt.links.new(b.outputs["BSDF"], mix.inputs[1])
        nt.links.new(em.outputs["Emission"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])


# ------------------------------------------------------------------- specs
def car_ops(frame="paint", side_frame="trim", bezel="chrome", grille_ring="chrome", bumper="paint", rear_ring="trim"):
    return {
        "ws": {"mat": "glass", "inset": 0.04, "ring": frame, "depth": -0.004},
        "sw": {"mat": "glass", "inset": 0.032, "lod_inset": 0.032, "ring": side_frame, "depth": -0.004},
        "rw": {"mat": "glass", "inset": 0.04, "ring": frame, "depth": -0.004},
        "lf": {"mat": "lamp_front", "inset": 0.016, "ring": bezel, "depth": -0.005},
        "lr": {"mat": "lamp_rear", "inset": 0.01, "ring": rear_ring, "depth": -0.003},
        "amber": {"mat": "amber", "inset": 0.01, "ring": "trim", "depth": -0.003},
        "grille": {"mat": "trim", "inset": 0.014, "ring": grille_ring, "depth": -0.018},
        "intake": {"mat": "trim", "inset": 0.02, "ring": bumper, "depth": -0.02},
        "recess": {"mat": "paint", "inset": 0.018, "ring": "paint", "depth": -0.016},
        "bumper": {"mat": bumper},
        "plastic": {"mat": "plastic"},
        "dark": {"mat": "trim"},
        "grey": {"mat": "grey"},
        "band": {"mat": "band"},
    }


def lod_loops(n):
    """Loops the parked car does without: the sill row, the line half way
    across the top, the inner column of the nose and tail."""
    return [("long", 1, 0, n - 1), ("long", 7, 0, n - 1), ("capcol", "F", 1, 0, 5), ("capcol", "B", 1, 0, 5), ("caprow", "F", 1, 0, 3), ("caprow", "B", 1, 0, 3)]


def petite():
    """A small five-door hatchback, the starter car."""
    sh = [(-1.80, 0.76), (-1.62, 0.795), (-1.22, 0.845), (-0.80, 0.875), (0.25, 0.905), (0.87, 0.925), (1.45, 0.945), (1.84, 0.95)]
    belt = [(z, y + (0.035 if z < -1.7 else 0.045)) for z, y in sh]
    return {
        "name": "petite", "L": 3.90, "W": 1.72, "H": 1.47, "parked": True,
        "wheel": {"r": 0.31, "w": 0.19, "rim": 0.2, "spokes": 5, "spoke_in": 0.07, "spoke_out": 0.055},
        "axles": (-1.22, 1.23), "arch_lip": (0.016, "paint"),
        "rows": [
            ("bot", [(-1.80, 0.24), (-1.3, 0.20), (1.3, 0.20), (1.84, 0.30)], -0.055),
            ("sill", [(-1.80, 0.36), (-1.22, 0.33), (1.0, 0.33), (1.84, 0.44)], -0.02),
            ("waist", [(-1.80, 0.50), (-0.8, 0.50), (0.87, 0.52), (1.84, 0.63)], -0.004),
            ("mid", [(-1.80, 0.62), (-1.62, 0.64), (-1.22, 0.67), (-0.8, 0.69), (0.87, 0.72), (1.45, 0.76), (1.84, 0.78)], 0.0),
            ("sh", sh, -0.008),
            ("belt", belt, -0.055),
        ],
        "hw": [(-1.80, 0.71), (-1.62, 0.82), (-1.22, 0.855), (-0.8, 0.86), (0.87, 0.86), (1.45, 0.855), (1.72, 0.835), (1.84, 0.785)],
        "nose": [0.06, 0.01, 0.0, 0.015, 0.045, 0.085], "tail": [-0.06, -0.01, 0.0, -0.03, -0.055, -0.075],
        "bow_f": 0.15, "bow_r": 0.10,
        "cap_f": {"*": [0.0, 0.40, 0.80], 3: [0.0, 0.30, 0.56], 4: [0.0, 0.30, 0.56]},
        "cap_b": {"*": [0.0, 0.46, 0.80]},
        "stations": [
            (-1.80, deck(0.42, 0.82)),
            (-1.62, deck(0.60, 0.88)),
            (-1.22, deck(0.71, 0.935)),
            (-0.80, deck(0.76, 0.965, dz0=-0.22)),
            (-0.30, roof(-0.22, 1.42, 0.60, dz0=-0.08)),
            (0.25, roof(0.25, 1.47, 0.63)),
            (0.87, roof(0.85, 1.465, 0.63)),
            (1.18, roof(1.20, 1.45, 0.62)),
            (1.45, roof(1.50, 1.41, 0.60, dz0=0.05)),
            (1.72, deck(0.72, 1.02, dzt=0.03, dz0=0.07)),
            (1.84, deck(0.64, 1.01)),
        ],
        "tags": [
            (("S", 3, 4, 6, 8), "ws"),
            (("S", 3, 5, 5, 6), "sw1"), (("S", 5, 6, 5, 6), "sw2"), (("S", 6, 7, 5, 6), "sw3"),
            (("S", 8, 9, 6, 8), "rw"),
            (("F", 3, 4, 2, 3), "lf"), (("S", 0, 1, 3, 4), "lf"),
            (("F", 3, 4, 0, 2), "grille"),
            (("F", 1, 2, 0, 2), "intake"),
            (("B", 2, 4, 2, 3), "lr"), (("S", 9, 10, 2, 4), "lr"),
            (("B", 2, 3, 0, 1), "recess"),
            (("B", 0, 1, 0, 2), "dark"),
        ],
        "marks": [
            (("ring", 3, 0, 5), 1), (("ring", 5, 0, 5), 1), (("ring", 6, 0, 5), 1),
            (("long", 6, 0, 3), 1),
            (("ring", 1, 1, 3), 1),
            (("caprow", "B", 2, 1, 2), 1), (("long", 2, 8, 10), 1),
            (("long", 6, 8, 9), 1), (("capcol", "B", 2, 4, 5), 1),
        ],
        "creases": [(("long", 4, 0, 10), 0.8), (("long", 5, 0, 10), 0.4), (("long", 6, 3, 9), 0.6), (("long", 1, 0, 10), 0.3),
                    (("ring", 0, 0, 5), 0.25), (("ring", 10, 0, 8), 0.5)],
        "lod_dissolve": lod_loops(11),
        "ops": car_ops(bezel="trim"),
        "parts": [("mirror", -0.62, 0.99), ("handle", -0.02, 0.83), ("handle", 0.62, 0.85),
                  ("wiper", (-0.42, -0.88), (0.08, -0.93)), ("wiper", (0.12, -0.9), (0.56, -0.8)), ("wiper", (0.0, 1.71), (0.3, 1.69)),
                  ("plate", "F", 0.56), ("plate", "B", 0.705), ("exhaust", -0.42, 0.275, 1.76)],
    }


def berline(taxi=False):
    """A 1990s three-box saloon: grey bumpers, a rubbing strip, square lamps."""
    sh = [(-2.10, 0.735), (-1.88, 0.78), (-1.36, 0.84), (-0.86, 0.88), (0.33, 0.90), (0.92, 0.91), (2.14, 0.915)]
    belt = [(z, y + (0.03 if z < -2.0 else 0.045)) for z, y in sh]
    return {
        "name": "berline", "L": 4.50, "W": 1.76, "H": 1.43, "parked": True,
        "wheel": {"r": 0.315, "w": 0.19, "rim": 0.195, "spokes": 8, "spoke_in": 0.05, "spoke_out": 0.085, "hub": 0.07, "dish": 0.035},
        "axles": (-1.36, 1.36), "arch_lip": (0.014, "paint"),
        "rows": [
            ("bot", [(-2.10, 0.27), (-1.75, 0.21), (1.7, 0.21), (2.14, 0.30)], -0.055),
            ("sill", [(-2.10, 0.40), (-1.36, 0.33), (1.33, 0.33), (2.14, 0.44)], -0.02),
            ("waist", [(-2.10, 0.53), (-0.86, 0.52), (0.92, 0.53), (2.14, 0.62)], -0.004),
            ("mid", [(-2.10, 0.60), (-1.88, 0.63), (-1.36, 0.67), (-0.86, 0.70), (0.92, 0.72), (2.14, 0.71)], 0.0),
            ("sh", sh, -0.008),
            ("belt", belt, -0.055),
        ],
        "hw": [(-2.10, 0.75), (-1.88, 0.85), (-1.36, 0.875), (-0.86, 0.88), (0.95, 0.88), (1.50, 0.875), (1.88, 0.865), (2.05, 0.845), (2.14, 0.79)],
        "nose": [0.05, 0.0, -0.01, 0.02, 0.04, 0.07], "tail": [-0.05, 0.0, 0.01, -0.03, -0.04, -0.05],
        "bow_f": 0.14, "bow_r": 0.10,
        "cap_f": {"*": [0.0, 0.42, 0.82], 3: [0.0, 0.25, 0.50], 4: [0.0, 0.25, 0.50]},
        "cap_b": {"*": [0.0, 0.45, 0.84], 3: [0.0, 0.33, 0.60], 4: [0.0, 0.33, 0.60]},
        "stations": [
            (-2.10, deck(0.50, 0.79)),
            (-1.93, deck(0.66, 0.845)),
            (-1.36, deck(0.75, 0.925)),
            (-0.86, deck(0.775, 0.97, dz0=-0.16)),
            (-0.32, roof(-0.30, 1.395, 0.615, dz0=-0.08)),
            (0.33, roof(0.33, 1.43, 0.645)),
            (0.95, roof(0.98, 1.40, 0.62, dz0=0.05)),
            (1.50, deck(0.76, 1.0, dz0=0.08)),
            (1.88, deck(0.72, 0.995)),
            (2.05, deck(0.66, 0.985)),
            (2.14, deck(0.60, 0.975)),
        ],
        "tags": [
            (("S", 3, 4, 6, 8), "ws"),
            (("S", 3, 5, 5, 6), "sw1"), (("S", 5, 6, 5, 6), "sw2"),
            (("S", 6, 7, 6, 8), "rw"),
            (("F", 3, 4, 2, 3), "lf"), (("S", 0, 1, 3, 4), "amber"),
            (("F", 3, 4, 0, 2), "grille"),
            (("F", 1, 3, 0, 3), "bumper"), (("S", 0, 2, 1, 3), "bumper"),
            (("F", 0, 1, 0, 1), "intake"),
            (("B", 3, 4, 2, 3), "lr"), (("S", 9, 10, 3, 4), "lr"),
            (("B", 1, 2, 0, 3), "bumper"), (("S", 8, 10, 1, 2), "bumper"),
            (("B", 3, 4, 0, 1), "recess"),
        ],
        "marks": [
            (("ring", 3, 0, 5), 1), (("ring", 5, 0, 5), 1), (("ring", 6, 0, 5), 1),
            (("long", 6, 0, 3), 1),
            (("long", 6, 7, 10), 1), (("capcol", "B", 2, 4, 5), 1), (("caprow", "B", 3, 1, 2), 1),
            (("long", 2, 2, 8), 2),
        ],
        "creases": [(("long", 4, 0, 10), 0.8), (("long", 5, 0, 10), 0.4), (("long", 6, 3, 7), 0.6), (("long", 1, 0, 10), 0.3),
                    (("ring", 0, 0, 5), 0.3), (("ring", 10, 0, 8), 0.5), (("long", 6, 7, 10), 0.3), (("long", 6, 0, 3), 0.2)],
        "lod_dissolve": lod_loops(11),
        "ops": car_ops(side_frame="trim", bumper="plastic"),
        "handle_mat": "trim", "mirror_mat": "trim",
        "parts": [("mirror", -0.70, 0.985), ("handle", -0.06, 0.815), ("handle", 0.66, 0.825),
                  ("wiper", (-0.45, -0.95), (0.06, -1.0)), ("wiper", (0.10, -0.97), (0.58, -0.87)),
                  ("plate", "F", 0.47), ("plate", "B", 0.815), ("exhaust", 0.45, 0.275, 2.07)],
    }


def suv():
    """A compact SUV: tall, dark cladding round the sills and the arches,
    roof rails, lamps that wrap round the tail."""
    sh = [(-2.13, 0.93), (-1.90, 0.975), (-1.38, 1.02), (-0.85, 1.05), (0.35, 1.075), (0.95, 1.09), (1.6, 1.11), (2.17, 1.12)]
    belt = [(z, y + (0.04 if z < -2.0 else 0.05)) for z, y in sh]
    return {
        "name": "suv", "L": 4.54, "W": 1.88, "H": 1.70, "parked": True,
        "wheel": {"r": 0.345, "w": 0.225, "rim": 0.225, "spokes": 5, "spoke_in": 0.085, "spoke_out": 0.075, "hub": 0.06},
        "axles": (-1.38, 1.32), "arch_lip": (0.035, "trim"),
        "rows": [
            ("bot", [(-2.13, 0.33), (-1.7, 0.27), (1.7, 0.27), (2.17, 0.38)], -0.05),
            ("sill", [(-2.13, 0.47), (-1.38, 0.41), (1.32, 0.41), (2.17, 0.54)], -0.012),
            ("waist", [(-2.13, 0.62), (-0.85, 0.62), (0.95, 0.64), (2.17, 0.74)], 0.0),
            ("mid", [(-2.13, 0.77), (-1.9, 0.80), (-1.38, 0.84), (-0.85, 0.86), (0.95, 0.90), (2.17, 0.94)], 0.0),
            ("sh", sh, -0.01),
            ("belt", belt, -0.06),
        ],
        "hw": [(-2.13, 0.80), (-1.90, 0.905), (-1.38, 0.935), (-0.85, 0.94), (0.95, 0.94), (1.6, 0.935), (2.0, 0.915), (2.17, 0.86)],
        "nose": [0.06, 0.01, 0.0, 0.01, 0.03, 0.06], "tail": [-0.07, -0.02, 0.0, -0.02, -0.04, -0.06],
        "bow_f": 0.14, "bow_r": 0.10,
        "cap_f": {"*": [0.0, 0.40, 0.80], 3: [0.0, 0.30, 0.56], 4: [0.0, 0.30, 0.56]},
        "cap_b": {"*": [0.0, 0.40, 0.82]},
        "stations": [
            (-2.13, deck(0.56, 0.995)),
            (-1.90, deck(0.72, 1.06)),
            (-1.38, deck(0.80, 1.115)),
            (-0.85, deck(0.83, 1.15, dz0=-0.20)),
            (-0.25, roof(-0.17, 1.64, 0.66, dz0=-0.08)),
            (0.35, roof(0.35, 1.70, 0.69)),
            (0.95, roof(0.93, 1.70, 0.69)),
            (1.50, roof(1.52, 1.68, 0.68)),
            (1.92, roof(1.98, 1.63, 0.66, dz0=0.04)),
            (2.08, deck(0.77, 1.195, dzt=0.03, dz0=0.05)),
            (2.17, deck(0.70, 1.185)),
        ],
        "tags": [
            (("S", 3, 4, 6, 8), "ws"),
            (("S", 3, 5, 5, 6), "sw1"), (("S", 5, 6, 5, 6), "sw2"), (("S", 6, 7, 5, 6), "sw3"),
            (("S", 8, 9, 6, 8), "rw"),
            (("F", 3, 4, 2, 3), "lf"), (("S", 0, 1, 3, 4), "lf"),
            (("F", 3, 4, 0, 2), "grille"),
            (("F", 1, 2, 0, 2), "intake"),
            (("F", 0, 1, 0, 2), "grey"),
            (("F", 0, 2, 2, 3), "dark"),
            (("S", 0, 10, 0, 1), "dark"),
            (("B", 3, 4, 1, 3), "lr"), (("S", 9, 10, 3, 4), "lr"),
            (("B", 2, 3, 0, 1), "recess"),
            (("B", 0, 1, 0, 3), "dark"),
        ],
        "marks": [
            (("ring", 3, 0, 5), 1), (("ring", 5, 0, 5), 1), (("ring", 6, 0, 5), 1),
            (("long", 6, 0, 3), 1),
            (("caprow", "B", 2, 1, 3), 1), (("long", 2, 8, 10), 1),
            (("long", 6, 8, 9), 1), (("capcol", "B", 2, 4, 5), 1),
        ],
        "creases": [(("long", 4, 0, 10), 0.8), (("long", 5, 0, 10), 0.4), (("long", 6, 3, 9), 0.6), (("long", 1, 0, 10), 0.4),
                    (("ring", 0, 0, 5), 0.3), (("ring", 10, 0, 8), 0.5)],
        "lod_dissolve": [("long", 2, 0, 10), ("long", 7, 0, 10), ("capcol", "F", 1, 0, 5), ("capcol", "B", 1, 0, 5)],
        "ops": car_ops(bezel="trim"),
        "parts": [("mirror", -0.66, 1.17), ("handle", -0.02, 0.995), ("handle", 0.68, 1.01),
                  ("wiper", (-0.45, -0.93), (0.06, -0.99)), ("wiper", (0.10, -0.96), (0.58, -0.86)), ("wiper", (0.0, 2.085), (0.32, 2.07)),
                  ("rail", 0.61, -0.05, 1.85),
                  ("plate", "F", 0.69), ("plate", "B", 0.835), ("exhaust", 0.5, 0.35, 2.1)],
    }


def sport():
    """A low two-door coupe: long bonnet, fastback, wide lamps, a lip on the tail."""
    sh = [(-2.06, 0.62), (-1.80, 0.67), (-1.32, 0.725), (-0.60, 0.76), (0.40, 0.79), (1.0, 0.82), (1.6, 0.85), (2.10, 0.86)]
    belt = [(z, y + (0.03 if z < -2.0 else 0.04)) for z, y in sh]
    return {
        "name": "sport", "L": 4.40, "W": 1.86, "H": 1.22,
        "wheel": {"r": 0.335, "w": 0.24, "rim": 0.24, "spokes": 10, "spoke_in": 0.035, "spoke_out": 0.03, "hub": 0.05, "dish": 0.06},
        "axles": (-1.32, 1.30), "arch_lip": (0.014, "paint"),
        "rows": [
            ("bot", [(-2.06, 0.20), (-1.7, 0.15), (1.7, 0.15), (2.10, 0.24)], -0.05),
            ("sill", [(-2.06, 0.31), (-1.32, 0.27), (1.3, 0.27), (2.10, 0.36)], -0.015),
            ("waist", [(-2.06, 0.42), (-0.6, 0.44), (1.0, 0.46), (2.10, 0.54)], 0.0),
            ("mid", [(-2.06, 0.52), (-1.32, 0.58), (-0.6, 0.60), (1.0, 0.64), (2.10, 0.70)], 0.0),
            ("sh", sh, -0.012),
            ("belt", belt, -0.06),
        ],
        "hw": [(-2.06, 0.78), (-1.80, 0.895), (-1.32, 0.925), (-0.6, 0.93), (1.0, 0.93), (1.6, 0.925), (1.95, 0.905), (2.10, 0.85)],
        "nose": [0.05, 0.0, 0.0, 0.02, 0.05, 0.085], "tail": [-0.05, -0.01, 0.0, -0.01, -0.02, -0.03],
        "bow_f": 0.14, "bow_r": 0.10,
        "cap_f": {"*": [0.0, 0.42, 0.80], 3: [0.0, 0.30, 0.52], 4: [0.0, 0.30, 0.52]},
        "cap_b": {"*": [0.0, 0.40, 0.82]},
        "stations": [
            (-2.06, deck(0.52, 0.675)),
            (-1.80, deck(0.70, 0.745)),
            (-1.32, deck(0.79, 0.805)),
            (-0.60, deck(0.82, 0.835, dz0=-0.20)),
            (0.10, roof(0.18, 1.19, 0.58, dz0=-0.10)),
            (0.60, roof(0.60, 1.22, 0.60)),
            (1.05, roof(1.08, 1.16, 0.57, dz0=0.06)),
            (1.72, deck(0.74, 0.93, dz0=0.10)),
            (1.98, deck(0.70, 0.925)),
            (2.10, deck(0.64, 0.915)),
        ],
        "tags": [
            (("S", 3, 4, 6, 8), "ws"),
            (("S", 3, 6, 5, 6), "sw1"), (("S", 6, 7, 5, 6), "sw2"),
            (("S", 6, 7, 6, 8), "rw"),
            (("F", 3, 4, 2, 3), "lf"), (("S", 0, 1, 3, 4), "lf"),
            (("F", 1, 2, 0, 2), "intake"), (("F", 2, 3, 2, 3), "intake"),
            (("B", 3, 4, 1, 3), "lr"), (("S", 8, 9, 3, 4), "lr"),
            (("B", 2, 3, 0, 1), "recess"),
            (("B", 0, 1, 0, 3), "dark"),
        ],
        "marks": [
            (("ring", 3, 0, 5), 1), (("ring", 6, 0, 5), 1),
            (("long", 6, 0, 3), 1),
            (("long", 6, 7, 9), 1), (("capcol", "B", 2, 4, 5), 1), (("caprow", "B", 2, 1, 3), 1),
        ],
        "creases": [(("long", 4, 0, 9), 0.8), (("long", 5, 0, 9), 0.4), (("long", 6, 3, 7), 0.6), (("long", 1, 0, 9), 0.4),
                    (("ring", 0, 0, 5), 0.3), (("ring", 9, 0, 8), 0.6)],
        "ops": car_ops(side_frame="trim", bezel="trim"),
        "parts": [("mirror", -0.42, 0.87), ("handle", 0.72, 0.735),
                  ("wiper", (-0.45, -0.70), (0.06, -0.76)), ("wiper", (0.10, -0.73), (0.58, -0.62)),
                  ("box", (0.0, 0.955, 2.06), (1.36, 0.035, 0.2), "paint"),
                  ("plate", "F", 0.37), ("plate", "B", 0.62), ("exhaust", 0.42, 0.22, 2.07), ("exhaust", -0.42, 0.22, 2.07)],
    }


def minibus():
    """A 7 m minibus: white, a teal band round its lower half, a folding
    door on the right, a rounded roof."""
    y = lambda v: [(-9.0, v), (9.0, v)]
    win = roof  # shorthand
    full = dict(fall=0.42, x1k=0.80, y1k=0.2)
    return {
        "name": "minibus", "L": 7.0, "W": 2.10, "H": 2.62,
        "wheel": {"r": 0.38, "w": 0.24, "rim": 0.25, "spokes": 6, "spoke_in": 0.09, "spoke_out": 0.1, "hub": 0.09, "dish": 0.03, "well": 0.36},
        "axles": (-2.35, 1.60), "arch_lip": (0.02, "plastic"),
        "rows": [
            ("bot", [(-3.36, 0.42), (-2.9, 0.38), (2.6, 0.38), (3.40, 0.46)], -0.035),
            ("sill", [(-3.36, 0.62), (-2.8, 0.58), (2.6, 0.58), (3.40, 0.64)], -0.01),
            ("waist", y(0.86), 0.0),
            ("mid", y(1.12), 0.0),
            ("sh", y(1.37), -0.004),
            ("belt", y(1.42), -0.03),
        ],
        "hw": [(-3.36, 0.93), (-3.22, 1.02), (-3.0, 1.045), (-2.55, 1.05), (2.9, 1.05), (3.30, 1.04), (3.40, 0.985)],
        "nose": [0.05, 0.0, 0.0, 0.01, 0.03, 0.05], "tail": [-0.04, 0.0, 0.0, 0.0, -0.01, -0.02],
        "bow_f": 0.14, "bow_r": 0.10,
        "cap_f": {"*": [0.0, 0.45, 0.76]},
        "cap_b": {"*": [0.0, 0.45, 0.78]},
        "stations": [
            (-3.36, deck(0.80, 1.45)),
            (-3.22, deck(0.95, 1.46, dz0=-0.10)),
            (-3.00, win(-2.97, 2.36, 0.93, fall=0.10, dz0=-0.10, x1k=0.6, y1k=0.3)),
            (-2.55, win(-2.55, 2.60, 0.96, **full)),
            (-1.80, win(-1.80, 2.62, 0.96, **full)),
            (-0.95, win(-0.95, 2.62, 0.96, **full)),
            (-0.05, win(-0.05, 2.62, 0.96, **full)),
            (0.85, win(0.85, 2.62, 0.96, **full)),
            (1.75, win(1.75, 2.62, 0.96, **full)),
            (2.62, win(2.62, 2.62, 0.96, **full)),
            (3.05, win(3.05, 2.58, 0.96, **full)),
            (3.30, win(3.34, 2.34, 0.93, fall=0.10, dz0=0.05, x1k=0.6, y1k=0.3)),
            (3.36, deck(0.86, 1.72, lift=0.26, dzt=0.02, dz0=0.07)),
            (3.40, deck(0.80, 1.45)),
        ],
        "tags": [
            (("S", 1, 2, 6, 8), "ws"),
            (("S", 1, 3, 5, 6), "sw1"), (("S", 3, 4, 5, 6), "sw2"), (("S", 4, 5, 5, 6), "sw3"), (("S", 5, 6, 5, 6), "sw4"),
            (("S", 6, 7, 5, 6), "sw5"), (("S", 7, 8, 5, 6), "sw6"), (("S", 8, 9, 5, 6), "sw7"), (("S", 9, 10, 5, 6), "sw8"),
            (("S", 11, 12, 6, 8), "rw"),
            (("S", 0, 13, 1, 3), "band"), (("F", 1, 3, 0, 3), "band"), (("B", 1, 3, 0, 3), "band"),
            (("S", 4, 5, 1, 5, "R"), "door"),
            (("F", 2, 3, 2, 3), "lf"), (("F", 2, 3, 0, 2), "grille"),
            (("B", 2, 3, 2, 3), "lr"),
            (("F", 0, 1, 0, 3), "plastic"), (("B", 0, 1, 0, 3), "plastic"), (("S", 0, 1, 0, 1), "plastic"), (("S", 12, 13, 0, 1), "plastic"),
        ],
        "marks": [
            (("ring", 2, 0, 5, "L"), 1), (("ring", 3, 0, 5, "L"), 1),
            (("ring", 9, 0, 5), 1),
        ],
        "creases": [(("long", 4, 0, 13), 0.5), (("long", 5, 0, 13), 0.6), (("long", 6, 2, 11), 0.8), (("long", 1, 0, 13), 0.4),
                    (("ring", 0, 0, 5), 0.4), (("ring", 13, 0, 5), 0.6), (("ring", 2, 5, 8), 0.4), (("ring", 11, 5, 8), 0.4)],
        "ops": dict(car_ops(side_frame="trim", bezel="chrome", grille_ring="band"),
                    door={"mat": "glass", "inset": 0.05, "ring": "trim", "depth": -0.012},
                    sw={"mat": "glass", "inset": 0.04, "ring": "trim", "depth": -0.005},
                    lf={"mat": "lamp_front", "inset": 0.03, "ring": "chrome", "depth": -0.006},
                    lr={"mat": "lamp_rear", "inset": 0.03, "ring": "plastic", "depth": -0.004}),
        "mirror_mat": "trim",
        "parts": [("mirror", -3.08, 1.72),
                  ("wiper", (-0.5, -3.27), (0.1, -3.3)), ("wiper", (0.15, -3.29), (0.72, -3.24)),
                  ("box", (0.0, 2.615, 0.5), (1.2, 0.14, 1.5), "paint"),
                  ("plate", "F", 0.74), ("plate", "B", 0.74)],
    }


def tram_car(end):
    """One car of the tram: `end` True for a car with the driver's cab at
    its front, False for the middle car. 10 m long, from z = -5 to 5."""
    y = lambda v: [(-9.0, v), (9.0, v)]
    full = dict(fall=0.70, x1k=0.82, y1k=0.14)
    rows = [
        ("bot", y(0.30), -0.03),
        ("sill", y(0.55), -0.01),
        ("waist", y(0.93), 0.0),
        ("mid", y(1.10), 0.0),
        ("sh", y(1.24), -0.004),
        ("belt", y(1.30), -0.025),
    ]
    flat = [0.0] * 6
    if end:
        stations = [
            (-4.60, deck(0.80, 1.34)),
            (-4.25, deck(1.12, 1.36, dz0=-0.30)),
            (-3.35, roof(-3.30, 2.86, 1.16, fall=0.32, dz0=-0.20, x1k=0.6, y1k=0.3)),
            (-2.65, roof(-2.65, 3.15, 1.24, **full)),
            (-2.00, roof(-2.00, 3.15, 1.24, **full)),
            (-1.35, roof(-1.35, 3.15, 1.24, **full)),
            (0.05, roof(0.05, 3.15, 1.24, **full)),
            (1.45, roof(1.45, 3.15, 1.24, **full)),
            (2.10, roof(2.10, 3.15, 1.24, **full)),
            (2.75, roof(2.75, 3.15, 1.24, **full)),
            (4.15, roof(4.15, 3.15, 1.24, **full)),
            (4.90, roof(4.90, 3.15, 1.24, **full)),
            (5.00, roof(5.00, 3.15, 1.24, **full)),
        ]
        hw = [(-4.60, 0.98), (-4.25, 1.22), (-3.35, 1.295), (-2.65, 1.30), (5.0, 1.30)]
        tags = [
            (("S", 1, 2, 6, 8), "ws"),
            (("S", 1, 3, 5, 6), "cab"),
            (("S", 3, 4, 1, 6), "door1"), (("S", 4, 5, 1, 6), "door2"),
            (("S", 5, 6, 5, 6), "sw1"), (("S", 6, 7, 5, 6), "sw2"),
            (("S", 7, 8, 1, 6), "door3"), (("S", 8, 9, 1, 6), "door4"),
            (("S", 9, 10, 5, 6), "sw3"),
            (("S", 0, 12, 1, 2), "red"), (("F", 1, 2, 0, 3), "red"),
            (("S", 0, 12, 0, 1), "grey"), (("F", 0, 1, 0, 3), "grey"),
            (("F", 2, 3, 2, 3), "lf"), (("F", 3, 4, 2, 3), "lr"),
            (("F", 2, 4, 0, 2), "dark"),
        ]
        creases = [(("long", 5, 0, 12), 0.6), (("long", 6, 2, 12), 0.8), (("long", 1, 0, 12), 0.4), (("ring", 12, 0, 8), 1.0),
                   (("ring", 0, 0, 5), 0.3)]
        nose = [0.10, 0.02, 0.0, 0.03, 0.08, 0.12]
        bow_f = 0.40
    else:
        zs = [-5.0, -4.9, -4.15, -2.75, -2.10, -1.45, -0.05, 1.35, 2.0, 2.65, 4.05, 4.9, 5.0]
        stations = [(z, roof(z, 3.15, 1.24, **full)) for z in zs]
        hw = [(-5.0, 1.30), (5.0, 1.30)]
        tags = [
            (("S", 2, 3, 5, 6), "sw1"),
            (("S", 3, 4, 1, 6), "door1"), (("S", 4, 5, 1, 6), "door2"),
            (("S", 5, 6, 5, 6), "sw2"), (("S", 6, 7, 5, 6), "sw3"),
            (("S", 7, 8, 1, 6), "door3"), (("S", 8, 9, 1, 6), "door4"),
            (("S", 9, 10, 5, 6), "sw4"),
            (("S", 0, 12, 1, 2), "red"),
            (("S", 0, 12, 0, 1), "grey"),
        ]
        creases = [(("long", 5, 0, 12), 0.6), (("long", 6, 0, 12), 0.8), (("long", 1, 0, 12), 0.4), (("ring", 12, 0, 8), 1.0), (("ring", 0, 0, 8), 1.0)]
        nose = flat
        bow_f = 0.0
    lit = {"mat": "glass_lit", "inset": 0.035, "ring": "trim", "depth": -0.006}
    return {
        "name": "tram", "L": 10.0, "W": 2.6, "H": 3.15,
        "axles": (),
        "rows": rows, "hw": hw, "nose": nose, "tail": flat, "bow_f": bow_f, "bow_r": 0.0,
        "cap_f": {"*": [0.0, 0.42, 0.74]}, "cap_b": {"*": [0.0, 0.42, 0.78]},
        "stations": stations, "tags": tags, "marks": [], "creases": creases,
        "ops": dict(car_ops(), sw=lit, door=dict(lit, inset=0.045), cab={"mat": "glass", "inset": 0.04, "ring": "trim", "depth": -0.005},
                    ws={"mat": "glass", "inset": 0.05, "ring": "trim", "depth": -0.005},
                    red={"mat": "red"},
                    lf={"mat": "lamp_front", "inset": 0.02, "ring": "trim", "depth": -0.004},
                    lr={"mat": "lamp_rear", "inset": 0.035, "ring": "trim", "depth": -0.004}),
        "parts": [("wiper", (-0.6, -4.72), (0.0, -4.83)), ("wiper", (0.1, -4.82), (0.7, -4.7))] if end else [],
    }


SPECS = {"petite": petite, "berline": berline, "suv": suv, "sport": sport, "minibus": minibus}


# -------------------------------------------------------------------- main
def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path, objects):
    for o in bpy.context.scene.objects:
        o.select_set(o in objects)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, use_selection=True, export_yup=True,
                              export_colors=True, export_normals=True, export_texcoords=True, export_materials="EXPORT",
                              export_cameras=False, export_lights=False, export_animations=False)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = None
    render = None
    do_export = True
    views = None
    back = False
    i = 0
    while i < len(args):
        if args[i] == "--only":
            only = args[i + 1].split(",")
            i += 1
        elif args[i] == "--render":
            render = args[i + 1]
            i += 1
        elif args[i] == "--views":
            views = args[i + 1].split(",")
            i += 1
        elif args[i] == "--no-export":
            do_export = False
        elif args[i] == "--backfaces":
            back = True
        elif args[i] == "--paint":
            col = tuple(float(c) for c in args[i + 1].split(","))
            MATERIALS[0] = ("paint", col, 0.45, 0.32)
            i += 1
        i += 1
    os.makedirs(OUT, exist_ok=True)
    for name, make in list(SPECS.items()) + [("tram", None)]:
        if only and name not in only:
            continue
        clear()
        if name == "tram":
            body = build_tram()
            wheel = parked = None
            shown = []
            extra = []
            S = {"L": 31.0}
            lo, hi = bounds(body)
            print("CAR tram: %d tris; size %.2f x %.2f x %.2f" % (triangles(body), hi[0] - lo[0], hi[1], hi[2] - lo[2]))
        else:
            S = make()
            body, wheel, parked, empties = build_car(S)
            extra = empties + ([taxi_sign(S)] if name == "berline" else [])
            lo, hi = bounds(body)
            print("CAR %s: body %d tris, wheel %d tris (car %d), parked %s; size %.2f x %.2f x %.2f (z %.2f..%.2f)" % (
                name, triangles(body), triangles(wheel), triangles(body) + 4 * triangles(wheel), triangles(parked) if parked else "-",
                hi[0] - lo[0], hi[1], hi[2] - lo[2], lo[2], hi[2]))
        if render:
            os.makedirs(render, exist_ok=True)
            cam = setup_render()
            if back:
                show_backfaces()
            shown = []
            if wheel:
                for n, p in wheel_places(S).items():
                    o = bpy.data.objects.new("show_" + n, wheel.data)
                    o.location = V(*p)
                    if p[0] > 0:
                        o.rotation_euler = (0, 0, math.pi)
                    bpy.context.scene.collection.objects.link(o)
                    shown.append(o)
                wheel.hide_render = True
            if parked:
                parked.hide_render = True
            scale = max(1.0, S["L"] / 4.4) if name != "tram" else 4.6
            render_views(cam, render, name, scale, views)
            if parked:
                body.hide_render = True
                for o in shown + extra:
                    o.hide_render = True
                parked.hide_render = False
                render_views(cam, render, name + "_parked", scale, views if views else ["f34", "r34"])
            for o in shown:
                bpy.data.objects.remove(o)
        if do_export:
            objs = [o for o in [body, wheel, parked] if o] + extra
            for o in objs:
                if o.type == "MESH":
                    merge_rest(o)
            export(os.path.join(OUT, name + ".glb"), objs)

main()
