"""Models the pieces of a facade in Blender and bakes them into the atlas the
game paints every building with (scripts/world/facade.gdshaderinc):

  blender -b -noaudio -P city/tools/blender/facade_kit.py [-- preview]

Each piece is real geometry: a wall with its opening cut out, a stone
surround with its mouldings, the window's joinery and glass, louvered
shutters slat by slat (open against the wall, or closed), doors with
panels, shop fronts with their shelves inside, roller shutters, cornices
with dentils. Seen straight on by an orthographic camera, each is baked to
three pictures, packed in assets/textures/:

  facade_albedo.png   RGB colour (white where the wall's own plaster and
                      tint show), A = how much it is wall
  facade_detail.png   R, G = the surface's normal (x right, y up), B =
                      shadow in the nooks (ambient occlusion), A = depth
                      (0 = 25 cm in front of the wall, 1 = 50 cm behind)
  facade_mask.png     R = shutter (takes the building's shutter colour),
                      G = glass, B = inside a shop (lit at night),
                      A = joinery (takes the style's frame colour)

Layout (2048 x 2048, tiles 512 wide; a tile is one 3.1 m bay):
  row 0  rectangular window: shutters open, half, closed | modern window
  row 1  arched window:      shutters open, half, closed | small Casbah window
  row 2  ground floor (4.2 m): shop window, roller shutter, door, stone base
  row 3  the top (1.3 m): cornice with dentils, with brackets, plain coping, shed
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "textures")
TMP = "/tmp/facade_kit"
os.makedirs(TMP, exist_ok=True)

BAY = 3.1
FLOOR = 3.2
GROUND = 4.2
TOP = 1.3          # the top strip: 0.4 m of wall under the roof line, 0.9 m of parapet
WW, WB, WT = 1.2, 0.25, 2.55   # window: width, sill and top above the floor
LEAF = 0.62        # a shutter leaf's width
FRONT, BACK = 0.25, 0.5        # depth coded in the detail map: from 25 cm out to 50 cm in

# Materials: albedo colour, then how much it is (wall, shutter, glass, shop inside, joinery).
MATS = {
    "wall": ((0.9, 0.9, 0.9), (1, 0, 0, 0, 0)),
    "stone": ((1.0, 1.0, 1.0), (1, 0, 0, 0, 0)),        # surrounds, cornices: the wall's tint, lighter
    "plinth": ((0.72, 0.72, 0.72), (1, 0, 0, 0, 0)),
    "joinery": ((0.92, 0.92, 0.92), (0, 0, 0, 0, 1)),
    "shutter": ((0.86, 0.86, 0.86), (0, 1, 0, 0, 0)),
    "glass": ((0.035, 0.04, 0.05), (0, 0, 1, 0, 0)),
    "wood": ((0.36, 0.22, 0.12), (0, 0, 0, 0, 0)),
    "wood_dark": ((0.2, 0.12, 0.07), (0, 0, 0, 0, 0)),
    "brass": ((0.75, 0.6, 0.3), (0, 0, 0, 0, 0)),
    "iron": ((0.06, 0.065, 0.07), (0, 0, 0, 0, 0)),
    "metal": ((0.5, 0.51, 0.52), (0, 0, 0, 0, 0)),      # roller shutters
    "alu": ((0.62, 0.64, 0.66), (0, 0, 0, 0, 0)),
    "panel": ((0.16, 0.17, 0.18), (0, 0, 0, 0, 0)),
    "sign": ((0.3, 0.3, 0.32), (0, 0, 0, 0, 0)),        # the game paints the shop's sign here
    "in_wall": ((0.62, 0.58, 0.5), (0, 0, 0, 1, 0)),
    "in_floor": ((0.4, 0.36, 0.3), (0, 0, 0, 1, 0)),
    "in_shelf": ((0.5, 0.42, 0.32), (0, 0, 0, 1, 0)),
    "curtain": ((0.8, 0.76, 0.68), (0, 0, 1, 0, 0)),
    "grille": ((0.34, 0.2, 0.1), (0, 0, 0, 0, 0)),
    "corrugated": ((0.6, 0.62, 0.64), (1, 0, 0, 0, 0)),
}
GOODS = [(0.75, 0.2, 0.18), (0.85, 0.65, 0.2), (0.25, 0.5, 0.3), (0.2, 0.4, 0.7), (0.85, 0.85, 0.8), (0.6, 0.3, 0.5), (0.9, 0.5, 0.2)]
for i, c in enumerate(GOODS):
    MATS["goods%d" % i] = (c, (0, 0, 0, 1, 0))

_seed = [7]


def rnd() -> float:
    _seed[0] = (_seed[0] * 1103515245 + 12345) & 0x7FFFFFFF
    return _seed[0] / 0x7FFFFFFF


def material(name: str):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    return m


def new_object(name: str, bm, mat: str, bevel: float = 0.0, col=None):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    (col or bpy.context.scene.collection).objects.link(ob)
    mesh.materials.append(material(mat))
    if bevel > 0.0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    for p in mesh.polygons:
        p.use_smooth = bevel > 0.0
    return ob


def box(x0, x1, y0, y1, z0, z1, mat, bevel=0.0, rot_x=0.0, name="box"):
    """A box; y is depth (negative = out of the wall). rot_x tilts it about its own centre."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    m = Matrix.Translation(c) @ Matrix.Rotation(rot_x, 4, "X") @ Matrix.Diagonal((abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), 1.0))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return new_object(name, bm, mat, bevel)


def prism(points, y0, y1, mat, bevel=0.0, name="prism"):
    """A flat outline in x, z (counter-clockwise) pushed from depth y0 to y1."""
    bm = bmesh.new()
    front = [bm.verts.new((x, y0, z)) for x, z in points]
    back = [bm.verts.new((x, y1, z)) for x, z in points]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    n = len(points)
    for i in range(n):
        bm.faces.new([front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm, mat, bevel)


def arch_points(cx, z_spring, r, n=20):
    """The half circle of an arch, from its right foot round to its left."""
    return [(cx + r * math.cos(math.pi * i / n), z_spring + r * math.sin(math.pi * i / n)) for i in range(n + 1)]


def band(points_in, points_out, y0, y1, mat, bevel=0.0, name="band"):
    """A moulding between two outlines with the same number of points (an arch's ring)."""
    bm = bmesh.new()
    n = len(points_in)
    v = [[bm.verts.new((p[0], y, p[1])) for p in pts] for pts in (points_in, points_out) for y in (y0, y1)]
    fi, bi, fo, bo = v
    for i in range(n - 1):
        bm.faces.new([fi[i], fi[i + 1], fo[i + 1], fo[i]])
        bm.faces.new([bi[i], bo[i], bo[i + 1], bi[i + 1]])
        bm.faces.new([fi[i], bi[i], bi[i + 1], fi[i + 1]])
        bm.faces.new([fo[i], fo[i + 1], bo[i + 1], bo[i]])
    bm.faces.new([fi[0], fo[0], bo[0], bi[0]])
    bm.faces.new([fi[-1], bi[-1], bo[-1], fo[-1]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm, mat, bevel)


def wall(x0, z0, w, h, holes, depth=0.25, back=True):
    """A thick wall with one opening sunk `depth` into it. The opening is an
    outline in x, z: a rectangle, or a rectangle with an arch on top (then
    its points run right foot, round the arch, left foot after the two feet
    on the sill). Built from plain blocks, so its faces are clean."""
    pts = holes[0]
    xs = [p[0] for p in pts]
    zs = [p[1] for p in pts]
    a, b, zb, zt = min(xs), max(xs), min(zs), max(zs)
    box(x0, a, 0.0, 0.6, z0, z0 + h, "wall", name="wall")
    box(b, x0 + w, 0.0, 0.6, z0, z0 + h, "wall", name="wall")
    if zb > z0 + 1e-4:
        box(a, b, 0.0, 0.6, z0, zb, "wall", name="wall")
    if len(pts) == 4:
        box(a, b, 0.0, 0.6, zt, z0 + h, "wall", name="wall")
    else:
        # above an arch: the wall between the arch and the top of the tile
        arch = pts[2:]                       # right foot ... left foot
        spring = arch[0][1]
        outline = [(a, z0 + h), (a, spring)] + list(reversed(arch))[1:-1] + [(b, spring), (b, z0 + h)]
        prism(outline, 0.0, 0.6, "wall", name="wall")
    if back:
        box(a, b, depth, 0.6, zb, zt, "wall", name="wall_back")


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


# --- pieces -----------------------------------------------------------------------
def shutter_leaf(x0, x1, z0, z1, y, slats=True):
    """A louvered leaf lying in the plane y (its front at y - 0.035)."""
    t = 0.035
    s = 0.055
    box(x0, x0 + s, y - t, y, z0, z1, "shutter", 0.006)
    box(x1 - s, x1, y - t, y, z0, z1, "shutter", 0.006)
    mid = (z0 + z1) / 2
    for a, b in ((z0, z0 + 0.09), (z1 - 0.07, z1), (mid - 0.04, mid + 0.04)):
        box(x0 + s, x1 - s, y - t, y, a, b, "shutter", 0.006)
    if slats:
        for a, b in ((z0 + 0.09, mid - 0.04), (mid + 0.04, z1 - 0.07)):
            z = a + 0.03
            while z < b - 0.02:
                box(x0 + s, x1 - s, y - t * 0.85, y - t * 0.15, z - 0.022, z + 0.022, "shutter", 0.0, rot_x=math.radians(-38))
                z += 0.046
    # hinges
    box(x0 - 0.01, x0 + 0.03, y - t - 0.006, y - t, z0 + 0.3, z0 + 0.42, "iron")
    box(x0 - 0.01, x0 + 0.03, y - t - 0.006, y - t, z1 - 0.42, z1 - 0.3, "iron")


def casement(x0, x1, z0, z1, y, bars=2, arch_top=0.0):
    """A window's joinery in the plane y: the frame, two leaves with glazing bars, the glass behind."""
    f = 0.05
    box(x0, x0 + f, y - 0.05, y, z0, z1, "joinery", 0.006)
    box(x1 - f, x1, y - 0.05, y, z0, z1, "joinery", 0.006)
    box(x0, x1, y - 0.05, y, z0, z0 + f, "joinery", 0.006)
    box(x0, x1, y - 0.05, y, z1 - f, z1, "joinery", 0.006)
    mid = (x0 + x1) / 2
    box(mid - 0.035, mid + 0.035, y - 0.06, y, z0, z1, "joinery", 0.006)
    for side in ((x0 + f, mid - 0.035), (mid + 0.035, x1 - f)):
        box(side[0], side[0] + 0.04, y - 0.04, y, z0 + f, z1 - f, "joinery", 0.004)
        box(side[1] - 0.04, side[1], y - 0.04, y, z0 + f, z1 - f, "joinery", 0.004)
        for k in range(1, bars + 1):
            z = z0 + (z1 - z0) * k / (bars + 1)
            box(side[0], side[1], y - 0.035, y, z - 0.014, z + 0.014, "joinery", 0.003)
    box(mid - 0.012, mid + 0.02, y - 0.075, y - 0.06, (z0 + z1) / 2 - 0.08, (z0 + z1) / 2 + 0.08, "brass", 0.004)
    box(x0, x1, y, y + 0.01, z0, z1 + arch_top, "glass")


def window_rect(x0, state):
    """A tall window with a stone surround; state: open, half, closed, none (no shutters)."""
    cx = x0 + BAY / 2
    a, b = cx - WW / 2, cx + WW / 2
    wall(x0, 0.0, BAY, FLOOR, [rect(a, b, WB, WT)])
    # the surround: flat architrave, a moulded head on two brackets, a sill
    box(a - 0.15, a, -0.035, 0.02, WB, WT + 0.15, "stone", 0.012)
    box(b, b + 0.15, -0.035, 0.02, WB, WT + 0.15, "stone", 0.012)
    box(a, b, -0.035, 0.02, WT, WT + 0.15, "stone", 0.012)
    box(a - 0.2, b + 0.2, -0.07, 0.02, WT + 0.15, WT + 0.21, "stone", 0.014)
    box(a - 0.26, b + 0.26, -0.13, 0.02, WT + 0.21, WT + 0.29, "stone", 0.02)
    box(a - 0.23, b + 0.23, -0.1, 0.02, WT + 0.29, WT + 0.33, "stone", 0.012)
    for bx in (a - 0.17, b + 0.07):
        box(bx, bx + 0.1, -0.11, 0.02, WT + 0.02, WT + 0.21, "stone", 0.025)
    box(a - 0.2, b + 0.2, -0.09, 0.05, WB - 0.07, WB, "stone", 0.015)
    box(a - 0.13, b + 0.13, -0.05, 0.02, WB - 0.13, WB - 0.07, "stone", 0.012)
    casement(a, b, WB, WT, 0.2, bars=3)
    shutters(a, b, WB, WT, state)
    course(x0)


def shutters(a, b, z0, z1, state):
    mid = (a + b) / 2
    if state == "none":
        return
    left_open = state == "open"
    right_open = state in ("open", "half")
    if left_open:
        shutter_leaf(a - LEAF, a - 0.01, z0, z1, -0.012)
    else:
        shutter_leaf(a + 0.005, mid - 0.004, z0 + 0.005, z1 - 0.005, 0.11)
    if right_open:
        shutter_leaf(b + 0.01, b + LEAF, z0, z1, -0.012)
    else:
        shutter_leaf(mid + 0.004, b - 0.005, z0 + 0.005, z1 - 0.005, 0.11)


def course(x0, z=FLOOR):
    """The moulded string course that runs under the next floor."""
    box(x0 - 0.1, x0 + BAY + 0.1, -0.06, 0.02, z - 0.13, z - 0.03, "stone", 0.02)
    box(x0 - 0.1, x0 + BAY + 0.1, -0.035, 0.02, z - 0.17, z - 0.13, "stone", 0.01)
    box(x0 - 0.1, x0 + BAY + 0.1, -0.03, 0.02, z - 0.03, z + 0.02, "stone", 0.01)


def window_arch(x0, state):
    """A round-headed window: shutters up to the springing, a fanlight above."""
    cx = x0 + BAY / 2
    a, b = cx - WW / 2, cx + WW / 2
    r = WW / 2
    spring = WT - r
    opening = [(a, WB), (b, WB)] + arch_points(cx, spring, r)
    wall(x0, 0.0, BAY, FLOOR, [opening])
    # pilaster jambs, impost blocks, a moulded archivolt and its keystone
    box(a - 0.16, a, -0.04, 0.02, WB, spring, "stone", 0.012)
    box(b, b + 0.16, -0.04, 0.02, WB, spring, "stone", 0.012)
    box(a - 0.2, a + 0.0, -0.075, 0.02, spring - 0.04, spring + 0.07, "stone", 0.016)
    box(b - 0.0, b + 0.2, -0.075, 0.02, spring - 0.04, spring + 0.07, "stone", 0.016)
    inner = arch_points(cx, spring + 0.07, r)
    band(inner, arch_points(cx, spring + 0.07, r + 0.16), -0.045, 0.02, "stone", 0.012)
    band(arch_points(cx, spring + 0.07, r + 0.16), arch_points(cx, spring + 0.07, r + 0.21), -0.075, 0.02, "stone", 0.012)
    key = [(cx - 0.07, WT - 0.02), (cx + 0.07, WT - 0.02), (cx + 0.11, WT + 0.32), (cx - 0.11, WT + 0.32)]
    prism(key, -0.11, 0.02, "stone", 0.02)
    box(a - 0.2, b + 0.2, -0.09, 0.05, WB - 0.07, WB, "stone", 0.015)
    box(a - 0.13, b + 0.13, -0.05, 0.02, WB - 0.13, WB - 0.07, "stone", 0.012)
    # the fanlight: a half wheel of glazing bars
    band(arch_points(cx, spring, r - 0.05), arch_points(cx, spring, r), 0.15, 0.2, "joinery", 0.006)
    for k in range(1, 4):
        ang = math.pi * k / 4
        p = Vector((cx + (r - 0.03) * math.cos(ang) / 2, 0.175, spring + (r - 0.03) * math.sin(ang) / 2))
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        m = Matrix.Translation(p) @ Matrix.Rotation(-(ang - math.pi / 2), 4, "Y") @ Matrix.Diagonal((0.028, 0.035, r - 0.05, 1.0))
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        new_object("bar", bm, "joinery", 0.003)
    box(a, b, 0.14, 0.2, spring - 0.03, spring + 0.03, "joinery", 0.006)
    prism([(a, spring)] + list(reversed(arch_points(cx, spring, r)))[1:], 0.2, 0.21, "glass")
    casement(a, b, WB, spring, 0.2, bars=2)
    shutters(a, b, WB, spring, state)
    course(x0)


def window_modern(x0):
    """A wide aluminium window in a concrete frame, a spandrel panel under it."""
    a, b = x0 + 0.25, x0 + BAY - 0.25
    z0, z1 = 0.9, FLOOR - 0.35
    wall(x0, 0.0, BAY, FLOOR, [rect(a, b, z0, z1)], depth=0.18)
    box(a - 0.06, b + 0.06, -0.05, 0.02, z0 - 0.08, z0, "stone", 0.01)
    box(a - 0.06, b + 0.06, -0.04, 0.02, z1, z1 + 0.07, "stone", 0.01)
    for x in (a, (a * 2 + b) / 3, (a + b * 2) / 3, b - 0.05):
        box(x, x + 0.05, 0.08, 0.14, z0, z1, "alu", 0.004)
    box(a, b, 0.08, 0.14, z0, z0 + 0.05, "alu", 0.004)
    box(a, b, 0.08, 0.14, z1 - 0.05, z1, "alu", 0.004)
    box(a, b, 0.08, 0.14, z1 - 0.62, z1 - 0.58, "alu", 0.004)
    box(a, b, 0.14, 0.15, z0, z1, "glass")
    box(x0 + 0.02, x0 + BAY - 0.02, -0.012, 0.02, 0.12, z0 - 0.14, "stone", 0.008)


def window_casbah(x0):
    """A small deep window behind a wooden grille, in a thick whitewashed wall."""
    cx = x0 + BAY / 2
    a, b = cx - 0.35, cx + 0.35
    z0, z1 = 1.1, 2.1
    wall(x0, 0.0, BAY, FLOOR, [rect(a, b, z0, z1)], depth=0.3)
    box(a - 0.04, b + 0.04, -0.05, 0.03, z0 - 0.06, z0, "wood_dark", 0.01)
    box(a - 0.02, b + 0.02, -0.03, 0.03, z1, z1 + 0.05, "wood_dark", 0.008)
    for k in range(6):
        x = a + 0.06 + k * (b - a - 0.12) / 5
        box(x - 0.014, x + 0.014, 0.03, 0.06, z0, z1, "grille", 0.004)
    for k in range(1, 5):
        z = z0 + (z1 - z0) * k / 5
        box(a, b, 0.045, 0.07, z - 0.012, z + 0.012, "grille", 0.004)
    box(a, a + 0.04, 0.2, 0.26, z0, z1, "wood_dark", 0.004)
    box(b - 0.04, b, 0.2, 0.26, z0, z1, "wood_dark", 0.004)
    box(a, b, 0.26, 0.27, z0, z1, "glass")
    # lumps of old plaster
    for k in range(5):
        px, pz, w = x0 + 0.3 + rnd() * 2.4, 0.2 + rnd() * 2.6, 0.3 + rnd() * 0.5
        if abs(px - cx) < 0.9 and 0.8 < pz < 2.5:
            continue
        box(px, px + w, -0.012, 0.02, pz, pz + w * 0.7, "wall", 0.03)


# --- the ground floor ---------------------------------------------------------------
def shop_frame(x0, back=True):
    """What every shop bay has: stone piers, the fascia for the sign, a band on top."""
    a, b = x0 + 0.3, x0 + BAY - 0.3
    wall(x0, 0.0, BAY, GROUND, [rect(a, b, 0.0, GROUND - 1.05)], depth=0.45, back=back)
    for px in (x0, b):
        box(px + 0.02, px + 0.28, -0.03, 0.02, 0.0, GROUND - 0.3, "stone", 0.012)
        box(px + 0.0, px + 0.3, -0.06, 0.02, 0.0, 0.5, "plinth", 0.015)
        for z in (1.0, 1.5, 2.0, 2.5, 3.0):
            box(px + 0.02, px + 0.28, -0.012, -0.0, z - 0.012, z + 0.012, "plinth")
    box(a, b, -0.05, 0.02, GROUND - 1.05, GROUND - 0.3, "sign", 0.01)
    box(a - 0.02, b + 0.02, -0.07, 0.02, GROUND - 0.33, GROUND - 0.28, "stone", 0.01)
    box(a - 0.02, b + 0.02, -0.07, 0.02, GROUND - 1.07, GROUND - 1.03, "alu", 0.008)
    course(x0, GROUND)
    return a, b


def shop_window(x0):
    a, b = shop_frame(x0, back=False)
    top = GROUND - 1.05
    y = 0.3
    door = b - 0.95
    box(a, door, y - 0.05, y, 0.0, 0.45, "panel", 0.008)             # stall riser
    for x in (a, door - 0.05, door, b - 0.05, (a + door) / 2 - 0.02):
        box(x, x + 0.05, y - 0.06, y, 0.0 if x >= door - 0.05 else 0.45, top, "alu", 0.005)
    box(a, b, y - 0.06, y, top - 0.05, top, "alu", 0.005)
    box(a, door, y - 0.06, y, 0.45, 0.5, "alu", 0.005)
    box(a, b, y - 0.06, y, 2.45, 2.5, "alu", 0.005)
    box(door + 0.05, b - 0.05, y - 0.05, y, 0.0, 0.12, "alu", 0.004)  # the door's kick plate
    box(door + 0.1, door + 0.13, y - 0.1, y - 0.06, 1.0, 1.4, "alu", 0.006)
    glass = box(a, b, y, y + 0.01, 0.0, top, "glass", name="shop_glass")
    glass["see_through"] = True
    # inside: floor, back wall, shelves full of goods, a counter
    box(a, b, y, 2.2, -0.02, 0.0, "in_floor")
    box(a, b, 2.2, 2.25, 0.0, top, "in_wall")
    box(a - 0.02, a, y, 2.2, 0.0, top, "in_wall")
    box(b, b + 0.02, y, 2.2, 0.0, top, "in_wall")
    for z in (0.75, 1.25, 1.75, 2.25):
        box(a + 0.1, door - 0.1, 1.75, 2.2, z, z + 0.04, "in_shelf", 0.004)
        x = a + 0.14
        while x < door - 0.3:
            w = 0.1 + rnd() * 0.14
            h = 0.18 + rnd() * 0.24
            box(x, x + w, 1.8, 2.1, z + 0.04, z + 0.04 + h, "goods%d" % int(rnd() * len(GOODS)), 0.006)
            x += w + 0.02 + rnd() * 0.05
    box(a + 0.15, door - 0.25, 0.9, 1.3, 0.0, 0.95, "in_shelf", 0.01)
    for k in range(5):
        x = a + 0.25 + k * 0.28
        box(x, x + 0.2, 0.95, 1.2, 0.95, 1.1 + rnd() * 0.12, "goods%d" % int(rnd() * len(GOODS)), 0.01)


def shop_roller(x0):
    a, b = shop_frame(x0)
    top = GROUND - 1.05
    y = 0.2
    box(a, b, y - 0.12, y + 0.05, top - 0.3, top, "metal", 0.01)      # the roll's box
    box(a, a + 0.06, y - 0.05, y + 0.03, 0.0, top - 0.3, "metal", 0.004)
    box(b - 0.06, b, y - 0.05, y + 0.03, 0.0, top - 0.3, "metal", 0.004)
    z = 0.06
    while z < top - 0.3:
        box(a + 0.06, b - 0.06, y - 0.03, y + 0.01, z - 0.036, z + 0.036, "metal", 0.012)
        z += 0.085
    box(a + 0.06, b - 0.06, y - 0.045, y + 0.01, 0.0, 0.07, "metal", 0.006)
    cx = (a + b) / 2
    box(cx - 0.05, cx + 0.05, y - 0.07, y - 0.03, 0.08, 0.2, "brass", 0.01)
    box(a + 0.05, b - 0.05, y + 0.05, y + 0.06, 0.0, top, "panel")


def shop_door(x0):
    """A building's street door: a stone portal, a double door with panels, a fanlight with ironwork."""
    cx = x0 + BAY / 2
    a, b = cx - 0.8, cx + 0.8
    top = 3.15
    wall(x0, 0.0, BAY, GROUND, [rect(a, b, 0.0, top)], depth=0.35)
    box(x0, x0 + BAY, -0.05, 0.02, 0.0, 0.5, "plinth", 0.015)
    for z in (1.0, 1.5, 2.0, 2.5, 3.0, 3.5):
        box(x0, a - 0.3, -0.012, 0.0, z - 0.012, z + 0.012, "plinth")
        box(b + 0.3, x0 + BAY, -0.012, 0.0, z - 0.012, z + 0.012, "plinth")
    for px in (a - 0.26, b):
        box(px, px + 0.26, -0.07, 0.02, 0.0, top, "stone", 0.015)
        box(px - 0.03, px + 0.29, -0.1, 0.02, 0.0, 0.3, "stone", 0.015)
        box(px - 0.03, px + 0.29, -0.1, 0.02, top - 0.12, top + 0.02, "stone", 0.015)
    box(a - 0.3, b + 0.3, -0.07, 0.02, top + 0.02, top + 0.3, "stone", 0.012)
    box(a - 0.36, b + 0.36, -0.16, 0.02, top + 0.3, top + 0.4, "stone", 0.025)
    box(a - 0.32, b + 0.32, -0.12, 0.02, top + 0.4, top + 0.45, "stone", 0.012)
    k = a - 0.24
    while k < b + 0.2:
        box(k, k + 0.07, -0.11, 0.02, top + 0.22, top + 0.3, "stone", 0.008)   # dentils
        k += 0.14
    y = 0.28
    fan = 2.5
    box(a, b, y - 0.08, y, fan, fan + 0.08, "wood_dark", 0.01)
    box(a, b, y, y + 0.01, fan + 0.08, top, "glass")
    for i in range(7):
        x = a + (b - a) * (i + 0.5) / 7
        box(x - 0.012, x + 0.012, y - 0.04, y - 0.01, fan + 0.08, top, "iron", 0.004)
    for r in (0.12, 0.2):
        band(arch_points(cx, fan + 0.08, r - 0.012, 12), arch_points(cx, fan + 0.08, r + 0.012, 12), y - 0.04, y - 0.015, "iron", 0.003)
    for side in (-1, 1):
        d0, d1 = (a, cx - 0.01) if side < 0 else (cx + 0.01, b)
        box(d0, d1, y - 0.06, y, 0.0, fan, "wood", 0.008)
        for z0, z1 in ((0.16, 0.7), (0.82, 1.6), (1.72, 2.36)):
            box(d0 + 0.12, d1 - 0.12, y - 0.075, y - 0.05, z0, z1, "wood", 0.02)
            box(d0 + 0.2, d1 - 0.2, y - 0.09, y - 0.07, z0 + 0.08, z1 - 0.08, "wood_dark", 0.02)
        hx = cx - 0.1 * side - 0.02
        box(hx, hx + 0.04, y - 0.13, y - 0.06, 1.12, 1.2, "brass", 0.015)
    box(a - 0.1, b + 0.1, -0.12, y, -0.02, 0.06, "plinth", 0.015)   # the step
    course(x0, GROUND)


def ground_base(x0):
    """A ground floor with no shop: banded stone, a barred window."""
    cx = x0 + BAY / 2
    a, b = cx - 0.5, cx + 0.5
    z0, z1 = 1.5, 2.9
    wall(x0, 0.0, BAY, GROUND, [rect(a, b, z0, z1)], depth=0.22)
    box(x0, x0 + BAY, -0.06, 0.02, 0.0, 0.55, "plinth", 0.02)
    z = 0.6
    while z < GROUND - 0.5:
        if not (z0 - 0.5 < z < z1 + 0.05):
            box(x0, x0 + BAY, -0.035, 0.02, z, z + 0.4, "stone", 0.02)
        else:
            box(x0, a - 0.18, -0.035, 0.02, z, z + 0.4, "stone", 0.02)
            box(b + 0.18, x0 + BAY, -0.035, 0.02, z, z + 0.4, "stone", 0.02)
        z += 0.46
    box(a - 0.14, b + 0.14, -0.05, 0.02, z0 - 0.1, z0, "stone", 0.012)
    box(a - 0.14, a, -0.04, 0.02, z0, z1 + 0.14, "stone", 0.012)
    box(b, b + 0.14, -0.04, 0.02, z0, z1 + 0.14, "stone", 0.012)
    box(a, b, -0.04, 0.02, z1, z1 + 0.14, "stone", 0.012)
    casement(a, b, z0, z1, 0.18, bars=2)
    for i in range(6):
        x = a + (b - a) * (i + 0.5) / 6
        box(x - 0.012, x + 0.012, 0.02, 0.045, z0, z1, "iron", 0.004)
    for z in (z0 + 0.25, z1 - 0.25):
        box(a, b, 0.015, 0.045, z - 0.012, z + 0.012, "iron", 0.004)
    course(x0, GROUND)


# --- the top ------------------------------------------------------------------------
def top_strip(x0, kind):
    """0.4 m of wall, the cornice at the roof line (z = 0.4), then 0.9 m of parapet."""
    roof = 0.4
    box(x0, x0 + BAY, 0.0, 0.6, 0.0, TOP, "corrugated" if kind == "shed" else "wall")
    if kind == "dentils" or kind == "brackets":
        box(x0 - 0.1, x0 + BAY + 0.1, -0.04, 0.02, roof - 0.3, roof - 0.2, "stone", 0.012)
        step = 0.155 if kind == "dentils" else 0.62
        k = x0 + 0.03
        while k < x0 + BAY:
            if kind == "dentils":
                box(k, k + 0.08, -0.1, 0.02, roof - 0.2, roof - 0.09, "stone", 0.008)
            else:
                prism([(k, roof - 0.34), (k + 0.14, roof - 0.34), (k + 0.14, roof - 0.07), (k, roof - 0.07)], -0.2, 0.02, "stone", 0.02)
                box(k - 0.01, k + 0.15, -0.09, 0.02, roof - 0.4, roof - 0.34, "stone", 0.012)
            k += step
        box(x0 - 0.1, x0 + BAY + 0.1, -0.2, 0.02, roof - 0.09, roof + 0.0, "stone", 0.02)
        box(x0 - 0.1, x0 + BAY + 0.1, -0.24, 0.02, roof + 0.0, roof + 0.06, "stone", 0.02)
        box(x0 - 0.1, x0 + BAY + 0.1, -0.02, 0.02, roof + 0.12, TOP - 0.1, "stone", 0.008)
        if kind == "brackets":
            for k in range(8):   # a parapet of little balusters
                x = x0 + 0.19 + k * 0.39
                box(x - 0.05, x + 0.05, -0.03, 0.03, roof + 0.2, TOP - 0.16, "stone", 0.03)
                box(x + 0.09, x + 0.3, 0.03, 0.05, roof + 0.2, TOP - 0.16, "plinth")
        box(x0 - 0.1, x0 + BAY + 0.1, -0.05, 0.02, TOP - 0.1, TOP, "stone", 0.015)
    elif kind == "plain":
        box(x0 - 0.1, x0 + BAY + 0.1, -0.035, 0.02, roof - 0.06, roof + 0.04, "stone", 0.012)
        box(x0 - 0.1, x0 + BAY + 0.1, -0.05, 0.02, TOP - 0.09, TOP, "stone", 0.015)
    else:
        for k in range(21):   # corrugated sheet and a gutter
            x = x0 + 0.075 + k * 0.15
            box(x - 0.045, x + 0.045, -0.02, 0.02, 0.0, TOP - 0.1, "corrugated", 0.02)
        box(x0 - 0.1, x0 + BAY + 0.1, -0.08, 0.02, TOP - 0.12, TOP, "metal", 0.02)


# --- the atlas -------------------------------------------------------------------------
# name, builder, column, row, height in metres
TILES = [
    ("rect_open", lambda x: window_rect(x, "open"), 0, 0, FLOOR), ("rect_half", lambda x: window_rect(x, "half"), 1, 0, FLOOR),
    ("rect_closed", lambda x: window_rect(x, "closed"), 2, 0, FLOOR), ("modern", window_modern, 3, 0, FLOOR),
    ("arch_open", lambda x: window_arch(x, "open"), 0, 1, FLOOR), ("arch_half", lambda x: window_arch(x, "half"), 1, 1, FLOOR),
    ("arch_closed", lambda x: window_arch(x, "closed"), 2, 1, FLOOR), ("casbah", window_casbah, 3, 1, FLOOR),
    ("shop", shop_window, 0, 2, GROUND), ("roller", shop_roller, 1, 2, GROUND), ("door", shop_door, 2, 2, GROUND), ("base", ground_base, 3, 2, GROUND),
    ("top_dentils", lambda x: top_strip(x, "dentils"), 0, 3, TOP), ("top_brackets", lambda x: top_strip(x, "brackets"), 1, 3, TOP),
    ("top_plain", lambda x: top_strip(x, "plain"), 2, 3, TOP), ("top_shed", lambda x: top_strip(x, "shed"), 3, 3, TOP),
]
ROW_Y = [0, 512, 1024, 1792]
ROW_H = [512, 512, 768, 256]


def emission(mat, color, strength=1.0, noise=None):
    """Makes a material glow one flat colour (so a render is that colour, unlit)."""
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength
    em.inputs["Color"].default_value = (color[0], color[1], color[2], 1.0)
    if noise:
        # a little grain: wood along its length, stains on stone and metal
        tex = nt.nodes.new("ShaderNodeTexNoise")
        mapping = nt.nodes.new("ShaderNodeMapping")
        coord = nt.nodes.new("ShaderNodeTexCoord")
        mapping.inputs["Scale"].default_value = noise[0]
        tex.inputs["Scale"].default_value = noise[1]
        tex.inputs["Detail"].default_value = 6.0
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs["Fac"].default_value = noise[2]
        mix.inputs["Color1"].default_value = (color[0], color[1], color[2], 1.0)
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.3
        ramp.color_ramp.elements[1].position = 0.75
        nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
        nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        nt.links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], mix.inputs["Color2"])
        nt.links.new(mix.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])


NOISE = {"wood": ((1.5, 1.5, 30.0), 6.0, 0.55), "wood_dark": ((1.5, 1.5, 30.0), 6.0, 0.5), "metal": ((40.0, 1.0, 2.0), 3.0, 0.3), "plinth": ((1.0, 1.0, 1.0), 9.0, 0.25),
         "shutter": ((2.0, 2.0, 12.0), 5.0, 0.18), "in_wall": ((1.0, 1.0, 1.0), 3.0, 0.3), "corrugated": ((30.0, 1.0, 1.5), 3.0, 0.3)}


def override(kind):
    """One material for everything: the normal, the nook shadow or the depth as a colour."""
    mat = material("_" + kind)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    if kind == "normal":
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        comb = nt.nodes.new("ShaderNodeCombineXYZ")
        nt.links.new(geo.outputs["Normal"], sep.inputs["Vector"])
        # x to the right, y up (the world's z), z out of the wall (the world's -y), packed 0..1
        for i, (src, sign) in enumerate((("X", 1.0), ("Z", 1.0), ("Y", -1.0))):
            m = nt.nodes.new("ShaderNodeMath")
            m.operation = "MULTIPLY_ADD"
            m.inputs[1].default_value = 0.5 * sign
            m.inputs[2].default_value = 0.5
            nt.links.new(sep.outputs[src], m.inputs[0])
            nt.links.new(m.outputs[0], comb.inputs[i])
        nt.links.new(comb.outputs[0], em.inputs["Color"])
    elif kind == "ao":
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 24
        ao.inputs["Distance"].default_value = 0.45
        nt.links.new(ao.outputs["AO"], em.inputs["Color"])
    elif kind == "depth":
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        m = nt.nodes.new("ShaderNodeMath")
        m.operation = "MULTIPLY_ADD"
        m.inputs[1].default_value = 1.0 / (FRONT + BACK)
        m.inputs[2].default_value = FRONT / (FRONT + BACK)
        m.use_clamp = True
        nt.links.new(geo.outputs["Position"], sep.inputs["Vector"])
        nt.links.new(sep.outputs["Y"], m.inputs[0])
        nt.links.new(m.outputs[0], em.inputs["Color"])
    return mat


def render(path, cx, cz, w, h, px_w, px_h, samples):
    """Renders the w x h metres around (cx, cz) into px_w x px_h pixels (the
    pixels need not be square: a 3.1 x 3.2 m tile fills 512 x 512)."""
    sc = bpy.context.scene
    cam = sc.camera
    cam.location = (cx, -8.0, cz)
    ax, ay = w / px_w, h / px_h
    sc.render.pixel_aspect_x = max(1.0, ax / ay)
    sc.render.pixel_aspect_y = max(1.0, ay / ax)
    cam.data.ortho_scale = max(w, h)
    sc.render.resolution_x = px_w
    sc.render.resolution_y = px_h
    sc.render.resolution_percentage = 100
    sc.cycles.samples = samples
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main(preview: bool) -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 0
    sc.cycles.pixel_filter_type = "BLACKMAN_HARRIS"
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "Raw"       # the numbers as they are, no film look
    sc.view_settings.look = "None"
    sc.display_settings.display_device = "sRGB"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.image_settings.color_depth = "8"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0, 0, 0, 1)
    sc.world = world
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name in MATS:
        material(name)
    # every tile stands at its own place along x, 6 m apart
    places = {}
    for i, (name, build, col, row, height) in enumerate(TILES):
        x0 = i * 6.0
        _seed[0] = 7 + i * 13
        build(x0)
        places[name] = (x0, height)
    glass_objs = [o for o in sc.objects if o.get("see_through")]
    scale = 2 if not preview else 1
    passes = {}
    for pass_name in ("albedo", "ids_a", "ids_b", "normal", "ao", "depth"):
        sc.view_layers[0].material_override = None
        for g in glass_objs:
            g.hide_render = pass_name == "albedo"   # the shop's inside shows through its glass
        if pass_name in ("albedo", "ids_a", "ids_b"):
            for name, (albedo, ids) in MATS.items():
                if pass_name == "albedo":
                    emission(material(name), albedo, noise=NOISE.get(name))
                elif pass_name == "ids_a":
                    emission(material(name), (ids[1], ids[2], ids[3]))
                else:
                    emission(material(name), (ids[0], ids[4], 0.0))
        else:
            sc.view_layers[0].material_override = override(pass_name)
        samples = {"albedo": 16, "ids_a": 16, "ids_b": 16, "normal": 16, "ao": 48, "depth": 16}[pass_name]
        passes[pass_name] = {}
        for name, build, col, row, height in TILES:
            x0, h = places[name]
            path = os.path.join(TMP, "%s_%s.png" % (name, pass_name))
            render(path, x0 + BAY / 2, h / 2, BAY, h, 512 * scale, ROW_H[row] * scale, samples if not preview else max(4, samples // 4))
            passes[pass_name][name] = path
        print("pass", pass_name, "done")
    pack(passes)


def pack(passes) -> None:
    """Puts the tiles' renders together into the three pictures of the atlas."""
    import numpy as np

    def load(path):
        img = bpy.data.images.load(path)
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]   # top row first
        bpy.data.images.remove(img)
        return a

    def shrink(a, w, h):
        if a.shape[1] == w:
            return a
        return a.reshape(h, a.shape[0] // h, w, a.shape[1] // w, 4).mean(axis=(1, 3))

    albedo = np.zeros((2048, 2048, 4), np.float32)
    detail = np.zeros((2048, 2048, 4), np.float32)
    mask = np.zeros((2048, 2048, 4), np.float32)
    for name, build, col, row, height in TILES:
        x, y, h = col * 512, ROW_Y[row], ROW_H[row]
        t = {k: shrink(load(v[name]), 512, h) for k, v in passes.items()}
        albedo[y:y + h, x:x + 512, :3] = t["albedo"][:, :, :3]
        albedo[y:y + h, x:x + 512, 3] = t["ids_b"][:, :, 0]
        detail[y:y + h, x:x + 512, 0] = t["normal"][:, :, 0]
        detail[y:y + h, x:x + 512, 1] = t["normal"][:, :, 1]
        detail[y:y + h, x:x + 512, 2] = t["ao"][:, :, 0]
        detail[y:y + h, x:x + 512, 3] = t["depth"][:, :, 0]
        mask[y:y + h, x:x + 512, :3] = t["ids_a"][:, :, :3]
        mask[y:y + h, x:x + 512, 3] = t["ids_b"][:, :, 1]
    for name, a in (("facade_albedo", albedo), ("facade_detail", detail), ("facade_mask", mask)):
        img = bpy.data.images.new(name, 2048, 2048, alpha=True)
        img.colorspace_settings.name = "sRGB" if name == "facade_albedo" else "Non-Color"
        img.pixels = np.clip(a[::-1], 0.0, 1.0).ravel().tolist()
        img.filepath_raw = os.path.join(OUT, name + ".png")
        img.file_format = "PNG"
        img.save()
        print("wrote", img.filepath_raw)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main("preview" in args)
