# The people of De9De9 City, modelled and animated in Blender from nothing:
# three bodies (a man, a woman, an older stockier man), the clothes seen in
# the streets of Algiers and Oran (tracksuits with side stripes, polos and
# jeans, jackets, shirts, djellabas, long dresses and coats with a hijab),
# a few things to carry, one skeleton and its animations (walk, walk_fast,
# idle, talk, phone). Writes city/assets/models/people.glb.
#
#   blender -b -noaudio -P city/tools/blender/people.py     # build and export
#   blender -b -noaudio -P city/tools/blender/people.py -- look OUT [what] [names] [day|dusk]
# The second renders pictures to look at (Cycles, a few samples) instead of
# exporting: what = turn (each person from five sides, and the head from
# close), walk, walk_fast, idle, talk, phone (six moments of an animation
# from the side and from three quarters), things (caps, bags), crowd;
# names = man_polo,woman_dress,... (all if left out).
# After exporting, import the project once (godot --headless --import).
#
# The game plays the walks by the distance walked (people.gd: STRIDE must
# say the same strides as WALK and WALK_FAST here), so feet do not slide.
#
# How a person is made: rings of points (cross-sections of the body in its
# clothes) are joined into one skin from the feet to the top of the head;
# the arms grow out of holes left in the sides of the chest, the legs out of
# the two loops under the pelvis. Every face belongs to a region (skin, top,
# bottom, shoes, head cover, hair, trim...): the region is written in the
# UV (u), with a soft shade (v: creases and hollows are darker), and the
# game colours each region per person (scripts/actors/people.gd), so a
# person is one mesh and one material whatever they wear.
import bpy
import bmesh
import os
import sys
from math import sin, cos, pi, radians, degrees, sqrt, atan2, acos
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models"))

# Regions: what the game colours.
SKIN, TOP, BOTTOM, SHOES, COVER, HAIR, TRIM, DETAIL, BEARD, CROWN, DARK, LIGHT, EYES = range(13)
REGIONS = 16  # slots along u

NT = 12  # points round the trunk and the head
# Where the 12 columns stand round the trunk (0 = the left side, 90 = the
# back, 270 = the front) and round the head (close together at the nose).
TA = [radians(a) for a in (0, 27, 60, 90, 120, 153, 180, 207, 240, 270, 300, 333)]
HA = [radians(a) for a in (-24, 10, 50, 90, 130, 170, 204, 234, 259, 270, 281, 306)]
# Round an arm or a leg (0 = its outer side, 90 = behind): the first two
# points frame the side stripe.
LIMB = [radians(a) for a in (-16, 16, 62, 110, 157.5, 202.5, 250, 298)]
PLAIN = [radians(a) for a in (0, 45, 90, 135, 180, 225, 270, 315)]

# The skeleton (rest pose: standing, arms a little away from the body).
ARM_OUT = radians(16)
ARM_D = Vector((sin(ARM_OUT), 0, -cos(ARM_OUT)))   # down the left arm
ARM_U = Vector((cos(ARM_OUT), 0, sin(ARM_OUT)))    # out of the left arm
SHOULDER = Vector((0.172, 0.0, 1.41))
UPPER, FORE, HAND = 0.29, 0.255, 0.10
HIP = Vector((0.09, 0.0, 0.92))
KNEE = Vector((0.09, 0.0, 0.49))
ANKLE = Vector((0.09, 0.0, 0.09))
THIGH, SHIN = 0.43, 0.40


def lerp(a, b, t):
    return a + (b - a) * t


def clamp(x, lo=0.0, hi=1.0):
    return max(lo, min(hi, x))


def smooth(t):
    t = clamp(t)
    return t * t * (3 - 2 * t)


def mixw(a, b, t):
    out = {}
    for k, v in a.items():
        out[k] = out.get(k, 0.0) + v * (1 - t)
    for k, v in b.items():
        out[k] = out.get(k, 0.0) + v * t
    return out


# ---------------------------------------------------------------- the skin
class Shell:
    """Points (with the bones that move them and a shade), and faces (with
    their region)."""

    def __init__(self):
        self.pos = []
        self.wts = []
        self.shade = []
        self.faces = []
        self.regs = []
        self.fixed = set()   # faces whose winding is given, not worked out

    def add(self, p, w, shade=1.0):
        self.pos.append(Vector(p))
        self.wts.append(dict(w))
        self.shade.append(shade)
        return len(self.pos) - 1

    def ring(self, pts, w, shade=1.0):
        return [self.add(p, w[i] if isinstance(w, list) else w, shade) for i, p in enumerate(pts)]

    def face(self, idx, reg, fixed=False):
        out = []
        for i in idx:
            if not out or out[-1] != i:
                out.append(i)
        if len(out) > 1 and out[0] == out[-1]:
            out.pop()
        if len(out) < 3:
            return
        if fixed:
            self.fixed.add(len(self.faces))
        self.faces.append(tuple(out))
        self.regs.append(reg)

    def band(self, a, b, reg, skip=()):
        n = len(a)
        for i in range(n):
            if i in skip:
                continue
            j = (i + 1) % n
            r = reg(i) if callable(reg) else reg
            if isinstance(r, tuple):
                # cut across, each half its own region: an edge that slants
                if r[2]:
                    self.face([a[i], a[j], b[i]], r[0])
                    self.face([a[j], b[j], b[i]], r[1])
                else:
                    self.face([a[i], a[j], b[j]], r[0])
                    self.face([a[i], b[j], b[i]], r[1])
            else:
                self.face([a[i], a[j], b[j], b[i]], r)

    def fan(self, ring, p, w, reg, shade=1.0):
        c = self.add(p, w, shade)
        n = len(ring)
        for i in range(n):
            self.face([ring[i], ring[(i + 1) % n], c], reg(i) if callable(reg) else reg)
        return c

    def cap(self, ring, reg):
        self.face(list(ring), reg)

    def tris(self):
        return sum(len(f) - 2 for f in self.faces)


def section(z, a, bf, bb, cy, n, tilt=0.0, mix=0.0, bump=None):
    """A ring round the trunk or the head: half as wide as a, bf deep in
    front of cy and bb behind it, squarer as n grows; tilt lifts its back."""
    pts = []
    for i in range(NT):
        t = lerp(TA[i], HA[i], mix)
        c, s = cos(t), sin(t)
        b = bb if s > 0 else bf
        r = (abs(c / a) ** n + abs(s / b) ** n) ** (-1.0 / n)
        if bump:
            r += bump[i]
        pts.append(Vector((r * c, cy + r * s, z + tilt * r * s)))
    return pts


# ---------------------------------------------------------------- bodies
# Each level of the trunk: height, half width, depth in front, depth behind,
# where its middle is (y), how square it is.
MAN = {
    "name": "man",
    "trunk": {
        "crotch": (0.835, 0.170, 0.096, 0.116, 0.004, 2.3),
        "hip": (0.890, 0.174, 0.102, 0.120, 0.004, 2.3),
        "loin": (0.960, 0.162, 0.102, 0.108, 0.002, 2.3),
        "waist": (1.045, 0.146, 0.098, 0.092, 0.000, 2.3),
        "ribs": (1.135, 0.150, 0.103, 0.097, 0.000, 2.4),
        "chest": (1.235, 0.160, 0.112, 0.103, 0.000, 2.4),
        "pit": (1.315, 0.158, 0.106, 0.106, 0.002, 2.4),
        "sh_b": (1.385, 0.170, 0.094, 0.102, 0.006, 2.3),
        "sh_c": (1.445, 0.193, 0.074, 0.090, 0.010, 2.2),
        "trap": (1.480, 0.108, 0.058, 0.078, 0.012, 2.1),
        "nk": (1.494, 0.080, 0.054, 0.068, 0.012, 2.0),
    },
    "neck": 1.0, "arm": 1.06, "arm_in": 0.0, "leg": 1.04, "calf": 1.04, "hand": 1.08, "foot": 1.0,
    "jaw": 1.0, "cheek": 1.0, "face": 1.0,
}
WOMAN = {
    "name": "woman",
    "trunk": {
        "crotch": (0.835, 0.176, 0.096, 0.120, 0.004, 2.2),
        "hip": (0.890, 0.182, 0.100, 0.126, 0.004, 2.2),
        "loin": (0.960, 0.160, 0.096, 0.108, 0.002, 2.2),
        "waist": (1.050, 0.126, 0.090, 0.086, 0.000, 2.2),
        "ribs": (1.135, 0.134, 0.100, 0.092, 0.000, 2.3),
        "chest": (1.240, 0.148, 0.126, 0.098, 0.000, 2.3),
        "pit": (1.315, 0.146, 0.104, 0.100, 0.002, 2.3),
        "sh_b": (1.385, 0.158, 0.088, 0.096, 0.006, 2.3),
        "sh_c": (1.442, 0.180, 0.068, 0.084, 0.010, 2.2),
        "trap": (1.478, 0.096, 0.052, 0.070, 0.012, 2.1),
        "nk": (1.493, 0.070, 0.048, 0.062, 0.012, 2.0),
    },
    "neck": 0.88, "arm": 0.86, "arm_in": 0.012, "leg": 0.98, "calf": 0.9, "hand": 0.9, "foot": 0.9,
    "jaw": 0.9, "cheek": 0.97, "face": 0.96,
}
ELDER = {
    "name": "elder",
    "trunk": {
        "crotch": (0.835, 0.180, 0.104, 0.120, 0.004, 2.3),
        "hip": (0.890, 0.188, 0.118, 0.126, 0.004, 2.3),
        "loin": (0.960, 0.188, 0.140, 0.114, 0.002, 2.3),
        "waist": (1.045, 0.186, 0.156, 0.106, 0.000, 2.3),
        "ribs": (1.135, 0.180, 0.146, 0.104, 0.000, 2.4),
        "chest": (1.235, 0.176, 0.126, 0.110, 0.000, 2.4),
        "pit": (1.315, 0.170, 0.112, 0.112, 0.002, 2.4),
        "sh_b": (1.385, 0.180, 0.100, 0.108, 0.006, 2.3),
        "sh_c": (1.440, 0.198, 0.080, 0.096, 0.010, 2.2),
        "trap": (1.478, 0.116, 0.064, 0.084, 0.012, 2.1),
        "nk": (1.493, 0.088, 0.060, 0.074, 0.012, 2.0),
    },
    "neck": 1.14, "arm": 1.1, "arm_in": 0.0, "leg": 1.08, "calf": 1.05, "hand": 1.05, "foot": 1.0,
    "jaw": 1.12, "cheek": 1.06, "face": 1.0,
}
LEVELS = ["crotch", "hip", "loin", "waist", "ribs", "chest", "pit", "sh_b", "sh_c", "trap", "nk"]

# What people wear. ease: how far the cloth stands off the body; drape: how
# much a top hangs straight down from the chest instead of following the
# waist; hem: where the top ends.
OUTFITS = {
    "tracksuit": {"ease_top": 0.017, "drape": 0.75, "hem": 0.885, "flare": 0.006, "collar": "stand", "sleeve": "long",
                  "ease_sleeve": 0.012, "cuff": 0.036, "stripes": True, "ease_bottom": 0.017, "leg_cuff": 0.052},
    "polo": {"ease_top": 0.008, "drape": 0.4, "hem": 0.89, "flare": 0.004, "collar": "polo", "sleeve": "short",
             "ease_sleeve": 0.008, "ease_bottom": 0.009, "leg_cuff": 0.058},
    "jacket": {"ease_top": 0.022, "drape": 0.85, "hem": 0.865, "flare": 0.004, "collar": "lapel", "open_front": True,
               "sleeve": "long", "ease_sleeve": 0.014, "cuff": 0.04, "ease_bottom": 0.010, "leg_cuff": 0.06},
    "shirt": {"ease_top": 0.009, "drape": 0.45, "tucked": True, "collar": "shirt", "sleeve": "long",
              "ease_sleeve": 0.008, "cuff": 0.033, "ease_bottom": 0.014, "leg_cuff": 0.066},
    "djellaba": {"long": True, "ease_top": 0.024, "drape": 1.0, "hem": 0.115, "hem_size": (0.215, 0.150, 0.165),
                 "collar": "round", "placket": True, "sleeve": "long", "ease_sleeve": 0.022, "cuff": 0.062,
                 "legs": "stub", "ease_bottom": 0.012, "leg_cuff": 0.06},
    "dress": {"long": True, "ease_top": 0.016, "drape": 0.7, "hem": 0.075, "hem_size": (0.255, 0.185, 0.215),
              "collar": "hijab", "sleeve": "long", "ease_sleeve": 0.012, "cuff": 0.04, "legs": "stub",
              "ease_bottom": 0.01, "leg_cuff": 0.05},
    "coat": {"long": True, "ease_top": 0.024, "drape": 0.9, "hem": 0.44, "hem_size": (0.225, 0.155, 0.175),
             "collar": "hijab", "open_front": True, "sleeve": "long", "ease_sleeve": 0.014, "cuff": 0.04,
             "legs": "under", "ease_bottom": 0.012, "leg_cuff": 0.064},
    "tunic": {"long": True, "ease_top": 0.014, "drape": 0.8, "hem": 0.71, "hem_size": (0.205, 0.13, 0.155),
              "collar": "hijab", "sleeve": "long", "ease_sleeve": 0.01, "cuff": 0.035, "legs": "under",
              "ease_bottom": 0.008, "leg_cuff": 0.052},
}


def body_at(B, z):
    """The body at any height of the trunk: (a, bf, bb, cy, n)."""
    T = B["trunk"]
    if z <= T[LEVELS[0]][0]:
        return T[LEVELS[0]][1:]
    for i in range(len(LEVELS) - 1):
        lo, hi = T[LEVELS[i]], T[LEVELS[i + 1]]
        if z <= hi[0]:
            t = (z - lo[0]) / (hi[0] - lo[0])
            return tuple(lerp(p, q, t) for p, q in zip(lo[1:], hi[1:]))
    return T[LEVELS[-1]][1:]


def clothed(B, z, ease, drape=0.0, more=0.0):
    a, bf, bb, cy, n = body_at(B, z)
    chest = B["trunk"]["chest"]
    if drape > 0 and z < chest[0]:
        a = lerp(a, max(a, chest[1] * 0.985), drape)
        bf = lerp(bf, max(bf, chest[2] * 0.97), drape)
        bb = lerp(bb, max(bb, chest[3]), drape)
    e = ease + more
    return (a + e, bf + e, bb + e, cy, n)


def trunk_w(z):
    """Which bones move the trunk at a height."""
    if z < 0.98:
        return {"hips": 1.0}
    if z < 1.10:
        t = smooth((z - 0.98) / 0.12)
        return {"hips": 1 - t, "spine": t}
    if z < 1.16:
        return {"spine": 1.0}
    if z < 1.30:
        t = smooth((z - 1.16) / 0.14)
        return {"spine": 1 - t, "chest": t}
    return {"chest": 1.0}


def skirt_w(x, z):
    """A robe or a dress below the hips: the cloth hangs from the pelvis and
    is carried by the two legs, softly, so it never tears between them."""
    side = smooth((x + 0.075) / 0.15)                 # 1 on the left
    carried = 0.72 * smooth((0.93 - z) / 0.45)        # more towards the hem
    low = 0.45 * smooth((0.50 - z) / 0.30)            # below the knee, some shin
    w = {"hips": 1.0 - carried}
    for s, k in (("L", side), ("R", 1.0 - side)):
        if k > 0.001:
            w["thigh_" + s] = carried * k * (1.0 - low)
            w["shin_" + s] = carried * k * low
    return w


# ---------------------------------------------------------------- the trunk
def build_trunk(m, B, O):
    """From the pelvis (or the hem of a long robe) to the base of the neck.
    Returns the rings the limbs and the head grow from."""
    et, eb = O["ease_top"], O.get("ease_bottom", 0.01)
    drape = O.get("drape", 0.3)
    hijab = O.get("collar") == "hijab"
    open_front = O.get("open_front", False)
    T = B["trunk"]

    def top_ring(z, more=0.0, shade=1.0, skirt=False):
        dims = clothed(B, z, et, drape, more)
        bump = [0.0] * NT
        if open_front:
            bump[9] = -0.014   # the shirt between the two fronts of a jacket
        pts = section(z, *dims, bump=bump)
        w = [skirt_w(p.x, p.z) if skirt else trunk_w(p.z) for p in pts]
        return m.ring(pts, w, shade)

    def top_reg(z, key=""):
        def plain(i):
            if open_front and i in (8, 9):
                return DETAIL
            if O.get("placket") and i in (8, 9) and z > 1.2:
                return TRIM
            return TOP

        def reg(i):
            if hijab:
                # the scarf lies on the shoulders and hangs to a point on the chest
                if key in ("sh_c", "trap", "nk"):
                    return COVER
                if key == "sh_b":
                    if i in (2, 3, 8, 9):
                        return COVER
                    if i in (1, 7):
                        return (TOP, COVER, 1)
                    if i in (4, 10):
                        return (TOP, COVER, 0)
                if key == "pit" and i in (8, 9):
                    return (plain(i), COVER, 1 if i == 8 else 0)
            return plain(i)
        return reg

    out = {}
    rings = []   # (ring, height) of the top, bottom to top
    if O.get("long"):
        # a long robe: a tube from its hem up, closed underneath
        zh = O["hem"]
        ha, hf, hb = O["hem_size"]
        hip = clothed(B, 0.89, et, drape)
        zs = [zh] + [z for z in (0.30, 0.50, 0.70) if z > zh + 0.09] + [0.89]
        prev = None
        for z in zs:
            t = smooth((z - zh) / (0.89 - zh)) if z < 0.89 else 1.0
            t = lerp((z - zh) / (0.89 - zh), t, 0.5)
            dims = (lerp(ha, hip[0], t), lerp(hf, hip[1], t), lerp(hb, hip[2], t), lerp(0.012, hip[3], t), 2.2)
            bump = [0.0] * NT
            if open_front:
                bump[9] = -0.014
            pts = section(z, *dims, bump=bump)
            r = m.ring(pts, [skirt_w(p.x, p.z) for p in pts])
            if prev is None:
                # the dark inside of the hem
                inner = m.ring([Vector((p.x * 0.9, 0.012 + (p.y - 0.012) * 0.9, p.z + 0.012)) for p in pts],
                               [skirt_w(p.x, p.z) for p in pts], 0.5)
                m.band(inner, r, TOP)
                m.fan(inner, (0, 0.012, zh + 0.10), {"hips": 1.0}, TOP, 0.22)
            else:
                m.band(prev, r, top_reg(z))
            prev = r
        rings.append((prev, 0.89))
        out["P"] = None
    else:
        # trousers: the pelvis, its two loops for the legs, the hips
        a, bf, bb, cy, n = body_at(B, 0.835)
        pts = section(0.825, a + eb, bf + eb, bb + eb, cy, n)
        for i, p in enumerate(pts):
            p.z += 0.022 * abs(cos(TA[i])) ** 1.5
        w = []
        for i in range(NT):
            s = "L" if i in (0, 1, 2, 10, 11) else "R"
            if i in (3, 9):
                w.append({"hips": 1.0})
            elif i in (2, 4, 8, 10):
                w.append({"hips": 0.62, "thigh_" + s: 0.38})
            else:
                w.append({"hips": 0.55, "thigh_" + s: 0.45})
        P = m.ring(pts, w)
        out["P"] = P
        out["crotch"] = m.add((0, cy + 0.006, 0.800), {"hips": 1.0}, 0.8)
        if O.get("tucked"):
            # a shirt tucked into trousers with a belt
            prev = P
            for z, reg, more in ((0.89, BOTTOM, 0.0), (0.96, BOTTOM, 0.0), (0.992, BOTTOM, 0.004), (1.022, DETAIL, 0.004)):
                dims = clothed(B, z, eb, 0.0, more)
                pts = section(z, *dims)
                r = m.ring(pts, [trunk_w(p.z) for p in pts])
                m.band(prev, r, reg)
                prev = r
            r = top_ring(1.03)
            m.band(prev, r, TOP)
            rings.append((r, 1.03))
        else:
            zh = O["hem"]
            dims = clothed(B, zh + 0.012, eb)
            pts = section(zh + 0.012, *dims)
            hp = m.ring(pts, [trunk_w(p.z) for p in pts], 0.75)
            m.band(P, hp, BOTTOM)
            r = top_ring(zh, O.get("flare", 0.0))
            m.band(hp, r, top_reg(zh))
            rings.append((r, zh))
    # up the body
    for key in ("loin", "waist", "ribs", "chest", "pit", "sh_b", "sh_c", "trap", "nk"):
        z = T[key][0]
        if key in ("loin", "waist") and z < rings[-1][1] + 0.03:
            continue
        more = 0.0
        if hijab and key in ("sh_b", "sh_c", "trap", "nk"):
            more = {"sh_b": 0.006, "sh_c": 0.008, "trap": 0.012, "nk": 0.02}[key]
        r = top_ring(z, more)
        skip = ()
        if key in ("sh_b", "sh_c"):
            skip = (11, 0, 5, 6)   # the armholes
        m.band(rings[-1][0], r, top_reg((z + rings[-1][1]) / 2, key), skip)
        rings.append((r, z))
        out[key] = r
    return out


# ---------------------------------------------------------------- arms
def limb_ring(c, U, V, ru, rv, twist, side):
    pts = []
    for i in range(8):
        psi = lerp(PLAIN[i], LIMB[i], twist)
        p = c + U * (ru * cos(psi)) + V * (rv * sin(psi))
        pts.append(Vector((p.x * side, p.y, p.z)))
    return pts


def build_arm(m, T, B, O, side):
    """An arm out of the hole in the side of the chest, to the fingers."""
    s = "L" if side > 0 else "R"
    j = 0 if side > 0 else 6
    d = 1 if side > 0 else -1
    A, Bm, C = T["pit"], T["sh_b"], T["sh_c"]
    loop = [C[j], C[(j + d) % NT], Bm[(j + d) % NT], A[(j + d) % NT], A[j], A[(j - d) % NT], Bm[(j - d) % NT], C[(j - d) % NT]]
    up, fo, ha = "upper_" + s, "fore_" + s, "hand_" + s
    for k, i in enumerate(loop):
        share = 0.28 if k == 0 else (0.2 if k == 4 else 0.14)
        m.wts[i] = mixw(m.wts[i], {up: 1.0}, share)
    sleeve = O.get("sleeve", "long")
    es = O.get("ease_sleeve", 0.008)
    thick = B["arm"]
    V = Vector((0, 1, 0))
    origin = SHOULDER - Vector((B["arm_in"], 0, 0))
    stripes = O.get("stripes", False)

    def reg_sleeve(i):
        return TRIM if (stripes and i == 0) else TOP

    def at(sd, ru, rv, twist=1.0, lift=0.0, off=0.0):
        U = ARM_U * cos(lift) - ARM_D * sin(lift)
        return limb_ring(origin + ARM_D * sd + ARM_U * off, U, V, ru, rv, twist, side)

    # the shoulder: a ring leaning over the top of the arm
    e = es if sleeve != "none" else 0.0
    c = Vector((0.199, 0, 1.352)) - Vector((B["arm_in"], 0, 0))
    lift = radians(39)
    U = ARM_U * cos(lift) - ARM_D * sin(lift)
    pts = limb_ring(c, U, V, 0.056 * lerp(1, thick, 0.6) + e, 0.054 * lerp(1, thick, 0.6) + e, 0.5, side)
    w = [mixw({"chest": 1.0}, {up: 1.0}, 0.55 if i in (3, 4, 5) else 0.78) for i in range(8)]
    prev = m.ring(pts, w)
    m.band(loop, prev, reg_sleeve if sleeve != "none" else SKIN)
    # down the arm: distance from the shoulder, radius, which bones
    stations = [
        (0.135, 0.048, {up: 1.0}),
        (0.225, 0.042, {up: 0.85, fo: 0.15}),
        (0.290, 0.039, {up: 0.5, fo: 0.5}),
        (0.350, 0.043, {up: 0.15, fo: 0.85}),
    ]
    end = 0.185 if sleeve == "short" else 0.525
    cuff = O.get("cuff", 0.036)
    covered = sleeve != "none"
    for sd, r, w in stations:
        r *= thick
        if covered and sd > end:
            # the end of a short sleeve, then the bare arm
            rr = lerp(0.048, 0.042, (end - 0.135) / 0.09) * thick
            hem = m.ring(at(end, rr + es + 0.004, rr + es + 0.004), {up: 1.0})
            m.band(prev, hem, reg_sleeve)
            prev = m.ring(at(end - 0.004, rr, rr), {up: 1.0}, 0.7)
            m.band(hem, prev, TOP)
            covered = False
        if covered:
            rs = r + es
            if sleeve == "long":
                # a wide sleeve keeps its width down to the cuff
                rs = max(rs, lerp(0.048 * thick + es, cuff, smooth((sd - 0.135) / 0.39)))
            ring = m.ring(at(sd, rs, rs), w)
            m.band(prev, ring, reg_sleeve)
        else:
            ring = m.ring(at(sd, r, r), w)
            m.band(prev, ring, SKIN)
        prev = ring
    if covered:
        ring = m.ring(at(end, cuff, cuff), {fo: 1.0})
        m.band(prev, ring, reg_sleeve)
        prev = ring
        ring = m.ring(at(end + 0.002, 0.027 * thick, 0.030 * thick), {fo: 0.8, ha: 0.2}, 0.6)
        m.band(prev, ring, TOP)
        prev = ring
    hs = B["hand"]
    # the wrist and a mitten of a hand, its fingers curled a little
    for sd, ru, rv, off, w, shade in (
            (0.545, 0.024, 0.029, 0.0, {fo: 0.5, ha: 0.5}, 1.0),
            (0.580, 0.017, 0.040, -0.002, {ha: 1.0}, 1.0),
            (0.645, 0.015, 0.043, -0.004, {ha: 1.0}, 1.0),
            (0.700, 0.013, 0.039, -0.016, {ha: 1.0}, 0.92),
            (0.735, 0.009, 0.028, -0.034, {ha: 1.0}, 0.85)):
        sd = 0.545 + (sd - 0.545) * hs
        ring = m.ring(at(sd, ru * hs, rv * hs, off=off * hs), w, shade)
        m.band(prev, ring, SKIN)
        prev = ring
    m.cap(prev, SKIN)
    # the thumb
    base = None
    for sd, off, fwd, r in ((0.578, -0.004, -0.030, 0.0125), (0.625, -0.012, -0.050, 0.0115), (0.668, -0.02, -0.058, 0.008)):
        sd = 0.545 + (sd - 0.545) * hs
        c = origin + ARM_D * sd + ARM_U * (off * hs) + V * (fwd * hs)
        pts = []
        for k in range(4):
            a = radians(45 + 90 * k)
            p = c + ARM_U * (r * hs * cos(a)) + V * (r * hs * sin(a))
            pts.append(Vector((p.x * side, p.y, p.z)))
        ring = m.ring(pts, {ha: 1.0})
        if base is None:
            m.cap(ring, SKIN)
        else:
            m.band(base, ring, SKIN)
        base = ring
    m.cap(base, SKIN)


# ---------------------------------------------------------------- legs
LEG = [  # height, middle x, radius across, radius front to back, middle y
    (0.755, 0.098, 0.080, 0.088, 0.004),
    (0.640, 0.094, 0.070, 0.076, 0.002),
    (0.545, 0.091, 0.057, 0.060, 0.000),
    (0.490, 0.090, 0.053, 0.056, -0.004),
    (0.435, 0.090, 0.049, 0.052, 0.000),
    (0.330, 0.090, 0.050, 0.054, 0.010),
    (0.100, 0.090, 0.034, 0.036, 0.004),
]


def build_leg(m, T, B, O, side, start=0):
    """A trouser leg from the loop under the pelvis (or from inside a robe)
    down to its cuff."""
    s = "L" if side > 0 else "R"
    th, sh = "thigh_" + s, "shin_" + s
    eb = O.get("ease_bottom", 0.01)
    cuff = O.get("leg_cuff", 0.058)
    stripes = O.get("stripes", False)
    X, Y = Vector((1, 0, 0)), Vector((0, 1, 0))

    def reg(i):
        return TRIM if (stripes and i == 0) else BOTTOM

    prev = None
    if T.get("P") is not None:
        P = T["P"]
        if side > 0:
            prev = [P[0], P[1], P[2], P[3], T["crotch"], P[9], P[10], P[11]]
        else:
            prev = [P[6], P[5], P[4], P[3], T["crotch"], P[9], P[8], P[7]]
    knee_r = LEG[3][2] * B["leg"] + eb + 0.004
    for k, (z, cx, rx, ry, cy) in enumerate(LEG):
        if k < start:
            continue
        thick = B["leg"] if z > 0.45 else B["calf"]
        rx, ry = rx * thick + eb, ry * thick + eb
        if z < 0.49:
            wide = lerp(cuff, knee_r, (z - 0.10) / 0.39)
            rx, ry = max(rx, wide), max(ry, wide)
        if k == 0:
            w = [mixw({th: 1.0}, {"hips": 1.0}, 0.28 if i in (3, 4, 5) else 0.1) for i in range(8)]
        elif z > 0.6:
            w = {th: 1.0}
        elif z > 0.5:
            w = {th: 0.85, sh: 0.15}
        elif z > 0.46:
            w = {th: 0.5, sh: 0.5}
        elif z > 0.4:
            w = {th: 0.15, sh: 0.85}
        else:
            w = {sh: 1.0}
        twist = 0.5 if (k == 0 and prev is not None) else 1.0
        ring = m.ring(limb_ring(Vector((cx, cy, z)), X, Y, rx, ry, twist, side), w)
        if prev is None:
            m.fan(ring, (cx * side, cy, z + 0.02), w if isinstance(w, dict) else w[0], BOTTOM)
        else:
            m.band(prev, ring, reg)
        prev = ring
    # the cuff, closed underneath
    z, cx = LEG[-1][0], LEG[-1][1]
    inner = m.ring(limb_ring(Vector((cx, 0.004, z + 0.006)), X, Y, cuff * 0.8, cuff * 0.8, 1.0, side), {sh: 1.0}, 0.45)
    m.band(prev, inner, BOTTOM)
    m.fan(inner, (cx * side, 0.004, z + 0.03), {sh: 1.0}, BOTTOM, 0.3)


def build_shoe(m, B, side):
    s = "L" if side > 0 else "R"
    f = B["foot"]
    prev = None
    first = None
    # along the foot from the heel to the toes: y, half width, height, lift
    for y, w, h, z0 in ((0.070, 0.030, 0.085, 0.004), (0.030, 0.046, 0.132, 0.0), (-0.075, 0.053, 0.100, 0.0),
                        (-0.165, 0.052, 0.058, 0.002), (-0.216, 0.032, 0.036, 0.008)):
        y *= f
        w *= f
        pts = [(-w, y, z0), (w, y, z0), (w, y, z0 + h * 0.5), (w * 0.6, y, z0 + h), (-w * 0.6, y, z0 + h), (-w, y, z0 + h * 0.5)]
        ring = m.ring([Vector(((ANKLE.x + p[0]) * side, p[1], p[2])) for p in pts], {"foot_" + s: 1.0})
        if prev is None:
            first = ring
        else:
            m.band(prev, ring, lambda i: LIGHT if i == 0 else SHOES)
        prev = ring
    m.cap(first, SHOES)
    m.cap(prev, SHOES)


# ---------------------------------------------------------------- the head
def fb(c=0.0, n1=0.0, n2=0.0, n3=0.0, side=0.0, back=0.0):
    """Pushes the points of a ring of the head in or out: the middle of the
    face, then 11, 36, 66 and 100 degrees round from it, then the back."""
    b = [0.0] * NT
    b[9] = c
    b[8] = b[10] = n1
    b[7] = b[11] = n2
    b[6] = b[0] = n3
    b[5] = b[1] = side
    b[4] = b[2] = b[3] = back
    return b


# How far round from the nose the middle of each face of a ring of the head is.
ROUND = [83, 120, 160, 160, 120, 83, 51, 23.5, 5.5, 5.5, 23.5, 51]


def head_specs(B):
    """The rings of the neck and the head, bottom to top: front height, back
    height, half width, depth in front, depth behind, middle, how far the
    columns have turned to the head's, squareness; and what the face adds."""
    nk = B["neck"]
    jw, ck = B["jaw"], B["cheek"]
    N1 = (1.4916, 1.516, 0.063 * nk, 0.052 * nk, 0.060 * nk, 0.012, 0.25, 2.0)
    N2 = (1.505, 1.552, 0.056 * nk, 0.048 * nk, 0.060 * nk, 0.012, 0.6, 2.0)
    rings = [
        ("jaw", (1.518, 1.578, 0.062 * jw, 0.087, 0.070, 0.002, 1.0, 2.4), fb(0.004, 0.004, 0.0, 0.001)),
        ("mouth", (1.553, 1.598, 0.070 * lerp(1, jw, 0.6), 0.091, 0.086, -0.003, 1.0, 2.15), fb(0.008, 0.005, -0.002)),
        ("nose", (1.583, 1.622, 0.073 * ck, 0.090, 0.096, -0.004, 1.0, 2.1), fb(0.024, 0.007, 0.003, 0.003)),
        ("lid", (1.607, 1.642, 0.0750 * ck, 0.089, 0.099, -0.004, 1.0, 2.1), fb(0.010, -0.004, -0.005, 0.0)),
        ("eyes", (1.619, 1.652, 0.0758 * ck, 0.089, 0.100, -0.004, 1.0, 2.1), fb(0.008, -0.004, -0.005, 0.0)),
        ("brow", (1.638, 1.675, 0.077, 0.094, 0.102, -0.004, 1.0, 2.15), fb(0.004, 0.006, 0.006, 0.001)),
        ("hairline", (1.692, 1.705, 0.076, 0.092, 0.100, -0.002, 1.0, 2.15), fb()),
        ("upper", (1.728, 1.732, 0.062, 0.071, 0.081, 0.004, 1.0, 2.1), fb()),
        ("crown", (1.746, 1.747, 0.033, 0.036, 0.046, 0.008, 1.0, 2.0), fb()),
    ]
    return N1, N2, rings


def head_ring(spec, bump=None, more=0.0):
    fz, bz, a, bf, bb, cy, mix, n = spec
    tilt = (bz - fz) / (bf + bb)
    return section(fz + tilt * bf, a + more, bf + more, bb + more, cy, n, tilt=tilt, mix=mix, bump=bump)


def build_head(m, T, B, O, hair="short"):
    """The neck with its collar, the head with a simple face, hair or a hijab."""
    collar = O.get("collar", "crew")
    hijab = collar == "hijab"
    fc = B["face"]
    N1, N2, rings = head_specs(B)

    prev = T["nk"]
    # the collar
    w1 = {"chest": 0.45, "neck": 0.55}
    front = (8, 9)
    if collar in ("stand", "polo", "shirt", "lapel"):
        high = {"stand": 0.036, "polo": 0.026, "shirt": 0.03, "lapel": 0.028}[collar]
        out = {"stand": 0.011, "polo": 0.008, "shirt": 0.009, "lapel": 0.014}[collar]
        opened = collar != "stand"
        b0 = [0.0 if (opened and i == 9) else (out * 0.5 if (opened and i in (8, 10)) else out) for i in range(NT)]
        b1 = [0.0 if (opened and i == 9) else (out * 0.6 if (opened and i in (8, 10)) else out + 0.003) for i in range(NT)]
        base = m.ring(head_ring(N1, b0), w1)
        creg = TRIM if collar in ("polo", "stand") else TOP

        def reg(i):
            if opened and i in front:
                return DETAIL if collar == "lapel" else SKIN
            return TOP
        m.band(prev, base, reg)
        mid = tuple(lerp(p, q, high / 0.03 * 0.75) for p, q in zip(N1, N2))
        topr = m.ring(head_ring(mid, b1), {"chest": 0.4, "neck": 0.6})
        m.band(base, topr, lambda i: (DETAIL if collar == "lapel" else SKIN) if (opened and i in front) else creg)
        skin = m.ring(head_ring(mid), {"chest": 0.3, "neck": 0.7}, 0.7)
        m.band(topr, skin, lambda i: SKIN if (opened and i in front) else creg)
        prev = skin
    else:
        more = 0.024 if hijab else 0.0
        base = m.ring(head_ring(N1, None, more), w1)
        m.band(prev, base, COVER if hijab else SKIN)
        prev = base
    more = 0.024 if hijab else 0.0
    r = m.ring(head_ring(N2, None, more), {"neck": 0.6, "head": 0.4})
    m.band(prev, r, COVER if hijab else SKIN)
    prev = r
    names = ["under", "chin", "cheek", "nose", "lids", "eye", "forehead", "skull1", "skull2"]

    def region(band, i):
        q = ROUND[i]
        if hijab:
            face = {"chin": 30, "cheek": 60, "nose": 60, "lids": 60, "eye": 60, "forehead": 30}.get(band, 0)
            if band == "lids" and i in (7, 10):
                return EYES
            if band == "chin" and i in (6, 11):
                return (COVER, SKIN, 1 if i == 6 else 0)   # the scarf rounds the face
            if band == "forehead" and i in (6, 11):
                return (SKIN, COVER, 0 if i == 6 else 1)
            return SKIN if q < face else COVER
        if band in ("skull1", "skull2", "top"):
            return CROWN if (band != "skull1" or q < 100) else HAIR
        if band == "forehead":
            return HAIR if q > 60 else SKIN
        if band == "lids" and i in (7, 10):
            return EYES
        if band in ("eye", "nose", "lids"):
            return HAIR if q > 100 else SKIN
        if band == "cheek":
            return HAIR if q > 130 else (BEARD if q < 100 else SKIN)
        if band in ("chin", "under"):
            return BEARD if q < 100 else SKIN
        return SKIN

    for k, (name, spec, bump) in enumerate(rings):
        bump = [b * fc for b in bump]
        if hijab:
            # the scarf stands off the head, and frames the face
            edge = {"jaw": 36, "mouth": 66, "nose": 66, "lid": 66, "eyes": 66, "brow": 66, "hairline": 36}.get(name, 0)
            beta = [66, 100, 140, 180, 140, 100, 66, 36, 11, 0, 11, 36]
            for i in range(NT):
                if beta[i] > edge:
                    bump[i] += 0.016
                elif beta[i] == edge:
                    bump[i] += 0.009
                elif name in ("hairline", "upper", "crown"):
                    bump[i] += 0.012
        else:
            h = {"hairline": fb(0.005, 0.006, 0.009, 0.012, 0.013, 0.013), "upper": [0.014] * NT, "crown": [0.014] * NT,
                 "brow": fb(0, 0, 0, 0.003, 0.009, 0.012), "eyes": fb(0, 0, 0, 0, 0.006, 0.010),
                 "lid": fb(0, 0, 0, 0, 0.004, 0.009), "nose": fb(0, 0, 0, 0, 0.0, 0.007)}.get(name)
            if h:
                bump = [p + q for p, q in zip(bump, h)]
        r = m.ring(head_ring(spec, bump), {"head": 1.0})
        if name == "brow":
            for i in (7, 8, 10, 11):
                m.shade[r[i]] = 0.5   # eyebrows, hinted
        if name == "mouth":
            for i in (8, 9, 10):
                m.shade[r[i]] = 0.6
        if name == "lid":
            for i in (7, 11):
                m.pos[r[i]].z += 0.003   # the outer corners of the eyes close
        m.band(prev, r, lambda i, band=names[k]: region(band, i))
        prev = r
        T[name] = r
    m.fan(prev, (0, 0.008, 1.752 + (0.018 if hijab else 0.013)), {"head": 1.0}, lambda i: region("top", i))
    if not hijab:
        # ears: a small fin on each side
        for side in (1, -1):
            pts = [(0.0745, 0.014, 1.640), (0.089, 0.034, 1.626), (0.0755, 0.020, 1.585), (0.073, 0.004, 1.612)]
            idx = [m.add((p[0] * side * B["cheek"], p[1], p[2]), {"head": 1.0}) for p in pts]
            m.face([idx[0], idx[1], idx[2]], SKIN)
            m.face([idx[0], idx[2], idx[3]], SKIN)
            m.face([idx[0], idx[3], idx[1]], SKIN)
            m.face([idx[1], idx[3], idx[2]], SKIN)


def build_person(B, O, hair="short"):
    m = Shell()
    T = build_trunk(m, B, O)
    for side in (1, -1):
        build_arm(m, T, B, O, side)
        legs = O.get("legs", "full")
        if legs == "full":
            build_leg(m, T, B, O, side)
        elif legs == "under":
            build_leg(m, T, B, O, side, 1 if O["hem"] < 0.6 else 0)
        else:
            build_leg(m, T, B, O, side, 5)
        build_shoe(m, B, side)
    build_head(m, T, B, O, hair)
    return m


# ---------------------------------------------------------------- things to wear and carry
def orient(m, start, ok):
    """Turns the faces added since `start` so that ok(middle, normal) holds
    (for open pieces, whose facing cannot be worked out from a volume)."""
    for k in range(start, len(m.faces)):
        f = m.faces[k]
        pts = [m.pos[i] for i in f]
        mid = sum(pts, Vector()) / len(pts)
        n = Vector()
        for t in range(1, len(pts) - 1):
            n += (pts[t] - pts[0]).cross(pts[t + 1] - pts[0])
        if not ok(mid, n):
            m.faces[k] = tuple(reversed(f))


def build_cap(kind):
    """A cap with a visor, or a kufi (the low round cap worn with a djellaba)."""
    m = Shell()
    w = {"head": 1.0}
    specs = {n: sp for n, sp, b in head_specs(MAN)[2]}
    if kind == "cap":
        low = tuple(lerp(p, q, 0.58) for p, q in zip(specs["brow"], specs["hairline"]))
        rings = [m.ring(head_ring(low, None, 0.017), w), m.ring(head_ring(specs["upper"], None, 0.021), w),
                 m.ring(head_ring(specs["crown"], None, 0.023), w)]
        top = 1.778
    else:
        low = tuple(lerp(p, q, 0.9) for p, q in zip(specs["brow"], specs["hairline"]))
        wall = (1.738, 1.742, 0.066, 0.078, 0.088, 0.002, 1.0, 2.1)
        rings = [m.ring(head_ring(low, None, 0.017), w), m.ring(head_ring(wall, None, 0.014), w)]
        top = 1.772
    for a, b in zip(rings, rings[1:]):
        m.band(a, b, COVER)
    m.fan(rings[-1], (0, 0.006, top), w, COVER)
    orient(m, 0, lambda mid, n: n.dot(mid - Vector((0, 0, 1.66))) > 0)
    if kind == "cap":
        cols = (7, 8, 9, 10, 11)
        inner = [rings[0][i] for i in cols]
        outer = []
        for k, i in enumerate(cols):
            q = m.pos[rings[0][i]]
            reach = (0.030, 0.066, 0.078, 0.066, 0.030)[k]
            outer.append(m.add((q.x * 1.1, q.y - reach, q.z - 0.008 - reach * 0.16), w))
        start = len(m.faces)
        for k in range(4):
            m.face([inner[k], inner[k + 1], outer[k + 1], outer[k]], COVER)
        orient(m, start, lambda mid, n: n.z > 0)
        under_in = [m.add(m.pos[i] - Vector((0, 0, 0.004)), w, 0.55) for i in inner]
        under_out = [m.add(m.pos[i] - Vector((0, 0, 0.004)), w, 0.55) for i in outer]
        start = len(m.faces)
        for k in range(4):
            m.face([under_in[k], under_in[k + 1], under_out[k + 1], under_out[k]], COVER)
        orient(m, start, lambda mid, n: n.z < 0)
    return m


def trunk_skin(B, z, x, front, ease):
    """The point of the clothed trunk at a height and a distance x from its
    middle, in front or behind, and the way out of the cloth there."""
    a, bf, bb, cy, n = clothed(B, z, ease, 0.6)
    b = bf if front else bb
    t = clamp(abs(x) / a, 0.0, 0.995)
    k = (1 - t ** n) ** (1.0 / n)
    y = cy + (-b if front else b) * k
    sx = 1 if x > 0 else -1
    out = Vector((sx * t ** (n - 1) / a, (-1 if front else 1) * k ** (n - 1) / b, 0)).normalized()
    return Vector((sx * t * a, y, z)), out


def build_bag(B, ease):
    """A small bag worn across the body: the strap from the right shoulder
    to the left hip, the pouch on the hip."""
    m = Shell()
    top, low = Vector((-0.092, 0, 1.468)), Vector((0.20, 0, 0.955))
    along = (low - top).normalized()
    across = Vector((-along.z, 0, along.x))
    ends = {}
    for front in (True, False):
        prev = None
        for k in range(6):
            c = top.lerp(low, k / 5.0)
            pair = []
            for sgn in (1, -1):
                q = c + across * (0.015 * sgn)
                pt, out = trunk_skin(B, q.z, q.x, front, ease)
                pair.append(m.add(pt + out * 0.008, trunk_w(q.z)))
            if prev:
                m.face([prev[0], prev[1], pair[1], pair[0]], DETAIL)
            else:
                ends[front] = pair
            prev = pair
    m.face([ends[True][0], ends[True][1], ends[False][1], ends[False][0]], DETAIL)   # over the shoulder
    orient(m, 0, lambda mid, n: n.dot(Vector((mid.x, mid.y, 0.2 if mid.z > 1.45 else 0.0))) > 0)
    # the pouch
    ang = radians(318)
    a, bf, bb, cy, n = clothed(B, 0.93, ease, 0.6)
    r = (abs(cos(ang) / a) ** n + abs(sin(ang) / bf) ** n) ** (-1.0 / n)
    out = Vector((cos(ang), sin(ang), 0))
    side = Vector((-sin(ang), cos(ang), 0))
    c = Vector((r * cos(ang), cy + r * sin(ang), 0.94)) + out * 0.032
    idx = []
    for dz in (-0.062, 0.062):
        for ds, do in ((-0.09, -0.027), (0.09, -0.027), (0.085, 0.027), (-0.085, 0.027)):
            idx.append(m.add(c + side * ds + out * do + Vector((0, 0, dz)), {"hips": 1.0}))
    for k in range(4):
        m.face([idx[k], idx[(k + 1) % 4], idx[4 + (k + 1) % 4], idx[4 + k]], DETAIL)
    m.cap(idx[:4], DETAIL)
    m.cap(idx[4:], DETAIL)
    return m


HOLD = radians(8)   # how far from straight down an arm hangs when it carries something


def build_shopping(B):
    """A full shopping bag hanging from the right hand."""
    m = Shell()
    origin = SHOULDER - Vector((B["arm_in"], 0, 0))
    g = origin + ARM_D * 0.635 - ARM_U * 0.012
    grip = Vector((-g.x, g.y, g.z))
    down = Vector((-sin(HOLD), 0, -cos(HOLD)))
    thick = Vector((cos(HOLD), 0, -sin(HOLD)))
    wide = Vector((0, 1, 0))
    prev = None
    w = {"hand_R": 1.0}
    for d, hw, ht in ((-0.015, 0.022, 0.010), (0.085, 0.125, 0.040), (0.36, 0.135, 0.048)):
        ring = [m.add(grip + down * d + wide * (hw * a) + thick * (ht * b), w) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        if prev:
            m.band(prev, ring, TRIM)
        else:
            m.cap(ring, TRIM)
        prev = ring
    m.cap(prev, TRIM)
    return m


def build_phone(B):
    """A phone in the right hand."""
    m = Shell()
    origin = SHOULDER - Vector((B["arm_in"], 0, 0))
    c = origin + ARM_D * 0.668 - ARM_U * 0.024
    idx = []
    for dl in (-0.072, 0.072):
        for dw, dt in ((-0.035, -0.0045), (0.035, -0.0045), (0.035, 0.0045), (-0.035, 0.0045)):
            q = c + ARM_D * dl + Vector((0, 1, 0)) * dw + ARM_U * dt
            idx.append(m.add((-q.x, q.y, q.z), {"hand_R": 1.0}))
    for k in range(4):
        m.face([idx[k], idx[(k + 1) % 4], idx[4 + (k + 1) % 4], idx[4 + k]], DARK)
    m.cap(idx[:4], DARK)
    m.cap(idx[4:], DARK)
    return m


# ---------------------------------------------------------------- into Blender
def shade_of(bm, manual):
    """A soft shade for every point: darker where the body hides the sky
    (under the chin and the arms, between the legs, in the folds)."""
    bm.normal_update()
    tree = BVHTree.FromBMesh(bm)
    dirs = []
    for k in range(40):
        z = 1 - (k + 0.5) / 40          # cosine-weighted directions about +z
        r = sqrt(max(0.0, 1 - z * z))
        a = k * 2.399963
        dirs.append((r * cos(a), r * sin(a), z))
    out = []
    for v in bm.verts:
        n = v.normal
        t = n.orthogonal().normalized()
        b = n.cross(t)
        open_sky = 0.0
        for d in dirs:
            ray = t * d[0] + b * d[1] + n * d[2]
            hit = tree.ray_cast(v.co + n * 0.004, ray, 0.30)
            if hit[0] is None:
                open_sky += 1.0
            else:
                open_sky += clamp(hit[3] / 0.30) ** 2 * 0.6
        ao = open_sky / len(dirs)
        out.append(clamp(lerp(0.42, 1.0, ao ** 0.85) * manual[v.index], 0.03, 0.97))
    return out


def to_object(sh, name, rig=None, closed=True):
    used = sorted({i for f in sh.faces for i in f})
    remap = {old: new for new, old in enumerate(used)}
    me = bpy.data.meshes.new(name)
    me.from_pydata([sh.pos[i] for i in used], [], [tuple(remap[i] for i in f) for f in sh.faces])
    me.update()
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    # each closed piece is turned to face out (its volume says which way);
    # an open piece (a strap, a cap) keeps the winding it was given
    seen = set()
    for f in bm.faces:
        if f.index in seen:
            continue
        island = [f]
        seen.add(f.index)
        k = 0
        while k < len(island):
            for e in island[k].edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index)
                        island.append(g)
            k += 1
        if any(len(e.link_faces) != 2 for g in island for e in g.edges):
            if closed:
                print("WARNING: %s has an open piece" % name)
            continue
        bmesh.ops.recalc_face_normals(bm, faces=island)
        vol = 0.0
        for g in island:
            vs = [v.co for v in g.verts]
            for t in range(1, len(vs) - 1):
                vol += vs[0].dot(vs[t].cross(vs[t + 1]))
        if vol < 0:
            for g in island:
                g.normal_flip()
    bm.normal_update()
    shade = shade_of(bm, [sh.shade[i] for i in used])
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        f.smooth = True
        reg = sh.regs[f.index]
        for loop in f.loops:
            loop[uv].uv = ((reg + 0.5) / REGIONS, shade[loop.vert.index])
    bm.to_mesh(me)
    bm.free()
    me.use_auto_smooth = True
    me.auto_smooth_angle = radians(62)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    groups = {}
    for new, old in enumerate(used):
        w = sorted(sh.wts[old].items(), key=lambda kv: -kv[1])[:4]
        total = sum(v for _, v in w)
        for bone, v in w:
            if v / total < 0.01:
                continue
            if bone not in groups:
                groups[bone] = ob.vertex_groups.new(name=bone)
            groups[bone].add([new], v / total, "REPLACE")
    if rig is not None:
        ob.parent = rig
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = rig
    return ob


BONES = [  # name, head, tail, parent
    ("hips", (0, 0, 0.96), (0, 0, 1.08), None),
    ("spine", (0, 0, 1.08), (0, 0, 1.24), "hips"),
    ("chest", (0, 0, 1.24), (0, 0.01, 1.47), "spine"),
    ("neck", (0, 0.012, 1.47), (0, 0.008, 1.555), "chest"),
    ("head", (0, 0.008, 1.555), (0, 0.008, 1.75), "neck"),
]
for _s, _x in (("L", 1), ("R", -1)):
    _e = SHOULDER + ARM_D * UPPER
    _w = _e + ARM_D * FORE
    _h = _w + ARM_D * HAND
    BONES += [
        ("upper_" + _s, (SHOULDER.x * _x, 0, SHOULDER.z), (_e.x * _x, 0, _e.z), "chest"),
        ("fore_" + _s, (_e.x * _x, 0, _e.z), (_w.x * _x, 0, _w.z), "upper_" + _s),
        ("hand_" + _s, (_w.x * _x, 0, _w.z), (_h.x * _x, 0, _h.z), "fore_" + _s),
        ("thigh_" + _s, (HIP.x * _x, 0, HIP.z), (KNEE.x * _x, 0, KNEE.z), "hips"),
        ("shin_" + _s, (KNEE.x * _x, 0, KNEE.z), (ANKLE.x * _x, 0, ANKLE.z), "thigh_" + _s),
        ("foot_" + _s, (ANKLE.x * _x, 0, ANKLE.z), (ANKLE.x * _x, -0.15, 0.02), "shin_" + _s),
    ]


def make_rig():
    arm = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail, parent in BONES:
        b = arm.edit_bones.new(name)
        b.head = head
        b.tail = tail
        b.roll = 0.0
        if parent:
            b.parent = arm.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return rig


# ---------------------------------------------------------------- animation
# A pose says, for each bone, how it is turned from its parent (in the
# character's own axes: x to its left, y behind it, z up, as it stands at
# rest) and how far the hips have moved. The legs are not turned by hand:
# each foot is put where it must be on the ground and the hip and knee
# follow, so feet that are planted stay planted.
REST = {name: Vector(head) for name, head, tail, parent in BONES}
HEEL = Vector((0, 0.062, -0.09))    # from the ankle to the back of the sole
BALL = Vector((0, -0.125, -0.09))   # to the ball of the foot
TOES = Vector((0, -0.215, -0.082))


def RX(a):
    return Matrix.Rotation(a, 3, "X")


def RY(a):
    return Matrix.Rotation(a, 3, "Y")


def RZ(a):
    return Matrix.Rotation(a, 3, "Z")


def new_pose():
    pose = {name: Matrix.Identity(3) for name in REST}
    pose["move"] = Vector((0, 0, 0))
    return pose


def hip_at(pose, side):
    off = Vector((HIP.x * side, 0, HIP.z)) - REST["hips"]
    return REST["hips"] + pose["move"] + pose["hips"] @ off


def plant(pose, side, ankle, foot):
    """Turns the thigh, the shin and the foot so the ankle is at `ankle` and
    the foot is turned as `foot`; the knee bends the way the foot points."""
    s = "L" if side > 0 else "R"
    start = hip_at(pose, side)
    v = ankle - start
    d = v.length
    reach = (THIGH + SHIN) * 0.9995
    if d > reach:
        v *= reach / d
        d = reach
    u = v / d
    fwd = foot @ Vector((0, -1, 0))
    fwd.z = 0
    f = (fwd - u * fwd.dot(u)).normalized()
    beta = acos(clamp((THIGH * THIGH + d * d - SHIN * SHIN) / (2 * THIGH * d), -1, 1))
    thigh = u * cos(beta) + f * sin(beta)
    knee = start + thigh * THIGH
    shin = (start + v - knee).normalized()
    hinge = f.cross(u).normalized()

    def frame(down):
        z = -down
        x = (hinge - z * hinge.dot(z)).normalized()
        y = z.cross(x)
        return Matrix((x, y, z)).transposed()

    at, ash = frame(thigh), frame(shin)
    pose["thigh_" + s] = pose["hips"].inverted() @ at
    pose["shin_" + s] = at.inverted() @ ash
    pose["foot_" + s] = ash.inverted() @ foot


def stand(pose, toe_out=radians(8), apart=0.0, ahead=(0.0, 0.0), ease=0.0015):
    """Both feet flat on the ground where they stand at rest, and the hips
    as high as the legs allow, less a little: a leg that is all but straight
    bends a lot for a centimetre, so the height is worked out, not guessed."""
    pose["move"].z = 0.0
    top = 1.0
    ankles = []
    for k, side in enumerate((1, -1)):
        ankle = Vector(((ANKLE.x + apart) * side, -ahead[k], ANKLE.z))
        h = hip_at(pose, side)
        flat2 = (h.x - ankle.x) ** 2 + (h.y - ankle.y) ** 2
        top = min(top, ankle.z + sqrt(max(0.0, ((THIGH + SHIN) * 0.9985) ** 2 - flat2)) - h.z)
        ankles.append((side, ankle))
    pose["move"].z = top - ease
    for side, ankle in ankles:
        plant(pose, side, ankle, RZ(side * toe_out))


def arm_axis(side):
    return Vector((ARM_D.x * side, 0, ARM_D.z))


def arm(pose, side, fwd=0.0, out=0.0, turn=0.0, bend=0.0, wrist=0.0, roll=0.0):
    """An arm: swung forward, lifted out from the side, turned inwards about
    itself, bent at the elbow; the hand bent and rolled at the wrist."""
    s = "L" if side > 0 else "R"
    pose["upper_" + s] = RX(-fwd) @ RY(-side * out) @ Matrix.Rotation(side * turn, 3, arm_axis(side))
    pose["fore_" + s] = RX(-bend)
    pose["hand_" + s] = Matrix.Rotation(side * roll, 3, arm_axis(side)) @ RX(-wrist)


def foot_step(u, S, st):
    """One foot through a stride, seen from the hips: where its ankle is
    (y behind the hips, z above the ground) and how it is pitched (toes
    down). u = 0 as its heel lands; the sole never slides on the ground:
    it rolls from the heel, lies flat, then rolls off the ball."""
    u = u % 1.0
    duty, u1, u2, mid = st["duty"], st["flat"], st["heel_off"], st["mid"]

    def flat(v):
        return S * (v - mid)

    def about(point, phi, y):
        c, s = cos(phi), sin(phi)
        ry, rz = -point.y, -point.z
        return (y + point.y + ry * c - rz * s, ry * s + rz * c)

    if u < u1:
        phi = -st["strike"] * (1 - smooth(u / u1))
        y, z = about(HEEL, phi, flat(u))
    elif u < u2:
        phi = 0.0
        y, z = flat(u), -HEEL.z
    elif u < duty:
        phi = st["push"] * ((u - u2) / (duty - u2)) ** 1.7
        y, z = about(BALL, phi, flat(u))
    else:
        w = (u - duty) / (1 - duty)
        y0, z0 = about(BALL, st["push"], flat(duty))
        y1, z1 = about(HEEL, -st["strike"], flat(0.0))
        m = S * (1 - duty)
        w2, w3 = w * w, w * w * w
        y = (2 * w3 - 3 * w2 + 1) * y0 + (w3 - 2 * w2 + w) * m + (-2 * w3 + 3 * w2) * y1 + (w3 - w2) * m
        z = lerp(z0, z1, smooth(w)) + st["lift"] * sin(pi * w) ** 2
        phi = st["push"] * (1 - smooth(w / 0.55)) - st["strike"] * smooth((w - 0.45) / 0.55)
        # the toes and the heel clear the ground
        for point in (TOES, HEEL):
            low = z + point.y * sin(phi) + point.z * cos(phi)
            if low < 0.012:
                z += 0.012 - low
    return y, z, phi


WALK = {   # a relaxed stroll
    "stride": 1.16, "frames": 34, "duty": 0.62, "flat": 0.08, "heel_off": 0.34, "mid": 0.225,
    "strike": radians(11), "push": radians(44), "lift": 0.03, "track": 0.062, "toe_out": radians(7),
    "yaw": radians(4.5), "roll": radians(2.6), "sway": 0.018, "drop": 0.022, "bob": 0.013, "lean": radians(2.0),
    "arm": radians(17), "arm_bias": radians(2), "arm_lag": 0.25, "elbow": radians(13), "elbow_swing": radians(11),
    "arm_in": radians(7.5), "arm_turn": radians(12),
}
WALK_FAST = dict(WALK, **{   # someone who has somewhere to be
    "stride": 1.42, "frames": 30, "duty": 0.60, "flat": 0.07, "heel_off": 0.32, "mid": 0.215,
    "strike": radians(17), "push": radians(54), "lift": 0.045, "track": 0.055,
    "yaw": radians(7.5), "roll": radians(3.4), "sway": 0.015, "drop": 0.034, "bob": 0.018, "lean": radians(4.0),
    "arm": radians(27), "arm_bias": radians(3), "elbow": radians(18), "elbow_swing": radians(18),
})


def walk_frames(st):
    """One loop of two steps: the left heel lands at the start, the right
    half way. Returns the poses of its frames (the last equal to the first)."""
    S, N = st["stride"], st["frames"]
    rough = []
    for f in range(N):
        p = f / N
        c1, s1 = cos(2 * pi * p), sin(2 * pi * p)
        pose = new_pose()
        pose["hips"] = RZ(-st["yaw"] * c1) @ RY(-st["roll"] * s1) @ RX(st["lean"] * 0.4)
        pose["move"] = Vector((st["sway"] * s1, 0, 0))
        feet = []
        top = 1.0
        for side, off in ((1, 0.0), (-1, 0.5)):
            y, z, phi = foot_step(p + off, S, st)
            ankle = Vector((side * st["track"], y, z))
            feet.append((side, ankle, RZ(side * st["toe_out"]) @ RX(phi)))
            # the hips no higher than this leg can reach
            h = hip_at(pose, side)
            flat2 = (h.x - ankle.x) ** 2 + (h.y - ankle.y) ** 2
            top = min(top, ankle.z + sqrt(max(0.0, ((THIGH + SHIN) * 0.992) ** 2 - flat2)) - h.z)
        rough.append((pose, feet, min(-st["drop"] - st["bob"] * cos(4 * pi * p), top)))
    # smooth the height of the hips round the loop, still under what the legs allow
    heights = [r[2] for r in rough]
    for _ in range(2):
        heights = [min(rough[i][2], (heights[i - 2] + 2 * heights[i - 1] + 3 * heights[i] + 2 * heights[(i + 1) % N]
                                     + heights[(i + 2) % N]) / 9.0) for i in range(N)]
    frames = []
    for f in range(N):
        p = f / N
        c1, s1 = cos(2 * pi * p), sin(2 * pi * p)
        pose, feet, _ = rough[f]
        pose["move"].z = heights[f]
        for side, ankle, foot in feet:
            plant(pose, side, ankle, foot)
        pose["spine"] = RZ(st["yaw"] * c1 * 0.7) @ RY(st["roll"] * s1 * 0.6) @ RX(st["lean"] * 0.3)
        pose["chest"] = RZ(st["yaw"] * c1 * 0.9) @ RY(st["roll"] * s1 * 0.5) @ RX(st["lean"] * 0.3)
        pose["neck"] = RZ(-st["yaw"] * c1 * 0.3) @ RX(-st["lean"] * 0.5)
        pose["head"] = RZ(-st["yaw"] * c1 * 0.3) @ RX(-st["lean"] * 0.5 + radians(1.0) * cos(4 * pi * p + 0.6))
        for side, ph in ((1, 0.0), (-1, 0.5)):
            a = -cos(2 * pi * (p + ph) - st["arm_lag"])        # 1: the arm is forward
            late = -cos(2 * pi * (p + ph) - st["arm_lag"] - 0.5)
            arm(pose, side, fwd=st["arm_bias"] + st["arm"] * a, out=-st["arm_in"], turn=st["arm_turn"],
                bend=st["elbow"] + st["elbow_swing"] * (0.5 + 0.5 * late), wrist=radians(5))
        frames.append(pose)
    frames.append(frames[0])
    return frames


def idle_frames(N=90):
    """Standing: the weight goes slowly from one leg to the other, the chest
    breathes, the head looks about."""
    frames = []
    for f in range(N):
        p = f / N
        t = 2 * pi * p
        pose = new_pose()
        s1 = sin(t)
        pose["move"] = Vector((0.024 * s1 + 0.006, 0.004 * sin(t + 1.2), -0.012 - 0.004 * (0.5 - 0.5 * cos(2 * t))))
        pose["hips"] = RZ(radians(1.5) * sin(t + 0.8)) @ RY(-radians(2.4) * s1) @ RX(radians(1.0))
        stand(pose, radians(9))
        pose["spine"] = RY(radians(1.4) * s1) @ RX(radians(1.0) + radians(0.6) * sin(2 * t))
        pose["chest"] = RZ(-radians(1.2) * sin(t + 0.8)) @ RY(radians(1.2) * s1) @ RX(radians(0.6) * sin(2 * t))
        glance = radians(7) * sin(t + 0.7) + radians(3.5) * sin(2 * t + 2.1)
        pose["neck"] = RZ(glance * 0.5) @ RX(-radians(1.5))
        pose["head"] = RZ(glance * 0.5) @ RX(radians(1.5) * sin(2 * t + 1.0) - radians(0.5))
        for side in (1, -1):
            arm(pose, side, fwd=radians(1.5) + radians(1.5) * sin(t + 0.6 * side), out=-radians(8) - radians(0.8) * side * s1,
                turn=radians(14), bend=radians(11) + radians(2.5) * sin(2 * t + side), wrist=radians(6))
        frames.append(pose)
    frames.append(frames[0])
    return frames


def bump(p, at, width):
    """0, rising smoothly to 1 at `at` (as a part of the loop) and back, `width` wide."""
    d = abs(((p - at + 0.5) % 1.0) - 0.5)
    return smooth(1 - d / (width / 2))


def talk_frames(N=80):
    """Standing in a group and talking: the right hand speaks, the left
    joins in, the head nods and turns to the others."""
    frames = []
    for f in range(N):
        p = f / N
        t = 2 * pi * p
        pose = new_pose()
        pose["move"] = Vector((0.014 + 0.012 * sin(t), -0.006 * bump(p, 0.45, 0.7), -0.010 - 0.003 * sin(2 * t)))
        pose["hips"] = RZ(radians(2.0) * sin(t + 0.4)) @ RY(-radians(1.6) - radians(1.2) * sin(t)) @ RX(radians(1.5))
        stand(pose, radians(10), 0.004)
        said = bump(p, 0.42, 0.72)                 # speaking with the right hand
        too = bump(p, 0.62, 0.42)                  # the left hand joins in
        beat = sin(4 * t) * said
        pose["spine"] = RY(radians(1.0) + radians(0.8) * sin(t)) @ RX(radians(1.5) + radians(1.2) * said)
        pose["chest"] = RZ(radians(3.0) * sin(t + 0.4) + radians(1.0) * beat) @ RX(radians(1.0) * said)
        turn = radians(13) * sin(t + 2.0) + radians(4) * sin(2 * t)
        nod = radians(4.5) * sin(4 * t + 0.5) * (0.35 + 0.65 * said)
        pose["neck"] = RZ(turn * 0.5) @ RX(nod * 0.4)
        pose["head"] = RZ(turn * 0.5) @ RX(nod * 0.6 + radians(1.0))
        arm(pose, -1, fwd=radians(4) + radians(24) * said + radians(4) * beat, out=-radians(8) + radians(9) * said,
            turn=radians(14) + radians(22) * said, bend=radians(16) + radians(74) * said + radians(10) * beat,
            wrist=radians(6) - radians(14) * said + radians(10) * beat, roll=-radians(50) * said)
        arm(pose, 1, fwd=radians(3) + radians(16) * too, out=-radians(8) + radians(5) * too,
            turn=radians(14) + radians(18) * too, bend=radians(15) + radians(58) * too + radians(8) * sin(4 * t + 1.0) * too,
            wrist=radians(6) - radians(10) * too, roll=-radians(40) * too)
        frames.append(pose)
    frames.append(frames[0])
    return frames


def phone_frames(N=90):
    """Standing and looking at a phone held in the right hand; now and then
    a look up."""
    frames = []
    for f in range(N):
        p = f / N
        t = 2 * pi * p
        pose = new_pose()
        up = bump(p, 0.74, 0.26)                   # a look up from the screen
        pose["move"] = Vector((-0.012 - 0.008 * sin(t), 0.0, -0.012))
        pose["hips"] = RZ(radians(1.2) * sin(t)) @ RY(radians(1.6) + radians(0.8) * sin(t)) @ RX(radians(1.0))
        stand(pose, radians(9), 0.0, (0.0, 0.02))
        pose["spine"] = RY(-radians(1.2)) @ RX(radians(2.5))
        pose["chest"] = RX(radians(3.0) - radians(2.0) * up + radians(0.6) * sin(2 * t))
        pose["neck"] = RZ(radians(9) * up) @ RX(radians(11) - radians(9) * up)
        pose["head"] = RZ(radians(11) * up) @ RX(radians(15) - radians(13) * up)
        arm(pose, -1, fwd=radians(30) - radians(4) * up, out=-radians(7), turn=radians(42),
            bend=radians(104) - radians(10) * up + radians(1.5) * sin(6 * t), wrist=radians(-4) + radians(3) * sin(6 * t),
            roll=-radians(62))
        arm(pose, 1, fwd=radians(3) + radians(1.5) * sin(t), out=-radians(8), turn=radians(14),
            bend=radians(16) + radians(2) * sin(2 * t), wrist=radians(6))
        frames.append(pose)
    frames.append(frames[0])
    return frames


def key_action(rig, name, frames):
    """Writes poses into an Action, one key a frame."""
    act = bpy.data.actions.new(name)
    act.id_root = "OBJECT"
    act.use_fake_user = True
    R = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
    n = len(frames)
    curves = {}
    for b in REST:
        curves[b] = [act.fcurves.new('pose.bones["%s"].rotation_quaternion' % b, index=i, action_group=b) for i in range(4)]
        for fc in curves[b]:
            fc.keyframe_points.add(n)
    loc = [act.fcurves.new('pose.bones["hips"].location', index=i, action_group="hips") for i in range(3)]
    for fc in loc:
        fc.keyframe_points.add(n)
    last = {}
    for f, pose in enumerate(frames):
        for b in REST:
            q = (R[b].inverted() @ pose[b] @ R[b]).to_quaternion()
            if b in last and last[b].dot(q) < 0:
                q.negate()
            last[b] = q
            for i in range(4):
                k = curves[b][i].keyframe_points[f]
                k.co = (f, q[i])
                k.interpolation = "LINEAR"
        move = R["hips"].inverted() @ pose["move"]
        for i in range(3):
            k = loc[i].keyframe_points[f]
            k.co = (f, move[i])
            k.interpolation = "LINEAR"
    for fc in act.fcurves:
        fc.update()
    return act


def make_actions(rig):
    rig.animation_data_create()
    return {
        "walk": key_action(rig, "walk", walk_frames(WALK)),
        "walk_fast": key_action(rig, "walk_fast", walk_frames(WALK_FAST)),
        "idle": key_action(rig, "idle", idle_frames()),
        "talk": key_action(rig, "talk", talk_frames()),
        "phone": key_action(rig, "phone", phone_frames()),
    }


def export(rig, objects, path):
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == rig or ob in objects)
    bpy.context.view_layer.objects.active = rig
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.location = (0, 0, 0)
    bpy.context.scene.render.fps = 30
    bpy.context.scene.frame_set(0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                              export_animations=True, export_skins=True, export_materials="NONE",
                              export_colors=False, export_texcoords=True, export_normals=True, export_yup=True,
                              export_anim_single_armature=True, export_force_sampling=True,
                              export_optimize_animation_size=True, export_anim_slide_to_zero=True,
                              export_morph=False)


# ---------------------------------------------------------------- pictures
PALETTES = {
    "tracksuit": {SKIN: "#c99872", TOP: "#f1f1ee", BOTTOM: "#f1f1ee", SHOES: "#f4f4f4", TRIM: "#22262b", HAIR: "#1b1512",
                  CROWN: "#1b1512", BEARD: "#8a6248", COVER: "#f1f1ee", DETAIL: "#22262b"},
    "polo": {SKIN: "#b98560", TOP: "#7e2a3a", BOTTOM: "#3a4f6a", SHOES: "#e8e8e8", TRIM: "#f1f1ee", HAIR: "#1b1512",
             CROWN: "#1b1512", BEARD: "#b98560", DETAIL: "#2a2a2a"},
    "jacket": {SKIN: "#d8a77f", TOP: "#2f3438", BOTTOM: "#33465e", SHOES: "#2a2420", TRIM: "#2f3438", HAIR: "#2a1d14",
               CROWN: "#2a1d14", BEARD: "#8f6a52", DETAIL: "#d9d4c8"},
    "shirt": {SKIN: "#c99872", TOP: "#b9cfe4", BOTTOM: "#2b2f36", SHOES: "#3a2a20", TRIM: "#b9cfe4", HAIR: "#6a6660",
              CROWN: "#c99872", BEARD: "#a08a7a", DETAIL: "#3a2a20"},
    "djellaba": {SKIN: "#b98560", TOP: "#f0ebde", BOTTOM: "#e6dfd0", SHOES: "#8a6a4a", TRIM: "#d9cfb8", HAIR: "#2a1d14",
                 CROWN: "#2a1d14", BEARD: "#5a4334", COVER: "#f4f1e8", DETAIL: "#e6dfd0"},
    "dress": {SKIN: "#d8a77f", TOP: "#d98aa4", BOTTOM: "#d98aa4", SHOES: "#e8dccf", TRIM: "#d98aa4", COVER: "#f0d9e0",
              HAIR: "#2a1d14", CROWN: "#2a1d14", BEARD: "#d8a77f", DETAIL: "#f0d9e0"},
    "coat": {SKIN: "#e3b890", TOP: "#3d5a7a", BOTTOM: "#2b2f36", SHOES: "#2a2420", TRIM: "#3d5a7a", COVER: "#e8d8c8",
             HAIR: "#2a1d14", CROWN: "#2a1d14", BEARD: "#e3b890", DETAIL: "#c9c2b6"},
    "tunic": {SKIN: "#c99872", TOP: "#4f6b4f", BOTTOM: "#33465e", SHOES: "#f1f1ee", TRIM: "#4f6b4f", COVER: "#f0f0ee",
              HAIR: "#2a1d14", CROWN: "#2a1d14", BEARD: "#c99872", DETAIL: "#4f6b4f"},
}


def hex_rgb(h):
    h = h.lstrip("#")
    return [(int(h[i:i + 2], 16) / 255.0) ** 2.2 for i in (0, 2, 4)]


def palette_material(name, pal):
    """For the pictures only: the regions coloured from a strip of pixels."""
    img = bpy.data.images.new(name, REGIONS, 1)
    px = []
    for r in range(REGIONS):
        c = hex_rgb(pal[r]) if r in pal else ([0.02, 0.02, 0.02] if r == DARK else ([0.035, 0.022, 0.016] if r == EYES else [0.85, 0.85, 0.85]))
        px += c + [1.0]
    img.pixels = px
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    tex.extension = "EXTEND"
    uv = nt.nodes.new("ShaderNodeUVMap")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mul = nt.nodes.new("ShaderNodeMixRGB")
    mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    ramp = nt.nodes.new("ShaderNodeMath")
    ramp.operation = "ADD"
    ramp.inputs[1].default_value = 0.0
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.85
    nt.links.new(uv.outputs[0], tex.inputs[0])
    nt.links.new(uv.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], ramp.inputs[0])
    nt.links.new(tex.outputs[0], mul.inputs[1])
    nt.links.new(ramp.outputs[0], mul.inputs[2])
    nt.links.new(mul.outputs[0], bsdf.inputs["Base Color"])
    return mat


def stage(hour="day"):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 24
    s.cycles.use_denoising = False
    s.cycles.device = "CPU"
    s.view_settings.view_transform = "Filmic"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    sky = w.node_tree.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_elevation = radians(42 if hour == "day" else 7)
    sky.sun_rotation = radians(215)
    w.node_tree.links.new(sky.outputs[0], w.node_tree.nodes["Background"].inputs[0])
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.11 if hour == "day" else 0.4
    me = bpy.data.meshes.new("ground")
    me.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
    g = bpy.data.objects.new("ground", me)
    s.collection.objects.link(g)
    mat = bpy.data.materials.new("ground")
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.30, 0.29, 0.27, 1)
    me.materials.append(mat)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera = cam
    return cam


def look(cam, eye, at, lens=50):
    cam.location = eye
    d = Vector(at) - Vector(eye)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens


def shot(path, w=480, h=640):
    s = bpy.context.scene
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def frozen(ob, x=0.0, yaw=0.0, y=0.0):
    """A still copy of a person as posed now, for a picture."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), depsgraph=dg)
    c = bpy.data.objects.new("still", me)
    c.location = (x, y, 0)
    c.rotation_euler = (0, 0, yaw)
    bpy.context.scene.collection.objects.link(c)
    return c


def pose_at(rig, act, frame):
    rig.animation_data.action = act
    bpy.context.scene.frame_set(int(frame))
    bpy.context.view_layer.update()


BODIES = ((MAN, ("tracksuit", "polo", "jacket", "shirt", "djellaba")),
          (WOMAN, ("dress", "coat", "tunic")),
          (ELDER, ("jacket", "shirt", "djellaba", "polo")))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rig = make_rig()
    people = {}
    for B, outfits in BODIES:
        for o in outfits:
            name = "%s_%s" % (B["name"], o)
            sh = build_person(B, OUTFITS[o])
            people[name] = to_object(sh, name, rig)
            print("%-16s %4d triangles, %4d points" % (name, sh.tris(), len(people[name].data.vertices)))
    things = {}
    for name, sh in (("cap", build_cap("cap")), ("kufi", build_cap("kufi")), ("bag", build_bag(MAN, 0.02)),
                     ("shopping", build_shopping(MAN)), ("phone", build_phone(MAN))):
        things[name] = to_object(sh, name, rig, closed=False)
        print("%-16s %4d triangles" % (name, sh.tris()))
    acts = make_actions(rig)
    if not args or args[0] != "look":
        path = os.path.join(OUT, "people.glb")
        export(rig, list(people.values()) + list(things.values()), path)
        print("wrote %s (%d kB)" % (path, os.path.getsize(path) // 1024))
        return
    out = args[1]
    what = args[2] if len(args) > 2 else "turn"
    only = args[3].split(",") if len(args) > 3 and args[3] else None
    cam = stage(args[4] if len(args) > 4 else "day")
    names = [n for n in people if not only or n in only]
    mats = {}
    for name, ob in people.items():
        mats[name] = palette_material(name, PALETTES[name.split("_")[1]])
        ob.data.materials.append(mats[name])
        ob.hide_render = True
    for name, ob in things.items():
        ob.data.materials.append(mats["man_tracksuit" if name in ("cap", "bag") else "man_djellaba"])
        ob.hide_render = True
    if what == "turn":
        # each person at rest from five sides, and the head from close
        for name in names:
            ob = people[name]
            copies = []
            for k, yaw in enumerate((0, 40, 90, 140, 180)):
                c = bpy.data.objects.new("copy", ob.data)
                c.location = ((k - 2) * 1.05, 0, 0)
                c.rotation_euler = (0, 0, radians(yaw))
                bpy.context.scene.collection.objects.link(c)
                copies.append(c)
            look(cam, (0, -8.2, 1.15), (0, 0, 0.9), 54)
            shot("%s/%s_turn.png" % (out, name), 1200, 520)
            for k, c in enumerate(copies):
                c.location.x = (k - 2) * 0.36
            look(cam, (0, -3.2, 1.66), (0, 0, 1.615), 66)
            shot("%s/%s_face.png" % (out, name), 1200, 330)
            for c in copies:
                bpy.data.objects.remove(c)
    elif what in acts:
        # an animation: six moments of its loop from the side and from three quarters
        act = acts[what]
        last = int(act.frame_range[1])
        for name in names:
            copies = []
            for k in range(6):
                pose_at(rig, act, round(k * last / 6.0))
                copies.append(frozen(people[name], (k - 2.5) * 1.0, radians(90)))
                copies.append(frozen(people[name], (k - 2.5) * 1.0, radians(35), 2.6))
                for thing in ("phone",) if what == "phone" else ():
                    copies.append(frozen(things[thing], (k - 2.5) * 1.0, radians(90)))
                    copies.append(frozen(things[thing], (k - 2.5) * 1.0, radians(35), 2.6))
            look(cam, (0, -9.0, 2.3), (0, 1.0, 0.95), 50)
            shot("%s/%s_%s.png" % (out, what, name), 1300, 760)
            for c in copies:
                bpy.data.objects.remove(c)
    elif what == "things":
        # what people wear and carry
        pose_at(rig, acts["idle"], 10)
        sets = (("man_tracksuit", ("cap", "bag")), ("man_djellaba", ("kufi", "shopping")), ("man_polo", ("phone", "cap")),
                ("elder_shirt", ("kufi",)))
        k = 0
        for name, wear in sets:
            for yaw in (20, 150):
                frozen(people[name], (k - 3.5) * 0.95, radians(yaw))
                for thing in wear:
                    frozen(things[thing], (k - 3.5) * 0.95, radians(yaw))
                k += 1
        look(cam, (0, -8.6, 1.3), (0, 0, 0.92), 50)
        shot("%s/things.png" % out, 1400, 520)
    elif what == "crowd":
        # everybody, standing as they do in the street
        for k, name in enumerate(names):
            pose_at(rig, acts["idle"], (k * 17) % 90)
            frozen(people[name], (k - (len(names) - 1) / 2.0) * 0.8, radians(-12 + (k * 37) % 30))
        look(cam, (0, -11.5, 1.5), (0, 0, 0.9), 50)
        shot("%s/crowd.png" % out, 1500, 420)


main()
