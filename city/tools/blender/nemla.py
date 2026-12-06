"""Nemla, the De9De9 mascot, modelled, rigged and animated from nothing.

Nemla is a full-body plush mascot costume: a very big rounded head with two
friendly eyes and a red smile, two antennae bending forward, a short neck, a
chest with the De9De9 logo, a big round lower body, mitten hands, thick legs
and big feet, all in mint fleece.

    blender -b -noaudio -P city/tools/blender/nemla.py                 # writes assets/models/nemla.glb
    blender -b -noaudio -P city/tools/blender/nemla.py -- --renders /tmp/nemla   # and pictures to look at

How it is made:
  1. The body is one signed distance field (ellipsoids and padded capsules
     joined with smooth unions, so the parts flow into each other with a soft
     fold where they meet), turned into a mesh (surface nets), decimated to a
     phone budget and laid back on the exact surface with its exact normals.
  2. Antennae, eyes, brows, mouth and the logo patch are small meshes laid
     on that surface.
  3. Colour is in the vertices (mint, darker limbs, shade in the folds, the
     seam down the back, red mouth, dark soles) over two small tiling fleece
     textures (colour and normal); the eyes and the logo have their own
     pictures.
  4. A skeleton of 22 bones, automatic weights cleaned by body part.
  5. The animations (idle, walk, jog, run, jump_up, fall, land, wave, cheer,
     sit) are written as functions of time and baked on the bones; the feet
     are placed on the ground and the legs solved from them, so they do not
     slide at the speed the script prints; the antennae follow as damped
     springs, so they lag and wobble.

Blender 4.0, numpy. Nothing is downloaded; the only picture read is the
game's own logo (assets/textures/logo.png).
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
CITY = os.path.normpath(os.path.join(HERE, "..", ".."))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def arg(name, default=None):
    if name in ARGS:
        i = ARGS.index(name)
        return ARGS[i + 1] if i + 1 < len(ARGS) and not ARGS[i + 1].startswith("--") else True
    return default


OUT = arg("--out", os.path.join(CITY, "assets", "models", "nemla.glb"))
RENDERS = arg("--renders")
TRIS_BODY = int(arg("--tris", 6200))

# ---------------------------------------------------------------------------
# Measures (metres). Z is up, Nemla looks towards -Y, Nemla's left is +X.
# ---------------------------------------------------------------------------
HEAD_C = np.array([0.0, -0.025, 1.89])
HEAD_R = np.array([0.52, 0.425, 0.385])   # half width, half depth, height above the middle
HEAD_LOW = 0.355                         # height below the middle (flatter underside)
NECK = (np.array([0.0, 0.01, 1.43]), np.array([0.0, 0.0, 1.60]), 0.135)
CHEST_C = np.array([0.0, 0.0, 1.23])
CHEST_R = np.array([0.305, 0.25, 0.27])
SHOULDER = np.array([0.275, 0.0, 1.345])
BELLY_C = np.array([0.0, -0.01, 0.84])
BELLY_R = np.array([0.455, 0.425, 0.375])
RUMP_C = np.array([0.0, 0.17, 0.75])      # the ant's abdomen, a little behind
RUMP_R = np.array([0.33, 0.3, 0.29])

ARM_DIR = np.array([math.cos(math.radians(44)), 0.0, -math.sin(math.radians(44))])
ARM_A = np.array([0.305, 0.0, 1.36])     # shoulder joint
ARM_B = ARM_A + ARM_DIR * 0.30           # elbow
ARM_C = ARM_B + ARM_DIR * 0.27           # wrist
HAND_C = ARM_C + ARM_DIR * 0.085
HAND_R = np.array([0.128, 0.114, 0.134])

LEG_A = np.array([0.18, 0.03, 0.66])     # hip joint, inside the belly
LEG_B = np.array([0.18, 0.0, 0.37])      # knee
LEG_C = np.array([0.18, 0.03, 0.135])    # ankle
FOOT_C = np.array([0.19, -0.08, 0.09])
FOOT_R = np.array([0.15, 0.25, 0.11])
TOE_C = np.array([0.19, -0.185, 0.12])
TOE_R = 0.135

EYE_X, EYE_Z = 0.185, 1.92
EYE_A, EYE_UP, EYE_DOWN = 0.116, 0.136, 0.106
MOUTH_Z = 1.715
MOUTH_W = 0.235


# ---------------------------------------------------------------------------
# The body as a signed distance field
# ---------------------------------------------------------------------------
def smin(a, b, k):
    """Smooth union: the two shapes meet in a fillet about k wide."""
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def ellipsoid(p, c, r):
    q = (p - c) / r
    k0 = np.sqrt((q * q).sum(1))
    k1 = np.sqrt(((q / r) ** 2).sum(1))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def capsule(p, a, b, ra, rb, bulge=0.0):
    """A padded limb from a to b: radius ra to rb, a little fuller in between."""
    ab = b - a
    h = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    d = np.sqrt((((p - a) - h[:, None] * ab) ** 2).sum(1))
    return d - (ra + (rb - ra) * h + bulge * 4.0 * h * (1.0 - h))


def gauss(x, s):
    return np.exp(-(x / s) ** 2)


def head_sdf(p):
    q = p - HEAD_C
    x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
    up = z > 0
    rz = np.where(up, HEAD_R[2], HEAD_LOW)
    n = np.where(up, 2.15, 3.3)            # a dome above, a flat rounded underside
    t = np.clip(z / HEAD_R[2], -1.0, 1.0)
    rx = HEAD_R[0] * (1.0 - 0.05 * np.maximum(t, 0.0) ** 2)
    ry = HEAD_R[1] * (1.0 - 0.04 * np.maximum(t, 0.0) ** 2)
    m = 2.35
    rho = ((x / rx) ** m + (np.abs(y) / ry) ** m) ** (1.0 / m)
    k = (rho ** n + (np.abs(z) / rz) ** n) ** (1.0 / n)
    k1 = np.sqrt((x / rx ** 2) ** 2 + (y / ry ** 2) ** 2 + (z / rz ** 2) ** 2)
    d = k * (k - 1.0) / np.maximum(k1, 1e-9)
    # the face: sockets for the eyes, a soft hollow for the mouth, cheeks
    front = np.clip(-q[:, 1] / 0.2, 0.0, 1.0)
    ex = x - EYE_X
    ez = p[:, 2] - EYE_Z
    d += 0.012 * front * gauss(np.sqrt(ex * ex + ez * ez), 0.1)
    mz = p[:, 2] - (MOUTH_Z - 0.02) - 0.25 * x * x
    d += 0.016 * front * gauss(x, 0.2) * gauss(mz, 0.055)
    cz = p[:, 2] - 1.775
    d -= 0.014 * front * gauss(x - 0.33, 0.09) * gauss(cz, 0.07)
    return d


def parts_sdf(p):
    """Distances to each part of the body, for p (N, 3). Paired parts are
    given for the left side and mirrored."""
    m = p.copy()
    m[:, 0] = np.abs(m[:, 0])
    out = {}
    out["head"] = head_sdf(p)
    out["neck"] = capsule(p, NECK[0], NECK[1], NECK[2], NECK[2] * 0.96)
    chest = ellipsoid(p, CHEST_C, CHEST_R)
    out["chest"] = smin(chest, ellipsoid(m, SHOULDER, np.array([0.13, 0.125, 0.125])), 0.09)
    belly = ellipsoid(p, BELLY_C, BELLY_R)
    out["belly"] = smin(belly, ellipsoid(p, RUMP_C, RUMP_R), 0.16)
    out["arm_u"] = capsule(m, ARM_A, ARM_B, 0.106, 0.098, 0.008)
    out["arm_l"] = capsule(m, ARM_B, ARM_C, 0.098, 0.088, 0.01)
    hand = ellipsoid(m, HAND_C, HAND_R)
    thumb = capsule(m, HAND_C + np.array([-0.02, -0.05, 0.03]), HAND_C + np.array([-0.035, -0.125, 0.055]), 0.046, 0.04)
    out["hand"] = smin(hand, thumb, 0.035)
    out["leg_u"] = capsule(m, LEG_A, LEG_B, 0.145, 0.135, 0.006)
    out["leg_l"] = capsule(m, LEG_B, LEG_C, 0.135, 0.12, 0.01)
    foot = smin(ellipsoid(m, FOOT_C, FOOT_R), ellipsoid(m, TOE_C, np.array([TOE_R, TOE_R * 1.1, TOE_R * 0.95])), 0.06)
    out["foot"] = foot
    return out


def body_sdf(p):
    s = parts_sdf(p)
    torso = smin(s["belly"], s["chest"], 0.075)      # a waist between the two
    torso = smin(torso, s["neck"], 0.05)
    body = smin(torso, s["head"], 0.03)              # the head sits on the collar with a fold
    leg = smin(s["leg_u"], s["leg_l"], 0.035)
    leg = smin(leg, s["foot"], 0.03)
    arm = smin(s["arm_u"], s["arm_l"], 0.03)
    arm = smin(arm, s["hand"], 0.028)
    body = smin(body, leg, 0.04)
    body = smin(body, arm, 0.05)
    return np.maximum(body, -p[:, 2])               # the soles are flat on the ground


def sdf_normal(p, e=0.004):
    g = np.empty_like(p)
    for i in range(3):
        o = np.zeros(3)
        o[i] = e
        g[:, i] = body_sdf(p + o) - body_sdf(p - o)
    g /= np.maximum(np.sqrt((g * g).sum(1))[:, None], 1e-12)
    return g


def project(p, rounds=4):
    """Lays points exactly on the body's surface."""
    p = p.copy()
    e = 0.003
    for _ in range(rounds):
        d = body_sdf(p)
        g = np.empty_like(p)
        for i in range(3):
            o = np.zeros(3)
            o[i] = e
            g[:, i] = (body_sdf(p + o) - body_sdf(p - o)) / (2 * e)
        gg = np.maximum((g * g).sum(1), 1e-9)
        p -= g * (d / gg)[:, None]
    return p


def surface_nets(f, lo, hi, h):
    """Mesh of f = 0 over the box lo..hi with cells of size h: one vertex in
    every cell the surface crosses, one quad across every crossed edge."""
    n = np.ceil((np.array(hi) - np.array(lo)) / h).astype(int) + 1
    ax = [lo[i] + h * np.arange(n[i]) for i in range(3)]
    gx, gy, gz = np.meshgrid(*ax, indexing="ij")
    pts = np.stack([gx.ravel(), gy.ravel(), gz.ravel()], 1)
    v = np.empty(len(pts))
    for s in range(0, len(pts), 400000):
        v[s:s + 400000] = f(pts[s:s + 400000])
    v = v.reshape(n)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]

    def corner(c):
        return v[c[0]:n[0] - 1 + c[0], c[1]:n[1] - 1 + c[1], c[2]:n[2] - 1 + c[2]]

    acc = np.zeros((n[0] - 1, n[1] - 1, n[2] - 1, 3))
    cnt = np.zeros((n[0] - 1, n[1] - 1, n[2] - 1))
    for a in corners:
        for b in corners:
            if b <= a or sum(abs(a[i] - b[i]) for i in range(3)) != 1:
                continue
            va, vb = corner(a), corner(b)
            cross = (va < 0) != (vb < 0)
            t = np.where(cross, va / np.where(cross, va - vb, 1.0), 0.0)
            for i in range(3):
                acc[..., i] += np.where(cross, a[i] + t * (b[i] - a[i]), 0.0)
            cnt += cross
    active = cnt > 0
    index = -np.ones(active.shape, dtype=np.int64)
    index[active] = np.arange(active.sum())
    cell = np.argwhere(active)
    verts = np.array(lo) + h * (cell + acc[active] / cnt[active][:, None])
    quads = []
    inside = v < 0
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        sl_a = [slice(None)] * 3
        sl_b = [slice(None)] * 3
        sl_a[axis] = slice(0, n[axis] - 1)
        sl_b[axis] = slice(1, n[axis])
        sl_a[u] = sl_b[u] = slice(1, n[u] - 1)
        sl_a[w] = sl_b[w] = slice(1, n[w] - 1)
        ia, ib = inside[tuple(sl_a)], inside[tuple(sl_b)]
        edges = np.argwhere(ia != ib)
        flip = ib[ia != ib]
        base = edges.copy()
        base[:, u] += 1
        base[:, w] += 1                      # the node's own index
        q = []
        for du, dw in ((-1, -1), (0, -1), (0, 0), (-1, 0)):
            c = base.copy()
            c[:, u] += du
            c[:, w] += dw
            q.append(index[c[:, 0], c[:, 1], c[:, 2]])
        q = np.stack(q, 1)
        q[flip] = q[flip][:, ::-1]
        quads.append(q)
    return verts, np.concatenate(quads)


# ---------------------------------------------------------------------------
# Blender helpers
# ---------------------------------------------------------------------------
def srgb(hex_):
    """A hex colour as linear RGB (what vertex colours and glTF hold)."""
    c = [int(hex_.lstrip("#")[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return np.array([x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c])


FLEECE_GAIN = 1.0                      # (the fleece texture itself is a little under white)
MINT = srgb("#7fd4b6") * FLEECE_GAIN
MINT_DARK = srgb("#69c3a4") * FLEECE_GAIN
INK = srgb("#2c3a41")
RED = srgb("#d23a40")
RED_DARK = srgb("#8f1f27")
TONGUE = srgb("#f0696d")
SOLE = srgb("#33403f")
WHITE = np.array([1.0, 1.0, 1.0])
TILE = 0.25                            # metres covered by one repeat of the fleece textures
FLEECE, EYES, LOGO = 0, 1, 2           # material slots


def activate(ob):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def box_uv(co, normal):
    """Fleece UVs for one face corner: the texture laid along the two axes
    the face looks least along, one repeat every TILE metres."""
    a = int(np.argmax(np.abs(normal)))
    u, v = ((1, 2), (0, 2), (0, 1))[a]
    return co[u] / TILE, co[v] / TILE


def piece(name, verts, faces, color, slot=FLEECE, uv=None, weights=None, face_color=None, body=False):
    """One part of the model as a Blender object: verts (N, 3), faces (lists
    of indices), color: one linear RGB or one per vertex, uv: one per vertex
    (the fleece is box-mapped when None), weights: {bone: weight or array}."""
    verts = np.asarray(verts, dtype=float)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    color = np.asarray(color, dtype=float)
    if color.ndim == 1:
        color = np.tile(color, (len(verts), 1))
    col = mesh.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    uvl = mesh.uv_layers.new(name="UVMap")
    flag = mesh.attributes.new("is_body", "INT", "POINT")
    for v in flag.data:
        v.value = 1 if body else 0
    for poly in mesh.polygons:
        poly.use_smooth = True
        poly.material_index = slot
        for li in poly.loop_indices:
            vi = mesh.loops[li].vertex_index
            c = color[vi] if face_color is None or face_color[poly.index] is None else face_color[poly.index]
            col.data[li].color = (min(c[0], 1.0), min(c[1], 1.0), min(c[2], 1.0), 1.0)
            uvl.data[li].uv = uv[vi] if uv is not None else box_uv(verts[vi], poly.normal)
    for bone, w in (weights or {}).items():
        g = ob.vertex_groups.new(name=bone)
        w = np.broadcast_to(np.asarray(w, dtype=float), (len(verts),))
        for i in range(len(verts)):
            if w[i] > 1e-4:
                g.add([i], float(w[i]), "REPLACE")
    return ob


def facing(verts, faces, out):
    """The faces turned so that they look along `out` (one direction per face)."""
    verts = np.asarray(verts)
    res = []
    for f, o in zip(faces, out):
        n = np.cross(verts[f[1]] - verts[f[0]], verts[f[2]] - verts[f[0]])
        res.append(list(f) if n @ o >= 0 else list(f)[::-1])
    return res


def on_body(verts, faces):
    """Faces of a patch laid on the body, turned to look away from it."""
    verts = np.asarray(verts)
    centres = np.array([verts[list(f)].mean(0) for f in faces])
    return facing(verts, faces, sdf_normal(centres, 0.02))


def front_point(x, z, inside_y=0.0):
    """The points of the body's front surface at (x, z)."""
    x = np.atleast_1d(np.asarray(x, dtype=float))
    z = np.atleast_1d(np.asarray(z, dtype=float))
    lo = np.full(len(x), -0.8)
    hi = np.full(len(x), inside_y)
    for _ in range(26):
        mid = 0.5 * (lo + hi)
        inside = body_sdf(np.stack([x, mid, z], 1)) < 0
        hi = np.where(inside, mid, hi)
        lo = np.where(inside, lo, mid)
    return np.stack([x, 0.5 * (lo + hi), z], 1)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------------------
# The model
# ---------------------------------------------------------------------------
SEAM_W = 0.007                         # half the width of the seam down the back
SEAM_Y, SEAM_Z = 0.0, 0.42             # it runs behind this y, above this z


def build_body():
    verts, quads = surface_nets(body_sdf, (-1.0, -0.56, -0.06), (1.0, 0.64, 2.34), 0.02)
    verts = project(verts, 3)
    mesh = bpy.data.meshes.new("hi")
    mesh.from_pydata([tuple(v) for v in verts], [], [tuple(int(i) for i in q) for q in quads])
    ob = bpy.data.objects.new("hi", mesh)
    bpy.context.scene.collection.objects.link(ob)
    activate(ob)
    mod = ob.modifiers.new("decimate", "DECIMATE")
    mod.ratio = TRIS_BODY / (2.0 * len(quads))
    mod.use_symmetry = True
    mod.symmetry_axis = "X"
    mod.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    # a clean line round each foot, where the dark sole starts
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0.032), plane_no=(0, 0, 1))
    # and three lines close together down the back, for the suit's seam
    for x in (-SEAM_W, 0.0, SEAM_W):
        back = [f for f in bm.faces if f.calc_center_median().y > SEAM_Y - 0.05 and f.calc_center_median().z > SEAM_Z - 0.05]
        geom = set(back)
        for f in back:
            geom.update(f.verts)
            geom.update(f.edges)
        bmesh.ops.bisect_plane(bm, geom=list(geom), plane_co=(x, 0, 0), plane_no=(1, 0, 0))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.002)
    bm.verts.index_update()
    co = np.array([v.co[:] for v in bm.verts])
    faces, seen = [], set()
    for f in bm.faces:
        key = frozenset(v.index for v in f.verts)
        if len(key) == 3 and key not in seen:        # the cut can leave a face twice
            seen.add(key)
            faces.append([v.index for v in f.verts])
    bm.free()
    bpy.data.objects.remove(ob)
    low = co[:, 2] < 0.04
    co[~low] = project(co[~low], 3)

    # colour: mint, darker limbs, shade in the folds, dark soles
    normal = sdf_normal(co)
    s = parts_sdf(co)
    limb = np.minimum.reduce([s["arm_u"], s["arm_l"], s["leg_u"], s["leg_l"], s["neck"]])
    rest = np.minimum.reduce([s["head"], s["chest"], s["belly"], s["hand"], s["foot"]])
    dark = smoothstep(-0.02, 0.02, rest - limb)
    ao = np.ones(len(co))
    for h, w in ((0.03, 0.3), (0.07, 0.35), (0.16, 0.35)):
        ao -= w * (1.0 - np.clip(body_sdf(co + normal * h) / h, 0.0, 1.0))
    color = (MINT[None, :] * (1 - dark[:, None]) + MINT_DARK[None, :] * dark[:, None]) * (0.6 + 0.4 * ao[:, None])
    # the seam: a thin darker line from under the belly up the back and over the back of the head
    seam = ((np.abs(co[:, 0]) < 0.3 * SEAM_W) * smoothstep(SEAM_Y, SEAM_Y + 0.12, co[:, 1])
            * smoothstep(SEAM_Z, SEAM_Z + 0.1, co[:, 2]))
    color = color * (1.0 - 0.42 * seam[:, None])
    centres = np.array([co[f].mean(0) for f in faces])
    face_color = [SOLE if c[2] < 0.031 else None for c in centres]
    faces = on_body(co, faces)
    ob = piece("body", co, faces, color, face_color=face_color, body=True)
    print("body: %d vertices, %d triangles" % (len(co), len(faces)))
    return ob, co, faces


def tube(path, radii, sides=10):
    """A tube along `path` (K, 3) with one radius per point, closed by a
    point at its far end. Returns verts, faces (looking outwards) and each
    vertex's index along the path."""
    path = np.asarray(path, dtype=float)
    verts, faces, along = [], [], []
    ref = np.array([1.0, 0.0, 0.0])
    rings = len(path) - 1
    for i in range(rings):
        t = path[i + 1] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        u = np.cross(t, ref)
        u /= np.linalg.norm(u)
        w = np.cross(t, u)
        for k in range(sides):
            a = 2 * math.pi * k / sides
            verts.append(path[i] + radii[i] * (math.cos(a) * u + math.sin(a) * w))
            along.append(i)
    for i in range(rings - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            faces.append([a, b, b + sides, a + sides])
    verts.append(path[-1])
    along.append(rings)
    for k in range(sides):
        faces.append([(rings - 1) * sides + k, (rings - 1) * sides + (k + 1) % sides, len(verts) - 1])
    verts = np.array(verts)
    out = []
    for f in faces:
        i = min(along[j] for j in f)
        out.append(verts[f].mean(0) - 0.5 * (path[i] + path[min(i + 1, rings)]))
    return verts, facing(verts, faces, out), np.array(along)


ANT = [np.array(p) for p in ((0.215, 0.03, 2.2), (0.25, 0.06, 2.44), (0.31, 0.03, 2.62), (0.335, -0.115, 2.69))]
ANT_BALL = 0.074


def bezier(p, t):
    return ((1 - t) ** 3) * p[0] + 3 * ((1 - t) ** 2) * t * p[1] + 3 * (1 - t) * t * t * p[2] + (t ** 3) * p[3]


def build_antenna(side):
    """A stalk that rises from the head and bends forward, ending in a ball."""
    name = "ant%d_" + ("L" if side > 0 else "R")
    ts = np.linspace(0.0, 1.0, 9)
    path = [bezier(ANT, t) for t in ts]
    radii = [0.062, 0.048] + [0.042 - 0.005 * t for t in ts[2:]]
    place = list(ts)
    d = path[-1] - path[-2]
    d /= np.linalg.norm(d)
    phi0 = math.asin(radii[-1] / ANT_BALL)
    centre = path[-1] + d * ANT_BALL * math.cos(phi0)
    for phi in np.linspace(phi0, math.pi, 7)[1:]:
        path.append(centre - d * ANT_BALL * math.cos(phi))
        radii.append(ANT_BALL * math.sin(phi))
        place.append(1.0)
    verts, faces, along = tube(path, radii, 10)
    t = np.array(place)[along]
    verts[:, 0] *= side
    if side < 0:
        faces = [f[::-1] for f in faces]
    on_ball = (along >= len(ts)).astype(float)
    color = MINT_DARK[None, :] * (1 - on_ball[:, None]) + MINT[None, :] * on_ball[:, None]
    w_head = 1.0 - smoothstep(0.02, 0.2, t)
    w2 = smoothstep(0.42, 0.8, t) * (1 - w_head)
    w1 = 1.0 - w_head - w2
    return piece("antenna", verts, faces, color, weights={"head": w_head, name % 1: w1, name % 2: w2})


def build_eye(side):
    """A glossy dome on the face, and its dark rim (thick above, like lashes)."""
    cx = side * EYE_X
    centre = front_point(cx, EYE_Z, HEAD_C[1])[0]
    out = sdf_normal(centre[None, :], 0.03)[0]
    rings = (0.36, 0.62, 0.82, 0.95, 1.0)
    segs = 18
    uv2 = [(0.0, 0.0)]
    for r in rings:
        for k in range(segs):
            a = 2 * math.pi * k / segs
            uv2.append((r * math.cos(a), r * math.sin(a)))
    uv2 = np.array(uv2)
    x = cx + uv2[:, 0] * EYE_A
    z = EYE_Z + uv2[:, 1] * np.where(uv2[:, 1] > 0, EYE_UP, EYE_DOWN)
    rr = np.sqrt((uv2 ** 2).sum(1))
    verts = front_point(x, z, HEAD_C[1]) + out[None, :] * (0.036 * np.sqrt(np.maximum(0.0, 1 - rr ** 2)) + 0.002)[:, None]
    faces = [[0, 1 + k, 1 + (k + 1) % segs] for k in range(segs)]
    for i in range(len(rings) - 1):
        for k in range(segs):
            a, b = 1 + i * segs + k, 1 + i * segs + (k + 1) % segs
            faces.append([a, b, b + segs, a + segs])
    look = np.array([-side * 0.014, -0.012])      # the eyes look a little inwards and down
    uv = np.stack([0.5 + (x - cx - look[0]) / 0.28, 0.5 + (z - EYE_Z - look[1]) / 0.28], 1)
    eye = piece("eye", verts, on_body(verts, faces), WHITE, slot=EYES, uv=uv, weights={"eyes": 1.0})
    # the rim
    segs = 28
    inner, outer = [], []
    for k in range(segs):
        a = 2 * math.pi * k / segs
        thick = 0.045 + 0.15 * max(0.0, math.sin(a)) ** 1.5 + 0.05 * max(0.0, math.sin(a))
        for ring, r in ((inner, 0.955), (outer, 1.0 + thick)):
            u, v = r * math.cos(a), r * math.sin(a)
            ring.append((cx + u * EYE_A, EYE_Z + v * (EYE_UP if v > 0 else EYE_DOWN)))
    pts = np.array(inner + outer)
    base = front_point(pts[:, 0], pts[:, 1], HEAD_C[1])
    lift = np.array([0.0125] * segs + [0.0035] * segs)
    verts = base + sdf_normal(base, 0.02) * lift[:, None]
    faces = [[k, (k + 1) % segs, segs + (k + 1) % segs, segs + k] for k in range(segs)]
    rim = piece("rim", verts, on_body(verts, faces), INK, weights={"eyes": 1.0})
    return eye, rim


def build_brow(side):
    n = 11
    s = np.linspace(-1.0, 1.0, n)
    x = side * (EYE_X + 0.012 + 0.098 * s)
    z = EYE_Z + EYE_UP + 0.062 + 0.03 * (1 - s * s) - 0.012 * s
    half = 0.0035 + 0.009 * (1 - s * s) ** 0.7
    pts = np.concatenate([np.stack([x, z + half], 1), np.stack([x, z - half], 1)])
    base = front_point(pts[:, 0], pts[:, 1], HEAD_C[1])
    verts = base + sdf_normal(base, 0.02) * 0.005
    faces = [[k, k + 1, n + k + 1, n + k] for k in range(n - 1)]
    return piece("brow", verts, on_body(verts, faces), INK, weights={"head": 1.0})


def build_mouth():
    """A wide red smile, darker inside, with the tongue."""
    cols, rows = 25, 7
    colors, pts = [], []
    for j in range(rows):
        t = j / (rows - 1)
        for u in np.linspace(-1.0, 1.0, cols):
            x = u * MOUTH_W
            top = MOUTH_Z + 0.05 * u * u
            z = top - 0.118 * (1 - u * u) ** 0.62 * t
            pts.append((x, z))
            tongue = 1.0 - smoothstep(0.8, 1.1, (x / 0.12) ** 2 + ((z - (MOUTH_Z - 0.112)) / 0.052) ** 2)
            shade = smoothstep(0.0, 0.55, t)
            c = RED_DARK * (1 - shade) + RED * shade
            colors.append(c * (1 - tongue) + TONGUE * tongue)
    pts = np.array(pts)
    base = front_point(pts[:, 0], pts[:, 1], HEAD_C[1])
    verts = base + sdf_normal(base, 0.02) * 0.004
    faces = []
    for j in range(rows - 1):
        for i in range(cols - 1):
            a = j * cols + i
            faces.append([a, a + 1, a + cols + 1, a + cols])
    return piece("mouth", verts, on_body(verts, faces), np.array(colors), weights={"head": 1.0})


LOGO_Z, LOGO_W, LOGO_H = 1.265, 0.168, 0.15


def build_logo():
    """The white patch on the chest, with the De9De9 logo: a rounded square
    standing a little proud of the fleece, its edge sewn down."""
    n = 9
    g = np.linspace(-1.0, 1.0, n)
    rc = 0.3
    flat, uv = [], []
    for v in g:
        for u in g:
            p = np.array([u, v])
            core = np.clip(p, -(1 - rc), 1 - rc)
            d = p - core
            ln = np.linalg.norm(d)
            if ln > rc:
                p = core + d / ln * rc
            flat.append(p)
            uv.append((0.5 + 0.5 * p[0], 0.5 + 0.5 * p[1]))
    lift = [0.006] * len(flat)
    faces = []
    for j in range(n - 1):
        for i in range(n - 1):
            a = j * n + i
            faces.append([a, a + 1, a + n + 1, a + n])
    rim = list(range(n)) + [i * n + n - 1 for i in range(1, n)] + [(n - 1) * n + i for i in range(n - 2, -1, -1)] + [i * n for i in range(n - 2, 0, -1)]
    sewn = {}
    for a in rim:
        sewn[a] = len(flat)
        flat.append(flat[a] * 1.07)
        uv.append(uv[a])
        lift.append(0.0005)
    for a, b in zip(rim, rim[1:] + rim[:1]):
        faces.append([a, b, sewn[b], sewn[a]])
    flat = np.array(flat)
    base = front_point(flat[:, 0] * LOGO_W, LOGO_Z + flat[:, 1] * LOGO_H, 0.0)
    verts = base + sdf_normal(base, 0.02) * np.array(lift)[:, None]
    return piece("logo", verts, on_body(verts, faces), WHITE, slot=LOGO, uv=np.array(uv))


# ---------------------------------------------------------------------------
# Textures and materials
# ---------------------------------------------------------------------------
TEX_DIR = arg("--textures", os.path.join(bpy.app.tempdir or "/tmp", "nemla_textures"))
MATS = []


def band_noise(n, cycles, width, seed):
    """Noise that tiles, with grains of about n / cycles pixels."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    fx = np.fft.fftfreq(n)[:, None] * n
    fy = np.fft.fftfreq(n)[None, :] * n
    r = np.sqrt(fx * fx + fy * fy)
    band = np.exp(-(np.log(np.maximum(r, 1e-6) / cycles) / width) ** 2)
    band[0, 0] = 0.0
    out = np.real(np.fft.ifft2(f * band))
    return out / out.std()


def save_image(name, rgb, non_color=False):
    """rgb: (H, W, 3) in 0..1 as stored in the file, row 0 at the bottom."""
    os.makedirs(TEX_DIR, exist_ok=True)
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :3] = np.clip(rgb, 0.0, 1.0)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(TEX_DIR, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def fleece_textures(n=256):
    """Fleece: the pile's small soft tufts as a normal map, and a near-white
    colour that follows them (the mint is in the vertices).

    The tufts are noise of one size only, 9 pixels across. The game shows
    the texture through its mipmaps, each half the size of the last and made
    by averaging 2 x 2 pixels: tufts of 9, then 4.5, then 2.2 pixels pass
    through, and the next halving wipes them out. Close by the fleece has
    its grain, from the game's camera it is smooth. (Finer grain, or grain
    of mixed sizes, turns into big lumps in the small mipmaps.)"""
    pile = band_noise(n, 0.1125 * n, 0.16, 1)
    du = (np.roll(pile, -1, 1) - np.roll(pile, 1, 1)) * 0.5
    dv = (np.roll(pile, -1, 0) - np.roll(pile, 1, 0)) * 0.5
    strength = 0.24 / math.sqrt(float((du * du + dv * dv).mean()))     # the tufts lean 14 degrees or so
    nrm = np.stack([-du * strength, -dv * strength, np.ones_like(pile)], 2)
    nrm /= np.sqrt((nrm ** 2).sum(2))[..., None]
    normal = save_image("fleece_normal", nrm * 0.5 + 0.5, non_color=True)
    blotch = band_noise(n, 5.0, 0.5, 4)
    value = 0.93 + 0.025 * pile + 0.02 * blotch
    tint = np.array([0.985, 1.0, 0.99])
    color = save_image("fleece", value[..., None] * tint[None, None, :])
    return color, normal


def eye_texture(n=256):
    """One eye, 28 cm across: white, a big brown iris, the pupil, a glint."""
    ss = 3
    m = n * ss
    ax = (np.arange(m) + 0.5) / m * 0.28 - 0.14
    x, y = np.meshgrid(ax, ax)

    def disc(cx, cy, r, soft=0.0012):
        return np.clip((r - np.sqrt((x - cx) ** 2 + (y - cy) ** 2)) / soft * 0.5 + 0.5, 0.0, 1.0)

    def lin(hex_):
        return np.array([int(hex_[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])

    r = np.sqrt(x * x + y * y)
    ang = np.arctan2(y, x)
    img = np.ones((m, m, 3)) * lin("#fbfaf6")
    # the lid's soft shadow on the white, and a rounder shade at its edge
    img *= (1.0 - 0.2 * smoothstep(0.03, 0.14, y))[..., None] * np.array([0.97, 0.98, 1.0])
    iris_r = 0.074
    streaks = 0.5 + 0.5 * np.sin(ang * 37.0 + 3.0 * np.sin(ang * 5.0))
    t = np.clip(r / iris_r, 0.0, 1.0)
    iris = lin("#7a4630")[None, None, :] * (0.78 + 0.3 * streaks * t * (1 - t) * 4 * 0.5)[..., None]
    iris = iris * (1.0 - 0.55 * smoothstep(0.72, 1.0, t))[..., None]       # dark ring at its edge
    iris = iris * (1.0 + 0.5 * smoothstep(-0.9, 0.2, -y / iris_r) * smoothstep(0.35, 0.8, t) * (y < 0))[..., None]  # light caught below
    a = disc(0, 0, iris_r)[..., None]
    img = img * (1 - a) + iris * a
    a = disc(0, 0, 0.043)[..., None]
    img = img * (1 - a) + lin("#120d0e") * a
    a = disc(0.03, 0.032, 0.019)[..., None]
    img = img * (1 - a) + 1.0 * a
    a = (disc(-0.03, -0.034, 0.008) * 0.75)[..., None]
    img = img * (1 - a) + 1.0 * a
    img = img.reshape(n, ss, n, ss, 3).mean((1, 3))
    return save_image("eyes", img)


def logo_texture(n=512):
    """The game's logo on the patch's white cloth."""
    src = bpy.data.images.load(os.path.join(CITY, "assets", "textures", "logo.png"))
    w, h = src.size
    scale = 0.8 * n / max(w, h)
    lw, lh = int(round(w * scale)), int(round(h * scale))
    src.scale(lw, lh)
    px = np.empty(lw * lh * 4, dtype=np.float32)
    src.pixels.foreach_get(px)
    px = px.reshape(lh, lw, 4)
    img = np.ones((n, n, 3)) * np.array([0.96, 0.96, 0.945])
    y0, x0 = (n - lh) // 2, (n - lw) // 2
    a = px[..., 3:4]
    img[y0:y0 + lh, x0:x0 + lw] = img[y0:y0 + lh, x0:x0 + lw] * (1 - a) + px[..., :3] * a
    bpy.data.images.remove(src)
    return save_image("logo", img)


def make_materials():
    """Three materials, glTF's own kind: fleece (tiling colour and normal,
    times the vertex colours), eyes (glossy), logo (the patch)."""
    fleece_c, fleece_n = fleece_textures()

    def material(name, image, rough):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = 0.0
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        mat.use_backface_culling = True
        MATS.append(mat)
        return mat, nt, bsdf, tex

    mat, nt, bsdf, tex = material("fleece", fleece_c, 0.95)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    vcol = nt.nodes.new("ShaderNodeVertexColor")
    vcol.layer_name = "Col"
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    nt.links.new(vcol.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    ntex = nt.nodes.new("ShaderNodeTexImage")
    ntex.image = fleece_n
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.0
    nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    mat, nt, bsdf, tex = material("eyes", eye_texture(), 0.08)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mat, nt, bsdf, tex = material("logo", logo_texture(), 0.85)
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])


# ---------------------------------------------------------------------------
# The skeleton and the skin
# ---------------------------------------------------------------------------
HIPS_HEAD = (0.0, 0.02, 0.68)
SOLE_BALL = (0.18, -0.2, 0.0)       # where the foot rolls off the ground
SOLE_HEEL = (0.18, 0.125, 0.0)      # and where it lands
SIDES = (("L", 1.0), ("R", -1.0))


def bone_list():
    """22 bones: name, head, tail, parent."""
    bones = [
        ("hips", HIPS_HEAD, (0.0, 0.02, 0.92), None),
        ("spine", (0.0, 0.02, 0.92), (0.0, 0.01, 1.14), "hips"),
        ("chest", (0.0, 0.01, 1.14), (0.0, 0.0, 1.45), "spine"),
        ("neck", (0.0, 0.0, 1.45), (0.0, 0.0, 1.6), "chest"),
        ("head", (0.0, 0.0, 1.6), (0.0, 0.0, 2.1), "neck"),
        ("eyes", (0.0, -0.3, EYE_Z), (0.0, -0.42, EYE_Z), "head"),
    ]
    mid, end = bezier(ANT, 0.5), bezier(ANT, 1.0) + np.array([0.0, -0.05, 0.03])
    for side, s in SIDES:
        def m(p):
            return (s * p[0], p[1], p[2])
        bones += [
            ("ant1_" + side, m(ANT[0]), m(mid), "head"),
            ("ant2_" + side, m(mid), m(end), "ant1_" + side),
            ("upperarm_" + side, m(ARM_A), m(ARM_B), "chest"),
            ("forearm_" + side, m(ARM_B), m(ARM_C), "upperarm_" + side),
            ("hand_" + side, m(ARM_C), m(ARM_C + ARM_DIR * 0.2), "forearm_" + side),
            ("thigh_" + side, m(LEG_A), m(LEG_B), "hips"),
            ("shin_" + side, m(LEG_B), m(LEG_C), "thigh_" + side),
            ("foot_" + side, m(LEG_C), m((0.18, -0.2, 0.04)), "shin_" + side),
        ]
    return bones


def build_rig():
    data = bpy.data.armatures.new("Armature")
    arm = bpy.data.objects.new("Armature", data)
    bpy.context.scene.collection.objects.link(arm)
    activate(arm)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in bone_list():
        eb = data.edit_bones.new(name)
        eb.head = [float(x) for x in head]
        eb.tail = [float(x) for x in tail]
        eb.roll = 0.0
        if parent:
            eb.parent = data.edit_bones[parent]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return arm


def skin_body(body, arm, co, faces):
    """Automatic (heat) weights for the body, then cleaned with what is
    known of each vertex: the head is one stiff piece, the arms' and legs'
    bones only move their own limb and the fold where it joins the body, so
    the head and the belly keep their shape whatever the limbs do.
    Returns the weights (vertices x bones)."""
    names = [b.name for b in arm.data.bones]
    idx = {n: i for i, n in enumerate(names)}
    loose = [n for n in names if n.startswith("ant") or n == "eyes"]
    for n in loose:
        arm.data.bones[n].use_deform = False
    for o in bpy.context.scene.objects:
        o.select_set(o in (body, arm))
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for n in loose:
        arm.data.bones[n].use_deform = True
    w = np.zeros((len(co), len(names)))
    for v in body.data.vertices:
        for g in v.groups:
            w[v.index, idx[body.vertex_groups[g.group].name]] = g.weight
    print("skin: %d of %d vertices got no automatic weight" % ((w.sum(1) < 1e-4).sum(), len(co)))

    s = parts_sdf(co)
    x, z = co[:, 0], co[:, 2]
    d_arm = np.minimum.reduce([s["arm_u"], s["arm_l"], s["hand"]])
    d_leg = np.minimum.reduce([s["leg_u"], s["leg_l"], s["foot"]])
    arm_mask = 1.0 - smoothstep(0.03, 0.12, d_arm)
    leg_mask = (1.0 - smoothstep(0.02, 0.09, d_leg)) * (1.0 - smoothstep(0.52, 0.62, z))
    for side, sign in SIDES:
        here = smoothstep(-0.01, 0.01, sign * x)
        for b in ("upperarm_", "forearm_", "hand_"):
            w[:, idx[b + side]] *= arm_mask * here
        for b in ("thigh_", "shin_", "foot_"):
            w[:, idx[b + side]] *= leg_mask * here
    # the legs never pull on the body above them, the head never on the shoulders
    w[:, idx["head"]] *= smoothstep(1.44, 1.56, z)
    stiff = smoothstep(0.0, 0.05, np.minimum(s["neck"], s["chest"]) - s["head"]) * (z > 1.46)

    def settle(w):
        w = w * (1.0 - stiff[:, None])
        w[:, idx["head"]] += stiff
        empty = w.sum(1) < 1e-4
        w[empty, idx["hips"]] = 1.0
        return w / w.sum(1)[:, None]

    w = settle(w)
    # smooth over the mesh, so that no vertex is pulled alone
    nb = [set() for _ in co]
    for f in faces:
        for a in f:
            nb[a].update(f)
    for _ in range(2):
        w = np.array([w[list(n)].mean(0) for n in nb])
        w = settle(w)
    # at most four bones for a vertex (what phones skin with)
    order = np.argsort(-w, axis=1)
    keep = np.zeros_like(w, dtype=bool)
    np.put_along_axis(keep, order[:, :4], True, axis=1)
    w = np.where(keep & (w > 0.01), w, 0.0)
    w /= w.sum(1)[:, None]
    for g in list(body.vertex_groups):
        body.vertex_groups.remove(g)
    for n in names:
        col = w[:, idx[n]]
        if col.max() <= 0:
            continue
        g = body.vertex_groups.new(name=n)
        for i in np.nonzero(col)[0]:
            g.add([int(i)], float(col[i]), "REPLACE")
    return w, names


def weights_from(ob, co, w, names):
    """Gives the vertices of a patch laid on the body the weights of the
    body under them, so that it follows the fleece exactly."""
    from mathutils import kdtree
    tree = kdtree.KDTree(len(co))
    for i, c in enumerate(co):
        tree.insert(c, i)
    tree.balance()
    groups = {}
    for v in ob.data.vertices:
        near = tree.find_n(v.co, 4)
        acc = np.zeros(len(names))
        total = 0.0
        for _, i, d in near:
            k = 1.0 / (d + 1e-4)
            acc += w[i] * k
            total += k
        acc[np.argsort(-acc)[4:]] = 0.0
        acc /= acc.sum()
        for b in np.nonzero(acc > 0.02)[0]:
            if names[b] not in groups:
                groups[names[b]] = ob.vertex_groups.new(name=names[b])
            groups[names[b]].add([v.index], float(acc[b]), "REPLACE")


def build_model():
    """All the parts joined into one skinned mesh, with its exact normals."""
    make_materials()
    body, co, faces = build_body()
    arm = build_rig()
    w, names = skin_body(body, arm, co, faces)
    parts = [body]
    for side in (1, -1):
        parts.append(build_antenna(side))
        parts.extend(build_eye(side))
        parts.append(build_brow(side))
    parts.append(build_mouth())
    logo = build_logo()
    weights_from(logo, co, w, names)
    parts.append(logo)
    for ob in parts:
        for mat in MATS:
            ob.data.materials.append(mat)
    for o in bpy.context.scene.objects:
        o.select_set(o in parts)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "Nemla"
    mesh = body.data
    mesh.name = "Nemla"
    if mesh.validate(verbose=True):
        print("the mesh had to be mended")
    pos = np.array([v.co[:] for v in mesh.vertices])
    normals = np.array([v.normal[:] for v in mesh.vertices])
    is_body = np.array([d.value for d in mesh.attributes["is_body"].data]) == 1
    normals[is_body] = sdf_normal(pos[is_body])
    mesh.attributes.remove(mesh.attributes["is_body"])
    mesh.use_auto_smooth = True
    mesh.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    mesh.color_attributes.active_color = mesh.color_attributes["Col"]
    mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")
    # every vertex must follow a bone
    for v in mesh.vertices:
        if not v.groups:
            raise RuntimeError("vertex %d has no bone" % v.index)
    print("Nemla: %d vertices, %d triangles, %d bones" % (
        len(mesh.vertices), sum(len(p.vertices) - 2 for p in mesh.polygons), len(arm.data.bones)))
    return body, arm


# ---------------------------------------------------------------------------
# Pictures to look at
# ---------------------------------------------------------------------------
def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = int(arg("--samples", 28))
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.72, 0.82, 0.95, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sc.world = world
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    sun.angle = 0.06
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(50), 0, math.radians(-32))
    cam = bpy.data.cameras.new("cam")
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    ground = bpy.context.object
    ground.name = "ground"
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.5, 0.48, 0.45, 1)
    ground.data.materials.append(gm)
    # a little fuzz on the fleece, as the game's rim light gives it
    MATS[FLEECE].node_tree.nodes["Principled BSDF"].inputs["Sheen Weight"].default_value = 0.6
    MATS[FLEECE].node_tree.nodes["Principled BSDF"].inputs["Sheen Roughness"].default_value = 0.6
    MATS[EYES].node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = 1.0
    return co


def shoot(cam, name, yaw_deg, dist=4.3, height=1.4, target=(0, 0, 1.36), lens=50, res=None):
    """yaw 0 looks at Nemla's face, 180 at the back (the game's view)."""
    a = math.radians(yaw_deg)
    cam.location = (target[0] + math.sin(a) * dist, target[1] - math.cos(a) * dist, height)
    look = Vector(target) - cam.location
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    sc = bpy.context.scene
    sc.render.resolution_x = sc.render.resolution_y = int(res or arg("--res", 480))
    sc.render.filepath = os.path.join(RENDERS, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("render", name)


# ---------------------------------------------------------------------------
# Animation
#
# A pose is written as a dict: for each bone a turn (rx, ry, rz) in radians
# about the model's own axes (X to Nemla's left, Y to the back, Z up), as if
# its parent were at rest: the turn about Y comes first, then X, then Z.
#   hips_loc: the hips' move (x, y, z);  blink: 0 open .. 1 shut
#   foot_L / foot_R as a dict place the foot and the leg follows (y: how far
#   back its ground point is, lift, pitch: toes down, x: outwards, yaw)
#   ant: something added to the antennae's own swing (rx, ry)
# For a hanging arm or leg, rx > 0 swings it back; for the trunk and the
# head, rx > 0 leans forward; ry > 0 lowers the left arm, rolls to the left.
# ---------------------------------------------------------------------------
FPS = 30
L1 = float(np.linalg.norm(LEG_B - LEG_A))
L2 = float(np.linalg.norm(LEG_C - LEG_B))
X_AXIS, Y_AXIS, Z_AXIS = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
ARM_DOWN = 0.42                     # the arms hang lower than they are modelled


def quat(r):
    if isinstance(r, Quaternion):
        return r
    return Quaternion(Z_AXIS, r[2]) @ Quaternion(X_AXIS, r[0]) @ Quaternion(Y_AXIS, r[1])


def lean(v):
    """The angle of a vector of the YZ plane from straight down, towards the back."""
    return math.atan2(v[1], -v[2])


def solve_leg(sign, d_hips, t_hips, foot):
    """Thigh, shin and foot turns that put the foot where `foot` says, and
    how far out of reach it is."""
    pitch = foot.get("pitch", 0.0)
    pivot = Vector(SOLE_BALL if pitch >= 0 else SOLE_HEEL)
    pivot.x *= sign
    ankle_rest = Vector((sign * LEG_C[0], LEG_C[1], LEG_C[2]))
    d_foot = Quaternion(Z_AXIS, sign * foot.get("yaw", 0.0)) @ Quaternion(X_AXIS, pitch)
    ground = pivot + Vector((sign * foot.get("x", 0.0), foot.get("y", 0.0), foot.get("lift", 0.0)))
    ankle = ground + d_foot @ (ankle_rest - pivot)
    hip_rest = Vector((sign * LEG_A[0], LEG_A[1], LEG_A[2]))
    hip = Vector(HIPS_HEAD) + t_hips + d_hips @ (hip_rest - Vector(HIPS_HEAD))
    v = d_hips.inverted() @ (ankle - hip)
    reach = L1 + L2 - 0.003
    short = max(0.0, v.length - reach)
    if short > 0.0:
        v = v * (reach / v.length)
    pz = -math.hypot(v.x, v.z)
    psi = math.asin(max(-1.0, min(1.0, v.x / pz)))
    d = math.hypot(v.y, pz)
    gamma = math.atan2(v.y, -pz)
    b1 = math.acos(max(-1.0, min(1.0, (L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))))
    b2 = math.acos(max(-1.0, min(1.0, (L2 * L2 + d * d - L1 * L1) / (2 * L2 * d))))
    tau = gamma - b1 - lean(LEG_B - LEG_A)
    delta = (gamma + b2) - lean(LEG_C - LEG_B) - tau
    r_thigh = Quaternion(Y_AXIS, psi) @ Quaternion(X_AXIS, tau)
    r_shin = Quaternion(X_AXIS, delta)
    r_foot = (d_hips @ r_thigh @ r_shin).inverted() @ d_foot
    return r_thigh, r_shin, r_foot, short


def evaluate(spec, bones):
    """A pose dict as turns for every bone, the hips' move, the eyes' blink."""
    t = Vector(spec.get("hips_loc", (0.0, 0.0, 0.0)))
    rot = {b: quat(spec.get(b, (0.0, 0.0, 0.0))) for b in bones if not isinstance(spec.get(b), dict)}
    lowered = 0.0
    for _ in range(10):
        worst = 0.0
        for side, sign in SIDES:
            foot = spec.get("foot_" + side)
            if isinstance(foot, dict):
                th, sh, ft, short = solve_leg(sign, rot["hips"], t, foot)
                rot["thigh_" + side], rot["shin_" + side], rot["foot_" + side] = th, sh, ft
                worst = max(worst, short)
        if worst <= 0.0:
            break
        t.z -= worst * 1.3 + 0.002       # the hips come down until both feet reach
        lowered += worst * 1.3 + 0.002
    return rot, t, spec.get("blink", 0.0), spec.get("ant", (0.0, 0.0)), lowered


def spline(keys, x, periodic=True):
    """A smooth curve through (x, value) keys; periodic over 0..1 or held at its ends."""
    keys = sorted(keys)
    if periodic:
        x = x % 1.0
        keys = [(k[0] - 1.0, k[1]) for k in keys[-2:]] + keys + [(k[0] + 1.0, k[1]) for k in keys[:2]]
    else:
        x = min(max(x, keys[0][0]), keys[-1][0])
        keys = [(keys[0][0] - 1.0, keys[0][1])] + keys + [(keys[-1][0] + 1.0, keys[-1][1])]
    for i in range(1, len(keys) - 2):
        (x0, v0), (x1, v1), (x2, v2), (x3, v3) = keys[i - 1], keys[i], keys[i + 1], keys[i + 2]
        if x1 <= x <= x2:
            m1 = (v2 - v0) / (x2 - x0) * (x2 - x1)
            m2 = (v3 - v1) / (x3 - x1) * (x2 - x1)
            s = (x - x1) / (x2 - x1)
            return ((2 * s ** 3 - 3 * s * s + 1) * v1 + (s ** 3 - 2 * s * s + s) * m1
                    + (-2 * s ** 3 + 3 * s * s) * v2 + (s ** 3 - s * s) * m2)
    return keys[-2][1]


def pulse(x, at, width):
    """0 .. 1 .. 0 around `at`."""
    return max(0.0, 1.0 - abs(x - at) / width)


def both(spec, bone, r, r_right=None):
    """The same turn on the left and, mirrored, on the right."""
    spec[bone + "_L"] = r
    rr = r if r_right is None else r_right
    spec[bone + "_R"] = (rr[0], -rr[1], -rr[2])


def standing():
    spec = {"foot_L": {}, "foot_R": {}}
    both(spec, "upperarm", (0.05, ARM_DOWN, 0.0))
    both(spec, "forearm", (-0.22, 0.06, 0.0))
    return spec


def step(p, duty, stride, lift, toe_off, heel, centre=0.0, kick=0.0, follow=1.0):
    """A foot through one cycle; it lands at p = 0 and stays on the ground
    for `duty` of the cycle, moving back at a steady speed (so it does not
    slide when Nemla moves at stride / duty per cycle)."""
    p = p % 1.0
    if p < duty:
        s = p / duty
        pitch = spline([(0.0, -heel), (0.2, 0.0), (0.62, 0.0), (1.0, toe_off)], s, False)
        return {"y": centre - stride / 2 + stride * s, "lift": 0.0, "pitch": pitch}
    s = (p - duty) / (1.0 - duty)
    slope = follow * stride / duty * (1.0 - duty)
    y = ((2 * s ** 3 - 3 * s * s + 1) * (stride / 2) + (s ** 3 - 2 * s * s + s) * slope
         + (-2 * s ** 3 + 3 * s * s) * (-stride / 2) + (s ** 3 - s * s) * slope)
    pitch = spline([(0.0, toe_off), (0.22, toe_off + kick), (0.7, 0.12), (1.0, -heel)], s, False)
    return {"y": centre + y, "lift": lift * math.sin(math.pi * s ** 0.85) ** 1.2, "pitch": pitch}


WALK = dict(duty=0.58, stride=0.6, lift=0.1, toe_off=0.5, heel=0.2, centre=-0.02)
JOG = dict(duty=0.3, stride=0.7, lift=0.17, toe_off=0.7, heel=0.1, centre=0.05, kick=0.15, follow=0.3)
RUN = dict(duty=0.16, stride=0.76, lift=0.26, toe_off=0.85, heel=0.06, centre=0.1, kick=0.3, follow=0.14)
CYCLE = 0.8                          # seconds of one walk or run cycle (two steps)


def idle(p):
    w = 2 * math.pi * p
    breath, sway = math.sin(w), math.sin(w + 0.8)
    spec = standing()
    spec["hips_loc"] = (0.014 * sway, 0.0, -0.016 + 0.005 * breath)
    spec["hips"] = (0.0, 0.012 * sway, 0.0)
    spec["spine"] = (0.012 * breath, -0.01 * sway, 0.0)
    spec["chest"] = (-0.03 * breath, -0.006 * sway, 0.0)
    spec["head"] = (0.02 * math.sin(w - 0.6), 0.028 * math.sin(w + 2.2), 0.04 * math.sin(w + 1.5))
    both(spec, "upperarm", (0.05 + 0.03 * math.sin(w + 1.0), ARM_DOWN - 0.035 * breath, 0.0),
         (0.05 - 0.03 * math.sin(w + 1.0), ARM_DOWN - 0.035 * breath, 0.0))
    both(spec, "forearm", (-0.22 - 0.03 * breath, 0.06, 0.0))
    spec["blink"] = max(pulse(p, 0.31, 0.022), pulse(p, 0.8, 0.022), pulse(p, 0.84, 0.02))
    spec["ant"] = (0.05 * math.sin(2 * w), 0.03 * math.sin(2 * w + 1.0))
    return spec


def walk(p):
    w = 2 * math.pi * p
    spec = {"foot_L": step(p, **WALK), "foot_R": step(p + 0.5, **WALK)}
    spec["hips_loc"] = (0.028 * math.cos(w - 1.8), 0.0, -0.045 - 0.02 * math.cos(2 * w - 0.25))
    spec["hips"] = (0.03, -0.035 * math.cos(w - 1.8), -0.09 * math.cos(w))
    spec["spine"] = (0.02, 0.02 * math.cos(w - 1.8), 0.05 * math.cos(w))
    spec["chest"] = (0.01, 0.02 * math.cos(w - 1.8), 0.1 * math.cos(w))
    spec["neck"] = (0.0, 0.0, -0.03 * math.cos(w))
    spec["head"] = (0.025 * math.cos(2 * w - 0.9), 0.04 * math.cos(w - 2.6), -0.04 * math.cos(w))
    swing = math.cos(w)
    both(spec, "upperarm", (0.36 * swing - 0.04, ARM_DOWN, 0.0), (-0.36 * swing - 0.04, ARM_DOWN, 0.0))
    both(spec, "forearm", (-0.36 + 0.16 * swing, 0.06, 0.0), (-0.36 - 0.16 * swing, 0.06, 0.0))
    both(spec, "hand", (-0.1 + 0.08 * swing, 0.0, 0.0), (-0.1 - 0.08 * swing, 0.0, 0.0))
    return spec


def jog(p):
    """Between the walk and the run: small bouncing steps, the arms bent."""
    w = 2 * math.pi * p
    air = math.cos(2 * w - 2 * math.pi * (JOG["duty"] + 0.5))      # 1 in mid-flight, -1 in mid-stance
    spec = {"foot_L": step(p, **JOG), "foot_R": step(p + 0.5, **JOG)}
    spec["hips_loc"] = (0.022 * math.cos(w - 1.0), -0.01, -0.055 + 0.035 * air)
    spec["hips"] = (0.1, -0.04 * math.cos(w - 1.0), -0.12 * math.cos(w))
    spec["spine"] = (0.04, 0.025 * math.cos(w - 1.0), 0.07 * math.cos(w))
    spec["chest"] = (0.02 - 0.02 * air, 0.02 * math.cos(w - 1.0), 0.15 * math.cos(w))
    spec["neck"] = (-0.05, 0.0, -0.045 * math.cos(w))
    spec["head"] = (-0.05 + 0.04 * math.cos(2 * w - 3.2), 0.055 * math.cos(w - 2.8), -0.06 * math.cos(w))
    swing = math.cos(w)
    both(spec, "upperarm", (0.6 * swing + 0.05, ARM_DOWN + 0.08, 0.0), (-0.6 * swing + 0.05, ARM_DOWN + 0.08, 0.0))
    both(spec, "forearm", (-0.9 + 0.25 * swing, 0.08, 0.0), (-0.9 - 0.25 * swing, 0.08, 0.0))
    both(spec, "hand", (-0.12, 0.0, 0.0))
    return spec


def run(p):
    w = 2 * math.pi * p
    air = math.cos(2 * w - 2 * math.pi * (RUN["duty"] + 0.5))      # 1 in mid-flight, -1 in mid-stance
    spec = {"foot_L": step(p, **RUN), "foot_R": step(p + 0.5, **RUN)}
    spec["hips_loc"] = (0.02 * math.cos(w - 0.7), -0.02, -0.06 + 0.06 * air)
    spec["hips"] = (0.2, -0.04 * math.cos(w - 0.7), -0.16 * math.cos(w))
    spec["spine"] = (0.06, 0.03 * math.cos(w - 0.7), 0.1 * math.cos(w))
    spec["chest"] = (0.03 - 0.03 * air, 0.02 * math.cos(w - 0.7), 0.2 * math.cos(w))
    spec["neck"] = (-0.1, 0.0, -0.06 * math.cos(w))
    spec["head"] = (-0.1 + 0.05 * math.cos(2 * w - 4.2), 0.07 * math.cos(w - 2.9), -0.08 * math.cos(w))
    swing = math.cos(w)
    both(spec, "upperarm", (0.85 * swing + 0.12, ARM_DOWN + 0.12, 0.0), (-0.85 * swing + 0.12, ARM_DOWN + 0.12, 0.0))
    both(spec, "forearm", (-1.25 + 0.3 * swing, 0.1, 0.0), (-1.25 - 0.3 * swing, 0.1, 0.0))
    both(spec, "hand", (-0.15, 0.0, 0.0))
    return spec


def keys3(keys, t):
    """Three curves at once: keys are (t, (a, b, c))."""
    return tuple(spline([(k[0], k[1][i]) for k in keys], t, False) for i in range(3))


def jump_up(t):
    """Off the ground: the legs push and stretch, the arms are thrown up,
    then the knees come up. Held at its last pose."""
    spec = {}
    spec["hips_loc"] = (0.0, 0.0, spline([(0.0, -0.07), (0.3, 0.0), (1.0, 0.0)], t, False))
    spec["hips"] = keys3([(0.0, (0.16, 0, 0)), (0.35, (-0.04, 0, 0)), (1.0, (0.06, 0, 0))], t)
    spec["chest"] = keys3([(0.0, (0.1, 0, 0)), (0.35, (-0.1, 0, 0)), (1.0, (-0.03, 0, 0))], t)
    spec["head"] = keys3([(0.0, (0.05, 0, 0)), (0.4, (-0.14, 0, 0)), (1.0, (-0.08, 0, 0))], t)
    both(spec, "thigh", keys3([(0.0, (-0.5, 0, 0)), (0.3, (0.12, 0, 0)), (1.0, (-0.75, -0.08, 0))], t))
    both(spec, "shin", keys3([(0.0, (0.85, 0, 0)), (0.3, (0.05, 0, 0)), (1.0, (1.0, 0, 0))], t))
    both(spec, "foot", keys3([(0.0, (0.25, 0, 0)), (0.3, (0.8, 0, 0)), (1.0, (0.45, 0, 0))], t))
    both(spec, "upperarm", keys3([(0.0, (0.55, ARM_DOWN, 0)), (0.4, (-0.5, -0.5, 0)), (1.0, (-0.25, -1.15, 0))], t))
    both(spec, "forearm", keys3([(0.0, (-0.3, 0.06, 0)), (0.4, (-0.5, 0, 0)), (1.0, (-0.25, -0.2, 0))], t))
    return spec


def fall(p):
    """In the air, coming down: arms out, legs hanging and pedalling a little."""
    w = 2 * math.pi * p
    spec = {}
    spec["hips"] = (0.08 + 0.02 * math.sin(w), 0.0, 0.03 * math.sin(w))
    spec["chest"] = (-0.02, 0.0, -0.04 * math.sin(w))
    spec["head"] = (0.1, 0.03 * math.sin(w + 1.0), 0.0)
    kick = 0.14 * math.sin(w)
    both(spec, "thigh", (-0.5 + kick, -0.1, 0.0), (-0.5 - kick, -0.1, 0.0))
    both(spec, "shin", (0.75 - 0.5 * kick, 0.0, 0.0), (0.75 + 0.5 * kick, 0.0, 0.0))
    both(spec, "foot", (0.35, 0.0, 0.0))
    flap = 0.12 * math.sin(2 * w)
    both(spec, "upperarm", (-0.1, -0.95 + flap, 0.0))
    both(spec, "forearm", (-0.2, -0.25 - 0.5 * flap, 0.0))
    return spec


def land(t):
    """Back on the ground: a deep soft squash, then up again."""
    spec = standing()
    squash = spline([(0.0, 0.35), (0.16, 1.0), (0.5, 0.25), (0.75, -0.06), (1.0, 0.0)], t, False)
    spec["hips_loc"] = (0.0, 0.01 * squash, -0.016 - 0.19 * squash)
    spec["hips"] = (0.22 * squash, 0.0, 0.0)
    spec["spine"] = (0.1 * squash, 0.0, 0.0)
    spec["chest"] = (0.06 * squash, 0.0, 0.0)
    spec["head"] = (0.14 * spline([(0.0, 0.2), (0.22, 1.0), (0.6, -0.2), (1.0, 0.0)], t, False), 0.0, 0.0)
    both(spec, "upperarm", (0.05 - 0.45 * squash, ARM_DOWN - 0.3 * squash, 0.0))
    both(spec, "forearm", (-0.22 - 0.5 * squash, 0.06, 0.0))
    for side in "LR":
        spec["foot_" + side] = {"x": 0.03 * squash, "yaw": 0.12 * squash}
    spec["blink"] = pulse(t, 0.12, 0.09)
    return spec


def wave(p):
    """Hello: the right arm up, the forearm waving, the head tilted to it."""
    w = 2 * math.pi * p
    spec = standing()
    beat = math.sin(4 * w)
    spec["hips_loc"] = (0.015, 0.0, -0.018 + 0.006 * math.sin(2 * w))
    spec["hips"] = (0.0, 0.02, 0.0)
    spec["spine"] = (0.0, 0.03, 0.02)
    spec["chest"] = (-0.02, 0.03, 0.04)
    spec["head"] = (-0.03, -0.09 + 0.02 * beat, 0.05)
    # the head is wider than the shoulders: the arm goes out to the side, the forearm up beside the head
    spec["upperarm_R"] = (-0.3, 1.0 + 0.05 * beat, 0.0)
    spec["forearm_R"] = (-0.1, 0.9 + 0.4 * beat, 0.0)
    spec["hand_R"] = (0.0, 0.3 * math.sin(4 * w - 0.9), 0.0)
    spec["upperarm_L"] = (0.05, ARM_DOWN + 0.03 * math.sin(2 * w), 0.0)
    spec["blink"] = pulse(p, 0.55, 0.03)
    return spec


def cheer(t):
    """A job done: two happy hops with both arms thrown up."""
    spec = standing()
    hop = spline([(0.0, 0.0), (0.1, -0.1), (0.27, 0.16), (0.44, -0.08), (0.6, 0.12), (0.76, -0.06), (0.88, 0.01), (1.0, 0.0)], t, False)
    up = smoothstep(0.08, 0.24, t) * (1.0 - smoothstep(0.78, 0.96, t))
    pump = spline([(0.0, 0.0), (0.27, 1.0), (0.44, 0.55), (0.6, 1.0), (0.76, 0.6), (1.0, 0.0)], t, False)
    air = max(hop, 0.0)
    spec["hips_loc"] = (0.0, 0.0, hop - 0.016)
    spec["hips"] = (0.1 * max(-hop, 0.0) / 0.1, 0.0, 0.0)
    spec["chest"] = (-0.12 * up * pump, 0.0, 0.0)
    spec["head"] = (-0.16 * up * pump + 0.08 * max(-hop, 0.0) / 0.1, 0.05 * up * math.sin(t * 20.0), 0.0)
    # a wide V: the arms go up beside the big head, not through it
    arm_y = ARM_DOWN + up * (-1.2 - 0.32 * pump - ARM_DOWN)
    both(spec, "upperarm", (0.05 - 0.3 * up, arm_y, 0.0))
    both(spec, "forearm", (-0.22 + 0.12 * up, 0.06 - up * (0.7 - 0.5 * pump), 0.0))
    both(spec, "hand", (0.0, -0.2 * up * pump, 0.0))
    for side in "LR":
        spec["foot_" + side] = {"lift": air * 0.95, "pitch": 5.0 * air, "x": 0.02 * up}
    spec["blink"] = pulse(t, 0.9, 0.035)
    return spec


def sit(p):
    """Driving: sat on a seat 45 cm above the model's origin, knees bent,
    both hands on the wheel, which they turn a little."""
    w = 2 * math.pi * p
    turn = math.sin(w)
    spec = {}
    spec["hips"] = (-0.1, 0.0, 0.0)
    spec["spine"] = (0.05, 0.0, 0.0)
    spec["chest"] = (0.06, 0.0, 0.03 * turn)
    spec["head"] = (0.02 + 0.02 * math.sin(2 * w), -0.03 * turn, 0.05 * math.sin(w - 0.6))
    both(spec, "thigh", (-1.32, -0.14, 0.0))
    both(spec, "shin", (1.2, 0.0, 0.0))
    both(spec, "foot", (0.25, 0.0, 0.0))
    both(spec, "upperarm", (-1.05 + 0.12 * turn, ARM_DOWN + 0.22, 0.0), (-1.05 - 0.12 * turn, ARM_DOWN + 0.22, 0.0))
    both(spec, "forearm", (-0.55 + 0.1 * turn, 0.25, 0.0), (-0.55 - 0.1 * turn, 0.25, 0.0))
    spec["blink"] = pulse(p, 0.4, 0.03)
    return spec


# name: (function, seconds, loops)
ANIMATIONS = {
    "idle": (idle, 4.0, True),
    "walk": (walk, CYCLE, True),
    "jog": (jog, CYCLE, True),
    "run": (run, CYCLE, True),
    "jump_up": (jump_up, 0.4, False),
    "fall": (fall, 0.6, True),
    "land": (land, 0.5, False),
    "wave": (wave, 1.6, True),
    "cheer": (cheer, 1.8, False),
    "sit": (sit, 2.0, True),
}


def soft(x, limit):
    return limit * math.tanh(x / limit)


def antenna_swing(base, head_rot, loop):
    """The antennae as damped springs carried by the head: where their roots
    speed up, the stalks stay behind, then swing back and wobble. base: the
    place of an antenna's root in each frame, head_rot: the head's turn.
    Returns for each frame the turn (rx, ry) of the lower and upper bones."""
    n = len(base) - 1
    sub = 6
    dt = 1.0 / FPS / sub
    out = [[(0.0, 0.0), (0.0, 0.0)] for _ in range(n + 1)]
    state = [[0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]        # rx, ry and their speeds, for each bone
    springs = ((2 * math.pi * 2.7, 0.2, 0.03), (2 * math.pi * 2.1, 0.16, 0.05))  # frequency, damping, bend per m/s2

    def place(f):
        return base[f % n] if loop else base[min(max(f, 0), n)]

    def accel(f):
        a = (place(f + 1) - 2 * place(f) + place(f - 1)) * (FPS * FPS)
        local = head_rot[f % n if loop else min(max(f, 0), n)].inverted() @ a
        return local

    for cycle in range(6 if loop else 1):
        for f in range(n):
            a0, a1 = accel(f), accel(f + 1)
            for k in range(sub):
                a = a0.lerp(a1, k / sub)
                for b, (om, zeta, gain) in enumerate(springs):
                    st = state[b]
                    drive_x = gain * om * om * (a.y + 0.6 * a.z)
                    drive_y = gain * om * om * (-a.x)
                    st[2] += (-om * om * st[0] - 2 * zeta * om * st[2] + drive_x) * dt
                    st[3] += (-om * om * st[1] - 2 * zeta * om * st[3] + drive_y) * dt
                    st[0] += st[2] * dt
                    st[1] += st[3] * dt
            out[(f + 1) % n if loop else f + 1] = [(soft(state[b][0], 0.5), soft(state[b][1], 0.4)) for b in range(2)]
    if loop:
        out[n] = out[0]
    return out


def bake(arm, name):
    """Writes one animation as an Action: a key on every bone at every frame."""
    fn, seconds, loop = ANIMATIONS[name]
    n = int(round(seconds * FPS))
    bones = [b.name for b in arm.data.bones]
    rest = {b.name: b.matrix_local.to_quaternion() for b in arm.data.bones}
    head_rest = arm.data.bones["head"].matrix_local
    roots = [head_rest.inverted() @ Vector((sign * ANT[0][0], ANT[0][1], ANT[0][2])) for _, sign in SIDES]
    action = bpy.data.actions.new(name)
    action.use_fake_user = True
    arm.animation_data_create()
    arm.animation_data.action = action
    frames, lowered = [], 0.0
    for f in range(n + 1):
        rot, loc, blink, ant, low = evaluate(fn((f % n) / n if loop else f / n), bones)
        frames.append((rot, loc, blink, ant))
        lowered = max(lowered, low)
    if lowered > 0.0:
        print("  %s: hips lowered up to %.3f m to keep the feet in reach" % (name, lowered))

    def apply(frame, antennae=None):
        rot, loc, blink, ant = frame
        for b in bones:
            pb = arm.pose.bones[b]
            r = rot.get(b, Quaternion())
            if antennae and b.startswith("ant"):
                rx, ry = antennae[0 if b.endswith("L") else 1][0 if b.startswith("ant1") else 1]
                r = Quaternion(X_AXIS, rx + ant[0] * (1.0 if b.startswith("ant1") else 1.5)) @ Quaternion(Y_AXIS, ry + ant[1])
            pb.rotation_quaternion = rest[b].inverted() @ r @ rest[b]
        arm.pose.bones["hips"].location = rest["hips"].inverted() @ loc
        # a blink squashes the eyes to a line (the bone points forward: its Z is up)
        up = rest["eyes"].inverted() @ Z_AXIS
        s = 1.0 - 0.93 * blink
        arm.pose.bones["eyes"].scale = [1.0 + (s - 1.0) * abs(c) for c in up]

    # where the head carries the antennae's roots, frame by frame
    base, head_rot = [[], []], []
    for frame in frames:
        apply(frame)
        bpy.context.view_layer.update()
        m = arm.pose.bones["head"].matrix
        head_rot.append(m.to_quaternion() @ head_rest.to_quaternion().inverted())
        for i in range(2):
            base[i].append(m @ roots[i])
    swing = [antenna_swing(base[i], head_rot, loop) for i in range(2)]
    last = {}
    for f, frame in enumerate(frames):
        apply(frame, (swing[0][f], swing[1][f]))
        for b in bones:
            pb = arm.pose.bones[b]
            q = pb.rotation_quaternion.copy()
            if b in last and q.dot(last[b]) < 0.0:
                q.negate()
                pb.rotation_quaternion = q
            last[b] = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
        arm.pose.bones["hips"].keyframe_insert("location", frame=f)
        arm.pose.bones["eyes"].keyframe_insert("scale", frame=f)
    for fc in action.fcurves:
        for k in fc.keyframe_points:
            k.interpolation = "LINEAR"
    return action


def animate(arm):
    """Every animation as its own Action, each on its own NLA track (which
    is how the glTF exporter finds them)."""
    bpy.context.scene.render.fps = FPS
    actions = {}
    for name in ANIMATIONS:
        actions[name] = bake(arm, name)
    arm.animation_data.action = None
    for name, action in actions.items():
        track = arm.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 0, action)
    for pb in arm.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    for key, g in (("walk", WALK), ("jog", JOG), ("run", RUN)):
        print("%s: the feet do not slide at %.2f m/s" % (key, g["stride"] / (g["duty"] * CYCLE)))
    return actions


def export(nemla, arm):
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    for o in bpy.context.scene.objects:
        o.select_set(o in (nemla, arm))
    bpy.context.view_layer.objects.active = arm
    bpy.context.scene.frame_set(0)
    bpy.ops.export_scene.gltf(
        filepath=OUT, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_texcoords=True, export_normals=True, export_tangents=False,
        export_colors=True, export_materials="EXPORT", export_image_format="AUTO",
        export_skins=True, export_all_influences=False, export_def_bones=False,
        export_animations=True, export_animation_mode="ACTIONS", export_nla_strips=True,
        export_frame_range=False, export_force_sampling=True, export_optimize_animation_size=True,
        export_anim_single_armature=True, export_reset_pose_bones=True, export_current_frame=False,
        export_morph=False, export_cameras=False, export_lights=False)
    print("wrote %s (%.0f KB)" % (OUT, os.path.getsize(OUT) / 1024.0))


def show(arm, actions, name, frame):
    """Puts Nemla in a frame of an animation (None: the modelled pose)."""
    arm.animation_data.use_nla = False
    arm.animation_data.action = actions[name] if name else None
    if name is None:
        for pb in arm.pose.bones:
            pb.rotation_quaternion = Quaternion()
            pb.location = (0, 0, 0)
            pb.scale = (1, 1, 1)
    bpy.context.scene.frame_set(frame)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    nemla, arm = build_model()
    actions = animate(arm)
    if not arg("--no-export"):
        export(nemla, arm)
    if RENDERS:
        os.makedirs(RENDERS, exist_ok=True)
        cam = setup_render()
        what = str(arg("--only", "model,poses"))
        if "model" in what:
            show(arm, actions, "idle", 0)
            for name, yaw in (("front", 0), ("three_quarter", 35), ("side", 90), ("back", 180)):
                shoot(cam, name, yaw)
            shoot(cam, "face", 12, dist=1.8, height=1.95, target=(0, 0, 1.88))
            shoot(cam, "game", 180, dist=4.6, height=2.9, target=(0, 0, 1.9), lens=26.7, res=585)
            show(arm, actions, None, 0)
            shoot(cam, "rest", 20)
        if "model" != what:
            for name, frames, yaw in (("walk", (0, 6, 12, 18), 60), ("jog", (0, 4, 8, 12, 16, 20), 75),
                                      ("run", (0, 4, 8, 12, 16, 20), 75), ("jump_up", (0, 5, 12), 50),
                                      ("fall", (5,), 30), ("land", (3, 8), 50), ("wave", (6, 12), 10),
                                      ("cheer", (4, 15, 24, 33), 15), ("sit", (10,), 60), ("idle", (9, 60), 15)):
                if "poses" not in what and name not in what.split(","):
                    continue
                for f in frames:
                    show(arm, actions, name, f)
                    shoot(cam, "%s_%02d" % (name, f), yaw, target=(0, 0, 1.3), dist=float(arg("--dist", 4.6)))
            if "poses" in what:
                show(arm, actions, "run", 4)
                shoot(cam, "run_back", 180, dist=4.6, height=2.9, target=(0, 0, 1.9), lens=26.7, res=585)


main()
