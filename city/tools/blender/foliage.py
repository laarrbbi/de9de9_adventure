"""Models leaves in Blender and bakes them to the cards the game's palms and
trees are made of (scripts/world/plants.gd):

  blender -b -noaudio -P city/tools/blender/foliage.py

  palm_frond.png (+ _nor)  a date palm's frond: a rachis with some 150
                            leaflets, each creased along its rib, 1024 x 256,
                            the base at the left
  palm_fan.png (+ _nor)    a Washingtonia's fan: pleated segments with
                            drooping, split tips, 512 x 256, the stalk at the
                            bottom middle
  foliage.png (+ _nor)     a spray of a few hundred broad leaves on twigs,
                            512 x 512, for the crowns of trees

Each is real geometry seen straight on: its colour (unlit, darkened where
leaves shade each other), its outline as alpha, and its normals, so the
sun catches each leaflet in the game.
"""
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "textures")
TMP = "/tmp/foliage_kit"
os.makedirs(TMP, exist_ok=True)

GREENS = [(0.23, 0.4, 0.13), (0.29, 0.47, 0.16), (0.2, 0.35, 0.12), (0.35, 0.52, 0.19), (0.27, 0.44, 0.2), (0.39, 0.55, 0.23)]
_seed = [11]


def rnd(a=0.0, b=1.0) -> float:
    _seed[0] = (_seed[0] * 1103515245 + 12345) & 0x7FFFFFFF
    return a + (b - a) * _seed[0] / 0x7FFFFFFF


def material(name, color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (color[0], color[1], color[2], 1.0)
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return m


def leaf(bm, base: Vector, along: Vector, up: Vector, length, width, mat, crease=0.25, droop=0.0, points=5):
    """A leaf from `base` along `along`: widest a third of the way, pointed at
    the tip, folded along its rib by `crease`, its tip bent down by `droop`."""
    side = along.cross(up).normalized()
    rib = []
    for i in range(points + 1):
        t = i / points
        w = width * (math.sin(math.pi * (t * 0.92 + 0.08)) ** 0.8) * (1.0 - 0.25 * t)
        if i == points:
            w = 0.0
        centre = base + along * (length * t) - up * (droop * length * t * t)
        lift = up * (w * crease)
        rib.append((centre, centre - side * w + lift, centre + side * w + lift))
    verts = [[bm.verts.new(p) for p in row] for row in rib]
    for i in range(points):
        for a, b in ((0, 1), (2, 0)):
            if i == points - 1:
                f = bm.faces.new([verts[i][a], verts[i][b], verts[i + 1][0]])
            else:
                f = bm.faces.new([verts[i][a], verts[i][b], verts[i + 1][b], verts[i + 1][a]])
            f.material_index = mat
            f.smooth = True


def stick(bm, a: Vector, b: Vector, r0, r1, mat, up=Vector((0, 0, 1))):
    """A flat strip from a to b (a stalk or twig), a little rounded."""
    d = (b - a).normalized()
    side = d.cross(up).normalized()
    v = [bm.verts.new(a - side * r0), bm.verts.new(a + up * r0 * 0.7), bm.verts.new(a + side * r0),
         bm.verts.new(b - side * r1), bm.verts.new(b + up * r1 * 0.7), bm.verts.new(b + side * r1)]
    for quad in ((0, 1, 4, 3), (1, 2, 5, 4)):
        f = bm.faces.new([v[i] for i in quad])
        f.material_index = mat
        f.smooth = True


def finish(bm, name):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # every face should look up at the camera
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    for i, c in enumerate(GREENS):
        mesh.materials.append(bpy.data.materials["green%d" % i])
    mesh.materials.append(bpy.data.materials["stalk"])
    mesh.materials.append(bpy.data.materials["twig"])
    return ob


STALK, TWIG = len(GREENS), len(GREENS) + 1


def frond(x0):
    """A date palm's frond lying along +x from x0, 1 m long (the game scales it)."""
    bm = bmesh.new()
    up = Vector((0, 0, 1))
    stick(bm, Vector((x0, 0, 0.004)), Vector((x0 + 0.99, 0, 0.004)), 0.007, 0.002, STALK)
    n = 78
    for side in (-1, 1):
        for i in range(n):
            t = i / (n - 1)
            x = 0.085 + 0.84 * t
            reach = 0.118 * (0.5 + 0.5 * math.sin(min(1.0, t * 1.2) * math.pi * 0.86)) * (1.0 - 0.3 * t * t)
            ang = math.radians(rnd(36, 54) - 14 * t)
            length = min(reach / math.sin(ang), 0.2) * rnd(0.86, 1.0) * (1.0 - 0.45 * t ** 6)
            d = Vector((math.cos(ang), side * math.sin(ang), rnd(-0.12, 0.2))).normalized()
            leaf(bm, Vector((x0 + x, side * 0.004, 0.006 + rnd(0, 0.004))), d, up, length, 0.0052 * (1.0 - 0.4 * t), int(rnd(0, len(GREENS) - 0.01)),
                 crease=0.5, droop=rnd(0.0, 0.25), points=4)
    return finish(bm, "frond")


def fan(x0):
    """A fan palm's leaf: its stalk comes in at (x0, 0), the fan opens upwards (+y), radius 1."""
    bm = bmesh.new()
    up = Vector((0, 0, 1))
    hub = Vector((x0, 0.04, 0.0))
    stick(bm, Vector((x0, -0.02, 0.004)), hub, 0.022, 0.03, STALK)
    n = 44
    for i in range(n):
        a = math.radians(2 + 176 * (i + 0.5) / n)
        d = Vector((math.cos(a), math.sin(a), 0.0))
        length = rnd(0.72, 0.82) * (0.9 + 0.1 * math.sin(a))
        mat = int(rnd(0, len(GREENS) - 0.01))
        # a pleated segment, joined to its neighbours for its first two thirds
        leaf(bm, hub + d * 0.02 + up * (0.004 if i % 2 else 0.012), d, up, length, 0.036, mat, crease=0.6 if i % 2 else -0.4, droop=rnd(0.02, 0.1), points=5)
        tip = hub + d * length
        # the split, hanging thread of each tip
        stick(bm, tip - d * 0.05, tip + d * rnd(0.02, 0.06) + Vector((0, -rnd(0.0, 0.05), 0)), 0.004, 0.001, mat)
    return finish(bm, "fan")


def spray(x0):
    """A round spray of broad leaves on twigs, radius about 0.95, centred on (x0, 0)."""
    bm = bmesh.new()
    up = Vector((0, 0, 1))
    c = Vector((x0, 0, 0))
    for k in range(11):
        a = rnd(0, math.tau)
        end = c + Vector((math.cos(a), math.sin(a), 0)) * rnd(0.45, 0.85)
        stick(bm, c + Vector((0, 0, -0.05)), end + Vector((0, 0, -0.05)), 0.008, 0.003, TWIG)
    for k in range(760):
        r = 0.93 * math.sqrt(rnd()) * rnd(0.75, 1.0)
        a = rnd(0, math.tau)
        base = c + Vector((math.cos(a) * r, math.sin(a) * r * 0.95, rnd(-0.04, 0.1)))
        yaw = a + rnd(-1.3, 1.3)
        d = Vector((math.cos(yaw), math.sin(yaw), rnd(-0.35, 0.3))).normalized()
        tilt = Matrix.Rotation(rnd(-0.6, 0.6), 3, d)
        # lighter leaves towards the top of the picture (the outside of the crown)
        shade = (base.y - c.y) * 0.5 + 0.5
        mat = min(len(GREENS) - 1, max(0, int(shade * 3.2 + rnd(0, 2.6))))
        leaf(bm, base, d, tilt @ up, rnd(0.1, 0.16), rnd(0.03, 0.046), mat, crease=0.3, droop=rnd(0.0, 0.3), points=4)
    return finish(bm, "spray")


def override(kind):
    m = bpy.data.materials.new("_" + kind)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    if kind == "normal":
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mul = nt.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY_ADD"
        mul.inputs[1].default_value = (0.5, 0.5, 0.5)
        mul.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(geo.outputs["Normal"], mul.inputs[0])
        nt.links.new(mul.outputs[0], em.inputs["Color"])
    else:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 16
        ao.inputs["Distance"].default_value = 0.08
        nt.links.new(ao.outputs["AO"], em.inputs["Color"])
    return m


def load(path):
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)
    return a


def save(a, name, srgb=True):
    h, w = a.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    img.alpha_mode = "STRAIGHT"
    img.pixels = np.clip(a[::-1], 0.0, 1.0).ravel().tolist()
    img.filepath_raw = os.path.join(OUT, name + ".png")
    img.file_format = "PNG"
    img.save()
    print("wrote", img.filepath_raw)


def bleed(rgb, alpha, rounds=24):
    """Spreads the leaves' colour into the empty pixels around them, so the
    smaller copies of the picture do not get dark edges."""
    rgb = rgb.copy()
    have = alpha > 0.5
    for _ in range(rounds):
        total = np.zeros_like(rgb)
        count = np.zeros(alpha.shape, np.float32)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                shifted = np.roll(np.roll(rgb * have[..., None], dy, 0), dx, 1)
                total += shifted
                count += np.roll(np.roll(have.astype(np.float32), dy, 0), dx, 1)
        fill = (~have) & (count > 0)
        rgb[fill] = total[fill] / count[fill][:, None]
        have = have | fill
    return rgb


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.cycles.max_bounces = 0
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Raw"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("w")
    sc.world = world
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    sc.collection.objects.link(cam)   # looks straight down: x to the right, y up the picture
    sc.camera = cam
    for i, c in enumerate(GREENS):
        material("green%d" % i, c)
    material("stalk", (0.5, 0.46, 0.26))
    material("twig", (0.26, 0.18, 0.1))
    # name, builder, where its picture is centred, metres across, pixels
    cards = [("palm_frond", frond, (0.5, 0.0), (1.0, 0.25), (1024, 256)), ("palm_fan", fan, (0.0, 0.5), (2.0, 1.0), (512, 256)),
             ("foliage", spray, (0.0, 0.0), (2.0, 2.0), (512, 512))]
    for k, (name, build, centre, size, px) in enumerate(cards):
        x0 = k * 10.0
        _seed[0] = 11 + k * 7
        build(x0)
        cam.location = (x0 + centre[0], centre[1], 5.0)
        cam.data.ortho_scale = max(size)
        sc.render.resolution_x = px[0] * 2
        sc.render.resolution_y = px[1] * 2
        shots = {}
        for pass_name in ("albedo", "normal", "ao"):
            sc.view_layers[0].material_override = None if pass_name == "albedo" else override(pass_name)
            sc.cycles.samples = 48 if pass_name == "ao" else 24
            sc.render.filepath = os.path.join(TMP, "%s_%s.png" % (name, pass_name))
            bpy.ops.render.render(write_still=True)
            a = load(sc.render.filepath)
            shots[pass_name] = a.reshape(px[1], 2, px[0], 2, 4).mean(axis=(1, 3))
        alpha = shots["albedo"][:, :, 3]
        solid = np.maximum(alpha, 1e-4)[..., None]
        color = shots["albedo"][:, :, :3] / solid          # un-premultiply
        shade = shots["ao"][:, :, :3] / solid
        color = color * (0.5 + 0.5 * shade)
        normal = shots["normal"][:, :, :3] / solid
        color = bleed(color, alpha)
        normal = bleed(normal, alpha, 8)
        normal[alpha < 0.02] = (0.5, 0.5, 1.0)
        save(np.dstack([color, np.clip(alpha * 1.25, 0, 1)]), name)
        save(np.dstack([normal, np.ones_like(alpha)]), name + "_nor", srgb=False)


if __name__ == "__main__":
    main()
