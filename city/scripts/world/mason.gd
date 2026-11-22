# The mason: builds a monument's stonework as a few big meshes, one for each
# material, instead of hundreds of little boxes. Add shapes (boxes, tapered
# towers, turned shapes, domes, walls with arched openings, stairs, merlons,
# columns, statues) in the monument's own space, then commit() them as one
# mesh. Every shape is given in metres; `color` tints what is added next
# (the stone materials multiply by it); UVs are in metres along walls, so a
# picture material can be laid over them.
#
# Also here: the stone that is floodlit at night, the Algerian flag that
# waves, strings of green, white and red bulbs, and lights that come on
# after dark.
class_name Mason
extends RefCounted

const WARM := Color(1.0, 0.9, 0.74)
const GREEN := Color(0.1, 0.95, 0.35)
const RED := Color(1.0, 0.1, 0.12)
const WHITE := Color(1.0, 0.97, 0.9)
const DARK := Color(0.07, 0.06, 0.06)
const BRONZE := Color(0.22, 0.17, 0.1)

var st := SurfaceTool.new()
var tris := 0
var color := Color.WHITE
var xf := Transform3D.IDENTITY
var lathe_u := 1.0  # how many times a picture goes round a turned shape
var _nb := Basis.IDENTITY
var _stack := []

static var _mats := {}
static var _meshes := {}


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


# What is added next is placed by `t` (on top of what was pushed before).
func push(t: Transform3D) -> void:
	_stack.append(xf)
	xf = xf * t
	_nb = xf.basis.inverse().transposed()


func pop() -> void:
	xf = _stack.pop_back()
	_nb = xf.basis.inverse().transposed()


func _vert(p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_color(color)
	st.set_normal((_nb * n).normalized())
	st.set_uv(uv)
	st.add_vertex(xf * p)


# A triangle seen from the side `out` points to (any winding will do).
func tri(a: Vector3, b: Vector3, c: Vector3, out := Vector3.ZERO, normals := [], uvs := []) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-9:
		return
	n = n.normalized()
	var pts := [a, b, c]
	var order := [0, 1, 2]
	if out != Vector3.ZERO and n.dot(out) < 0.0:
		order = [0, 2, 1]
		n = -n
	for k in order:
		_vert(pts[k], normals[k] if normals.size() == 3 else n, uvs[k] if uvs.size() == 3 else Vector2.ZERO)
	tris += 1


# A four-sided face a, b, c, d (in order round it), seen from the side `out`
# points to. `normals` and `uvs` are for each corner, if given.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out := Vector3.ZERO, normals := [], uvs := []) -> void:
	var n4 := normals.size() == 4
	var u4 := uvs.size() == 4
	tri(a, b, c, out, [normals[0], normals[1], normals[2]] if n4 else [], [uvs[0], uvs[1], uvs[2]] if u4 else [])
	tri(a, c, d, out, [normals[0], normals[2], normals[3]] if n4 else [], [uvs[0], uvs[2], uvs[3]] if u4 else [])


# A picture's rectangle: bottom-left corner `o`, `right` and `up` are its
# edges; uv is the part of the picture (x, y, w, h in 0..1).
func picture(o: Vector3, right: Vector3, up: Vector3, uv := Rect2(0, 0, 1, 1)) -> void:
	var out := right.cross(up)
	quad(o, o + right, o + right + up, o + up, out, [],
			[Vector2(uv.position.x, uv.end.y), Vector2(uv.end.x, uv.end.y), Vector2(uv.end.x, uv.position.y), uv.position])


# A box centred at c.
func box(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var h := s / 2
	for f in [[Vector3.RIGHT, Vector3.BACK, h.x, h.z], [Vector3.LEFT, Vector3.FORWARD, h.x, h.z], [Vector3.BACK, Vector3.LEFT, h.z, h.x], [Vector3.FORWARD, Vector3.RIGHT, h.z, h.x]]:
		var nrm: Vector3 = b * (f[0] as Vector3)
		var side: Vector3 = Vector3.UP.cross(nrm)
		var o: Vector3 = c + nrm * (f[2] as float)
		var w: float = f[3]
		var p := [o - side * w - Vector3.UP * h.y, o + side * w - Vector3.UP * h.y, o + side * w + Vector3.UP * h.y, o - side * w + Vector3.UP * h.y]
		var uv := []
		for q in p:
			uv.append(Vector2((q as Vector3).dot(side), -(q as Vector3).y))
		quad(p[0], p[1], p[2], p[3], nrm, [], uv)
	for s2 in [1.0, -1.0]:
		var o2: Vector3 = c + Vector3.UP * h.y * s2
		var ax: Vector3 = b * Vector3.RIGHT * h.x
		var az: Vector3 = b * Vector3.BACK * h.z
		var p2 := [o2 - ax - az, o2 + ax - az, o2 + ax + az, o2 - ax + az]
		var uv2 := []
		for q in p2:
			uv2.append(Vector2((q as Vector3).x, (q as Vector3).z))
		quad(p2[0], p2[1], p2[2], p2[3], Vector3.UP * s2, [], uv2)


# A box between two corners.
func slab(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	box(Vector3((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Vector3(absf(x1 - x0), absf(y1 - y0), absf(z1 - z0)))


# A tapered box: `bottom` (x, z) at its base (centre `c`), `top` at height h.
func taper(c: Vector3, bottom: Vector2, top: Vector2, h: float, yaw := 0.0, shift := Vector2.ZERO) -> void:
	var b := Basis(Vector3.UP, yaw)
	var lo := []
	var hi := []
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		lo.append(c + b * Vector3(k.x * bottom.x / 2, 0, k.y * bottom.y / 2))
		hi.append(c + b * Vector3(k.x * top.x / 2 + shift.x, h, k.y * top.y / 2 + shift.y))
	var mid: Vector3 = c + Vector3.UP * h / 2 + b * Vector3(shift.x, 0, shift.y) / 2
	for k in 4:
		var k2 := (k + 1) % 4
		var centre: Vector3 = (lo[k] + lo[k2] + hi[k] + hi[k2]) / 4
		quad(lo[k], lo[k2], hi[k2], hi[k], (centre - mid) * Vector3(1, 0, 1))
	quad(hi[0], hi[1], hi[2], hi[3], Vector3.UP)
	quad(lo[0], lo[1], lo[2], lo[3], Vector3.DOWN)


# A shape turned round the y axis from a profile of (radius, height) points,
# going up. `flat`: flat sides (a square or eight-sided tower); else smooth.
# `arc` and `phase`: only part of the turn (an apse). `squash` scales x and z.
func lathe(profile: Array, sides := 12, at := Vector3.ZERO, flat := false, phase := 0.0, arc := TAU, squash := Vector2.ONE) -> void:
	var slopes := []
	for j in profile.size() - 1:
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		slopes.append(Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized())
	for j in profile.size() - 1:
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		if p0.is_equal_approx(p1):
			continue
		var s: Vector2 = slopes[j]
		var s0 := s
		var s1 := s
		if not flat:
			if j > 0 and (slopes[j - 1] as Vector2).dot(s) > 0.6:
				s0 = ((slopes[j - 1] as Vector2) + s).normalized()
			if j < slopes.size() - 1 and (slopes[j + 1] as Vector2).dot(s) > 0.6:
				s1 = ((slopes[j + 1] as Vector2) + s).normalized()
		for i in sides:
			var a0 := phase + arc * i / sides
			var a1 := phase + arc * (i + 1) / sides
			var d0 := Vector3(cos(a0) * squash.x, 0, sin(a0) * squash.y)
			var d1 := Vector3(cos(a1) * squash.x, 0, sin(a1) * squash.y)
			var q := [at + d0 * p0.x + Vector3.UP * p0.y, at + d1 * p0.x + Vector3.UP * p0.y, at + d1 * p1.x + Vector3.UP * p1.y, at + d0 * p1.x + Vector3.UP * p1.y]
			var hint := (d0 + d1).normalized() * s.x + Vector3.UP * s.y
			var u0 := float(i) / sides * lathe_u
			var u1 := float(i + 1) / sides * lathe_u
			var uv := [Vector2(u0, -p0.y), Vector2(u1, -p0.y), Vector2(u1, -p1.y), Vector2(u0, -p1.y)]
			if flat:
				quad(q[0], q[1], q[2], q[3], hint, [], uv)
			else:
				var n := [d0.normalized() * s0.x + Vector3.UP * s0.y, d1.normalized() * s0.x + Vector3.UP * s0.y, d1.normalized() * s1.x + Vector3.UP * s1.y, d0.normalized() * s1.x + Vector3.UP * s1.y]
				quad(q[0], q[1], q[2], q[3], hint, n, uv)


# A round column or drum of radius r from `at` up h.
func drum(at: Vector3, r: float, h: float, sides := 12, flat := false, phase := 0.0) -> void:
	lathe([Vector2(r, 0), Vector2(r, h), Vector2(0, h)], sides, at, flat, phase)


# The profile of a dome of radius r and height h: "round", "pointed" (the
# Maghreb's koubba), "onion" (bulging, then a point) or "low".
static func dome_profile(r: float, h: float, kind := "round", rings := 7) -> Array:
	var pts := []
	for i in rings + 1:
		var t := float(i) / rings
		match kind:
			"pointed":
				var e := r * 0.55
				var top := acos(e / (r + e))
				var a := top * t
				pts.append(Vector2(maxf(0.0, (r + e) * cos(a) - e), h * sin(a) / sin(top)))
			"onion":
				var a0 := -0.55
				var a := lerpf(a0, PI / 2, t)
				var bulge := r / cos(a0)
				var y := (sin(a) - sin(a0)) / (1.0 - sin(a0))
				pts.append(Vector2(bulge * cos(a) * (1.0 - 0.25 * t * t), h * (y * 0.8 + 0.2 * t * t * t)))
			_:
				var a := PI / 2 * t
				pts.append(Vector2(r * cos(a), h * sin(a)))
	(pts[rings] as Vector2).x = 0.0
	pts[rings] = Vector2(0.0, h)
	return pts


func dome(at: Vector3, r: float, h: float, kind := "round", sides := 16, rings := 7, flat := false, phase := 0.0, arc := TAU) -> void:
	lathe(dome_profile(r, h, kind, rings), sides, at, flat, phase, arc)


# Thin ribs up a dome, from its foot to its top.
func ribs(at: Vector3, r: float, h: float, kind := "round", count := 8, width := 0.25, proud := 0.12, phase := 0.0) -> void:
	var prof := dome_profile(r, h, kind, 7)
	for k in count:
		var a := phase + TAU * k / count
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * width / 2
		for j in prof.size() - 1:
			var p0: Vector2 = prof[j]
			var p1: Vector2 = prof[j + 1]
			var c0 := at + d * (p0.x + proud) + Vector3.UP * (p0.y + proud * 0.5)
			var c1 := at + d * (p1.x + proud) + Vector3.UP * (p1.y + proud * 0.5)
			var i0 := at + d * maxf(0.0, p0.x - 0.05) + Vector3.UP * p0.y
			var i1 := at + d * maxf(0.0, p1.x - 0.05) + Vector3.UP * p1.y
			quad(c0 - side, c0 + side, c1 + side, c1 - side, d + Vector3.UP * 0.5)
			quad(c0 + side, i0 + side, i1 + side, c1 + side, side)
			quad(c0 - side, i0 - side, i1 - side, c1 - side, -side)


# The finial of a dome (jamour): a pole with three balls, smaller as they go up.
func finial(at: Vector3, h: float, r := 0.0) -> void:
	if r <= 0.0:
		r = h * 0.14
	var prof := [Vector2(r * 0.9, 0), Vector2(r * 0.35, h * 0.08), Vector2(r * 0.25, h * 0.2)]
	var y := h * 0.22
	for k in 3:
		var rr := r * (1.0 - k * 0.25)
		prof.append(Vector2(rr * 0.4, y))
		prof.append(Vector2(rr, y + rr * 0.8))
		prof.append(Vector2(rr * 0.4, y + rr * 1.6))
		y += rr * 1.9
	prof.append(Vector2(r * 0.1, y))
	prof.append(Vector2(0, h))
	lathe(prof, 6, at)


# A column: base, shaft and capital, from `at` up h, shaft radius r.
func column(at: Vector3, h: float, r: float, sides := 8) -> void:
	lathe([Vector2(r * 1.5, 0), Vector2(r * 1.5, h * 0.03), Vector2(r * 1.1, h * 0.06), Vector2(r, h * 0.08), Vector2(r * 0.88, h * 0.88),
			Vector2(r * 1.05, h * 0.9), Vector2(r * 0.95, h * 0.92), Vector2(r * 1.5, h * 0.97)], sides, at)
	box(at + Vector3(0, h * 0.985, 0), Vector3(r * 3.2, h * 0.03, r * 3.2))


# A ball (or an egg): radii along x, y and z.
func ball(c: Vector3, radii: Vector3, sides := 8, rings := 5) -> void:
	var prof := []
	for i in rings + 1:
		var a := -PI / 2 + PI * i / rings
		prof.append(Vector2(maxf(0.0, cos(a)), sin(a) * radii.y))
	(prof[0] as Vector2).x = 0.0
	prof[0] = Vector2(0.0, -radii.y)
	prof[rings] = Vector2(0.0, radii.y)
	lathe(prof, sides, c, false, 0.0, TAU, Vector2(radii.x, radii.z))


# A thin tube along a list of points.
func tube(pts: Array, r: float, sides := 5) -> void:
	for j in pts.size() - 1:
		var a: Vector3 = pts[j]
		var b: Vector3 = pts[j + 1]
		var dir := (b - a).normalized()
		var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.UP).normalized()
		var up := side.cross(dir).normalized()
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var o0 := side * cos(a0) + up * sin(a0)
			var o1 := side * cos(a1) + up * sin(a1)
			quad(a + o0 * r, b + o0 * r, b + o1 * r, a + o1 * r, o0 + o1, [o0, o0, o1, o1])


# --- Arches -----------------------------------------------------------------
static func _disc_exit(c: float, ox: float, r: float) -> float:
	var k := c * ox
	return k + sqrt(maxf(0.0, k * k - ox * ox + r * r))


# How far the opening reaches from its centre in direction (c, s).
static func _opening(kind: String, c: float, s: float, j: float, r: float, e: float, drop: float) -> float:
	var t_rect := 0.0
	if s < -1e-5:
		t_rect = drop / -s
		if absf(c) > 1e-5:
			t_rect = minf(t_rect, j / absf(c))
	elif s < 1e-5:
		t_rect = j
	var t_head := 0.0
	match kind:
		"pointed":
			if s >= -1e-5:
				t_head = minf(_disc_exit(c, -e, j + e), _disc_exit(c, e, j + e))
		"flat":
			t_head = 0.0
		_:
			t_head = r
	return maxf(t_rect, t_head)


# A wall panel with an arched opening. `o` is the bottom centre of its
# front face, which looks towards `yaw` (0: -Z, like a landmark's front); the
# panel is w wide, h high and d deep, behind its front. The opening is ow
# wide between its jambs and oh high, starting `sill` above the panel's foot.
# kind: "round", "horseshoe" (the Moorish arch, wider than its jambs),
# "pointed". `back`: also the face behind (a wall seen from both sides).
func arch(o: Vector3, yaw: float, w: float, h: float, d: float, ow: float, oh: float, kind := "round", sill := 0.0, back := true, segs := 14) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3.UP.cross(f)
	var j := ow / 2
	var r := j
	var e := 0.0
	var cy := sill + oh - r
	match kind:
		"horseshoe":
			r = j * 1.2
			cy = sill + oh - r
		"pointed":
			e = j * 0.5
			cy = sill + oh - sqrt((j + e) * (j + e) - e * e)
	cy = clampf(cy, sill + 0.01, h - 0.02)
	var drop := cy - sill
	var angles := []
	for i in segs + 1:
		angles.append(PI * i / segs)
	var a_br := atan2(-drop, j)
	angles.append_array([-PI / 2, a_br, PI - a_br, atan2(h - cy, w / 2), atan2(h - cy, -w / 2), atan2(-cy, w / 2), PI - atan2(-cy, w / 2)])
	if kind == "horseshoe":
		var alpha := acos(j / r)
		var extra := maxi(1, int(ceil(alpha / (PI / segs))))
		for i in extra:
			var a := alpha * (i + 1) / extra
			angles.append(-a)
			angles.append(PI + a)
	for i in angles.size():
		angles[i] = fposmod((angles[i] as float) + PI / 2, TAU) - PI / 2
	angles.sort()
	var pts := []
	var last := -10.0
	for a in angles:
		if a - last < 1e-4:
			continue
		last = a
		var c := cos(a)
		var s := sin(a)
		var t_panel := 1e9
		if c > 1e-5:
			t_panel = minf(t_panel, (w / 2) / c)
		if c < -1e-5:
			t_panel = minf(t_panel, (w / 2) / -c)
		if s > 1e-5:
			t_panel = minf(t_panel, (h - cy) / s)
		if s < -1e-5:
			t_panel = minf(t_panel, cy / -s)
		var t_open := minf(_opening(kind, c, s, j, r, e, drop), t_panel)
		var dir: Vector3 = right * c + Vector3.UP * s
		var centre := o + Vector3.UP * cy
		pts.append([centre + dir * t_open, centre + dir * t_panel, t_panel - t_open < 1e-3, s > -0.02 or t_open <= r + 1e-3 and kind == "horseshoe" and absf(c) * t_open > j + 1e-3, dir, Vector2(c * t_open, cy + s * t_open), Vector2(c * t_panel, cy + s * t_panel)])
	var deep := -f * d
	for k in pts.size():
		var a: Array = pts[k]
		var b: Array = pts[(k + 1) % pts.size()]
		var uv := [Vector2((a[5] as Vector2).x, -(a[5] as Vector2).y), Vector2((b[5] as Vector2).x, -(b[5] as Vector2).y), Vector2((b[6] as Vector2).x, -(b[6] as Vector2).y), Vector2((a[6] as Vector2).x, -(a[6] as Vector2).y)]
		quad(a[0], b[0], b[1], a[1], f, [], uv)
		if back:
			quad((a[0] as Vector3) + deep, (b[0] as Vector3) + deep, (b[1] as Vector3) + deep, (a[1] as Vector3) + deep, -f, [], uv)
		if a[2] and b[2]:
			continue
		var inward: Vector3 = (o + Vector3.UP * cy) - ((a[0] as Vector3) + (b[0] as Vector3)) / 2
		if a[3] and b[3] and kind != "pointed":
			var na: Vector3 = -(a[4] as Vector3)
			var nb: Vector3 = -(b[4] as Vector3)
			quad(a[0], b[0], (b[0] as Vector3) + deep, (a[0] as Vector3) + deep, inward, [na, nb, nb, na])
		else:
			quad(a[0], b[0], (b[0] as Vector3) + deep, (a[0] as Vector3) + deep, inward)


# A row of n arches side by side, centred on `o`, each bay `bay` wide.
func arcade(o: Vector3, yaw: float, n: int, bay: float, h: float, d: float, ow: float, oh: float, kind := "round", sill := 0.0, back := true, segs := 12) -> void:
	var right := Vector3.UP.cross(Vector3(-sin(yaw), 0, -cos(yaw)))
	for k in n:
		arch(o + right * (k - (n - 1) / 2.0) * bay, yaw, bay, h, d, ow, oh, kind, sill, back, segs)


# An arched window: the wall panel, and the dark behind it (added to `glass`).
func window(glass: Mason, o: Vector3, yaw: float, w: float, h: float, d: float, ow: float, oh: float, kind := "round", sill := 0.0, segs := 10) -> void:
	arch(o, yaw, w, h, d, ow, oh, kind, sill, false, segs)
	glass.backdrop(o + Vector3.UP * sill, yaw, ow * 1.2, oh, d * 0.96)


# A row of n arched windows, centred on `o`.
func windows(glass: Mason, o: Vector3, yaw: float, n: int, bay: float, h: float, d: float, ow: float, oh: float, kind := "round", sill := 0.0, segs := 10) -> void:
	var right := Vector3.UP.cross(Vector3(-sin(yaw), 0, -cos(yaw)))
	for k in n:
		window(glass, o + right * (k - (n - 1) / 2.0) * bay, yaw, bay, h, d, ow, oh, kind, sill, segs)


# A flat face set back in a wall (the dark of a window, a door, a lit
# gallery): w wide, h high, `depth` behind the front through `o`.
func backdrop(o: Vector3, yaw: float, w: float, h: float, depth: float) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3.UP.cross(f)
	var p := o - f * depth
	quad(p - right * w / 2, p + right * w / 2, p + right * w / 2 + Vector3.UP * h, p - right * w / 2 + Vector3.UP * h, f, [],
			[Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])


# --- Things a monument repeats ------------------------------------------------
# Stairs going up and back from the front edge `o` (its bottom centre),
# towards -`yaw`'s facing: n steps, each `rise` high and `tread` deep.
func stairs(o: Vector3, yaw: float, w: float, n: int, rise: float, tread: float, depth := 0.0) -> void:
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	if depth <= 0.0:
		depth = n * tread
	for k in n:
		var d := depth - k * tread
		box(o - f * (k * tread + d / 2) + Vector3.UP * (k + 0.5) * rise, Vector3(w, rise, d), yaw)


# Merlons along the top of a wall from a to b: each `w` wide, `h` high, `d`
# thick; stepped like the Maghreb's, or plain.
func merlons(a: Vector3, b: Vector3, w: float, h: float, d: float, stepped := true, gap := 0.0) -> void:
	var length := a.distance_to(b)
	if gap <= 0.0:
		gap = w * 0.7
	var n := maxi(1, int(floor((length + gap) / (w + gap))))
	var pitch := length / n
	var dir := (b - a).normalized()
	var yaw := atan2(-dir.z, dir.x)
	for k in n:
		var p := a + dir * (k + 0.5) * pitch
		if stepped:
			box(p + Vector3.UP * h * 0.3, Vector3(w, h * 0.6, d), yaw)
			box(p + Vector3.UP * h * 0.8, Vector3(w * 0.5, h * 0.4, d), yaw)
		else:
			box(p + Vector3.UP * h * 0.5, Vector3(w, h, d), yaw)


# A balustrade from a to b: a rail on balusters, between end posts.
func balustrade(a: Vector3, b: Vector3, h := 1.0, every := 0.5) -> void:
	var length := a.distance_to(b)
	var dir := (b - a).normalized()
	var yaw := atan2(-dir.z, dir.x)
	var mid := (a + b) / 2
	box(mid + Vector3.UP * (h - 0.07), Vector3(length, 0.14, 0.3), yaw)
	box(mid + Vector3.UP * 0.06, Vector3(length, 0.12, 0.3), yaw)
	var n := maxi(1, int(length / every))
	for k in n:
		box(a + dir * (k + 0.5) * length / n + Vector3.UP * h / 2, Vector3(0.16, h - 0.2, 0.16), yaw)
	for p in [a, b]:
		box(p + Vector3.UP * (h + 0.1) / 2, Vector3(0.34, h + 0.1, 0.34), yaw)


# A standing figure in a long robe, h tall (a statue); with `wings`, a
# winged Victory; `arm`: one arm raised.
func figure(at: Vector3, h: float, yaw := 0.0, wings := false, arm := false) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw), at))
	var r := h * 0.16
	lathe([Vector2(r * 1.25, 0), Vector2(r * 1.0, h * 0.3), Vector2(r * 0.8, h * 0.55), Vector2(r * 1.05, h * 0.72), Vector2(r * 0.9, h * 0.8), Vector2(r * 0.3, h * 0.84), Vector2(0, h * 0.84)], 7)
	ball(Vector3(0, h * 0.91, 0), Vector3(r * 0.52, h * 0.085, r * 0.56), 7, 4)
	for s in [-1.0, 1.0]:
		if arm and s > 0:
			tube([Vector3(s * r * 0.9, h * 0.76, 0), Vector3(s * r * 1.5, h * 0.95, -r * 0.3), Vector3(s * r * 1.6, h * 1.16, -r * 0.4)], r * 0.22, 5)
		else:
			tube([Vector3(s * r * 0.95, h * 0.76, 0), Vector3(s * r * 1.15, h * 0.55, -r * 0.2), Vector3(s * r * 0.8, h * 0.42, -r * 0.7)], r * 0.22, 5)
		if wings:
			var root := Vector3(s * r * 0.4, h * 0.72, r * 0.7)
			var tip := Vector3(s * r * 4.2, h * 1.18, r * 1.6)
			var low := Vector3(s * r * 2.6, h * 0.42, r * 1.4)
			var back := Vector3(s * r * 0.3, h * 0.45, r * 0.9)
			for o in [Vector3.BACK, Vector3.FORWARD]:
				tri(root, tip, low, o)
				tri(root, low, back, o)
	pop()


# A lion walking, `length` long, facing -Z turned by yaw (Oran's bronze lions).
func lion(at: Vector3, length: float, yaw := 0.0) -> void:
	push(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * length), at))
	ball(Vector3(0, 0.5, 0.08), Vector3(0.13, 0.15, 0.36), 8, 5)
	ball(Vector3(0, 0.6, -0.27), Vector3(0.17, 0.21, 0.17), 8, 5)
	ball(Vector3(0, 0.74, -0.42), Vector3(0.1, 0.11, 0.12), 7, 4)
	box(Vector3(0, 0.7, -0.54), Vector3(0.09, 0.08, 0.1))
	for s in [-1.0, 1.0]:
		ball(Vector3(s * 0.08, 0.85, -0.39), Vector3(0.03, 0.035, 0.025), 5, 3)
		taper(Vector3(s * 0.09, 0, -0.24 - s * 0.06), Vector2(0.07, 0.1), Vector2(0.09, 0.11), 0.46)
		taper(Vector3(s * 0.1, 0, 0.32 + s * 0.07), Vector2(0.07, 0.1), Vector2(0.1, 0.15), 0.46)
	tube([Vector3(0, 0.5, 0.4), Vector3(0, 0.36, 0.56), Vector3(0.03, 0.2, 0.6), Vector3(0.05, 0.16, 0.7)], 0.025, 5)
	ball(Vector3(0.05, 0.16, 0.72), Vector3(0.04, 0.04, 0.05), 5, 3)
	pop()


func is_empty() -> bool:
	return tris == 0


# Turns what was added into one mesh under `parent`.
func commit(parent: Node3D, mat: Material, shadows := true) -> MeshInstance3D:
	if tris == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- Materials ---------------------------------------------------------------
# Stone that is floodlit after dark (flood.gdshader): the photo material
# `tex` tinted `tint`; the floodlight goes from colour `low` at world height
# y0 through `mid` to `high` at y1. `from`: where the floodlights stand, as a
# direction in the city's space (none: all round); `fall`: how much of the
# light is left at the top.
static func flood(tex: String, tint: Color, y0: float, y1: float, low := WARM, mid := WARM, high := WARM, strength := 1.0, from := Vector3.ZERO, fall := 0.7) -> ShaderMaterial:
	var key := "flood%s|%s|%.1f|%.1f|%s|%s|%s|%s|%s|%s" % [tex, tint.to_html(), y0, y1, low.to_html(), mid.to_html(), high.to_html(), strength, from, fall]
	if not _mats.has(key):
		var spec: Array = Kit.REAL[tex]
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/flood.gdshader")
		m.set_shader_parameter("albedo_tex", load("res://assets/real/%s_diff.jpg" % tex))
		m.set_shader_parameter("normal_tex", load("res://assets/real/%s_nor.jpg" % tex))
		m.set_shader_parameter("arm_tex", load("res://assets/real/%s_arm.jpg" % tex))
		m.set_shader_parameter("tile", spec[0])
		m.set_shader_parameter("tint", (spec[1] as Color) * tint)
		m.set_shader_parameter("flood_from", from)
		m.set_shader_parameter("flood_fall", fall)
		m.set_shader_parameter("flood_low", low)
		m.set_shader_parameter("flood_mid", mid)
		m.set_shader_parameter("flood_high", high)
		m.set_shader_parameter("flood_y0", y0)
		m.set_shader_parameter("flood_y1", y1)
		m.set_shader_parameter("flood", strength)
		_mats[key] = m
	return _mats[key]


# A picture laid over the UVs (metres along walls): `tile` metres for one
# repeat. lit: "night", its *_night picture glows after dark; "self", the
# picture itself does, as if floodlit.
static func painted(name: String, tile := Vector2.ONE, lit := "", glow := 1.6, cutout := false, rough := 0.85) -> StandardMaterial3D:
	var key := "painted%s|%s|%s|%s|%s" % [name, tile, lit, glow, cutout]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Kit.tex(name)
		m.uv1_scale = Vector3(1.0 / tile.x, 1.0 / tile.y, 1.0)
		m.roughness = rough
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if cutout:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if lit != "":
			m.emission_enabled = true
			m.emission_texture = Kit.tex(name + "_night") if lit == "night" else m.albedo_texture
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			m.emission = Color.WHITE if lit == "night" else WARM
			m.emission_energy_multiplier = 0.0
			Kit.night[m] = glow
		_mats[key] = m
	return _mats[key]


# Plain paint that takes the mason's colours (bronze, wood, dark openings).
static func paint(rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "paint%s|%s" % [rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


# Where the ground is under a point of landmark `n` (in n's own space), as a
# height in n's space.
static func ground(b: CityBuilder, n: Node3D, x: float, z: float) -> float:
	var w := n.transform * Vector3(x, 0, z)
	return b.height_at(w.x, w.z) - n.position.y


# The world height of landmark n's own y.
static func world_y(n: Node3D, y := 0.0) -> float:
	return (n.global_position.y if n.is_inside_tree() else n.position.y) + y


# A point of landmark n in the city's space (for batches, palms, lamps).
static func world(n: Node3D, p: Vector3) -> Vector3:
	return n.transform * p


# A box people and cars cannot pass, turned any way (ramps, leaning walls).
static func solid(parent: Node3D, size: Vector3, xform: Transform3D) -> void:
	var body := parent.get_node_or_null("Solid") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		parent.add_child(body)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.transform = xform
	body.add_child(shape)


# A slope people can walk up, from the middle of its foot `a` to the middle
# of its top `b`, `width` wide (the collision of stairs).
static func ramp(parent: Node3D, a: Vector3, b: Vector3, width: float, thick := 0.6) -> void:
	var fwd := (b - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var nrm := side.cross(fwd).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
		side = -side
	solid(parent, Vector3(width, thick, a.distance_to(b)), Transform3D(Basis(nrm.cross(fwd), nrm, fwd), (a + b) / 2 - nrm * thick / 2))


# A round thing people and cars cannot pass (a terrace, a tower).
static func solid_round(parent: Node3D, radius: float, height: float, pos: Vector3) -> void:
	var body := parent.get_node_or_null("Solid") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		parent.add_child(body)
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	shape.position = pos
	body.add_child(shape)


# --- The flag ----------------------------------------------------------------
static func flag_material() -> ShaderMaterial:
	if not _mats.has("flag"):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/flag.gdshader")
		m.set_shader_parameter("flag_tex", Kit.tex("flag_dz"))
		_mats["flag"] = m
	return _mats["flag"]


# The flag's mesh: the pole stands at the origin, `height` tall, and the
# cloth flies towards +x from its top (it waves in flag.gdshader). With
# `hanging`, a short pole leans out from a wall towards -z and the flag hangs
# under it.
static func flag_mesh(height: float, hanging := false) -> ArrayMesh:
	var key := "flag%.1f%s" % [height, hanging]
	if _meshes.has(key):
		return _meshes[key]
	var m := Mason.new()
	var o := Vector3.ZERO     # the picture's top corner at the hoist
	var fly := Vector3.ZERO   # from the hoist to the free edge
	var down := Vector3.ZERO  # from the picture's top to its bottom
	var nrm := Vector3.BACK
	m.color = Color(0.78, 0.78, 0.76, 0.0)
	if hanging:
		var tip := Vector3(0, height * 0.6, -height * 0.8)
		m.tube([Vector3.ZERO, tip], 0.035, 5)
		m.color = Color(0.8, 0.66, 0.3, 0.0)
		m.ball(tip, Vector3.ONE * 0.08, 6, 3)
		o = tip * 0.97
		down = -tip * 0.62
		fly = Vector3.DOWN * down.length() * 1.5
		nrm = Vector3.RIGHT
	else:
		m.lathe([Vector2(0.07, 0), Vector2(0.05, height), Vector2(0, height)], 6)
		m.color = Color(0.8, 0.66, 0.3, 0.0)
		m.ball(Vector3(0, height + 0.08, 0), Vector3.ONE * 0.1, 6, 3)
		var w := clampf(height * 0.3, 1.2, 4.5)
		o = Vector3(0.06, height - 0.1, 0)
		fly = Vector3.RIGHT * w
		down = Vector3.DOWN * w * 2.0 / 3.0
	m.color = Color(1, 1, 1, 1)
	var nx := 12
	var ny := 4
	for i in nx:
		for j in ny:
			var q := []
			var uv := []
			for c in [Vector2(i, j + 1), Vector2(i + 1, j + 1), Vector2(i + 1, j), Vector2(i, j)]:
				var t := Vector2(c.x / nx, c.y / ny)
				q.append(o + fly * t.x + down * t.y)
				uv.append(t)
			m.quad(q[0], q[1], q[2], q[3], nrm, [], uv)
	_meshes[key] = m.st.commit()
	return _meshes[key]


# An Algerian flag on a pole `height` tall standing at `pos` (or, `hanging`,
# on a short pole leaning out from a facade at `pos`, towards the facade's
# front). `parent` is a node, or a Batch for many flags (then pos is in the
# city's space).
static func flag(parent: Variant, pos: Vector3, height := 8.0, yaw := 0.0, hanging := false) -> void:
	var mesh := flag_mesh(height, hanging)
	var x := Transform3D(Basis(Vector3.UP, yaw), pos)
	if parent is Batch:
		(parent as Batch).add("flag%.1f%s" % [height, hanging], mesh, flag_material(), x)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = flag_material()
	mi.transform = x
	(parent as Node3D).add_child(mi)


# --- Garlands -----------------------------------------------------------------
static func bulb_mesh() -> ArrayMesh:
	if not _meshes.has("bulb"):
		var m := Mason.new()
		m.ball(Vector3.ZERO, Vector3(0.5, 0.5, 0.5), 5, 3)
		_meshes["bulb"] = m.st.commit()
	return _meshes["bulb"]


static func _bulb(batch: Batch, p: Vector3, k: int, size: float) -> void:
	var c: Color = Kit.FLAG[k % 3]
	batch.add("bulb" + c.to_html(), bulb_mesh(), Kit.glow(c, 5.0, c), Transform3D(Basis.from_scale(Vector3.ONE * size), p))
	batch.set_range("bulb" + c.to_html(), 0.0, 260.0)


# A string of green, white and red bulbs from `from` to `to` (in the city's
# space), sagging in the middle; they glow at night.
static func garland(batch: Batch, from: Vector3, to: Vector3, sag := -1.0, every := 0.7, size := 0.16) -> void:
	var length := from.distance_to(to)
	if sag < 0.0:
		sag = length * 0.08
	var n := maxi(2, int(length / every))
	var last := from
	var wire := Kit.color(Color("#2a2a2a"), 0.7)
	var segs := clampi(int(length / 2.5), 2, 10)
	for i in segs:
		var t := float(i + 1) / segs
		var p := from.lerp(to, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t)
		var d := p - last
		var up := d.normalized()
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		batch.add("garland_wire", Kit.mesh("box"), wire, Transform3D(Basis(side * 0.025, d, side.cross(up) * 0.025), (p + last) / 2))
		last = p
	batch.set_range("garland_wire", 0.0, 120.0)
	for i in n:
		var t := (i + 0.5) / n
		_bulb(batch, from.lerp(to, t) - Vector3.UP * (sag * 4.0 * t * (1.0 - t) + size * 0.6), i, size)


# Bulbs of one colour every `every` metres along a line of points given in
# landmark n's own space (a bridge's cables), `lift` above it.
static func string_lights(batch: Batch, n: Node3D, pts: Array, c: Color, every := 1.5, size := 0.2, lift := 0.0) -> void:
	var key := "bulb" + c.to_html()
	var left := every / 2
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var d: Vector3 = (pts[i + 1] as Vector3) - a
		var length := d.length()
		while left < length:
			batch.add(key, bulb_mesh(), Kit.glow(c, 5.0, c), Transform3D(Basis.from_scale(Vector3.ONE * size), n.transform * (a + d * (left / length) + Vector3.UP * lift)))
			left += every
		left -= length
	batch.set_range(key, 0.0, 400.0)


# A palm trunk (or a post) wound in lights: green below, white, red on top,
# as on Oran's front de mer.
static func trunk_lights(batch: Batch, pos: Vector3, height := 6.0, radius := 0.42) -> void:
	var n := int(height / 0.11)
	for i in n:
		var t := float(i) / n
		var a := i * 0.9
		var p := pos + Vector3(cos(a) * radius, 0.8 + t * height, sin(a) * radius)
		_bulb(batch, p, int(t * 3.0), 0.13)


# --- Lights that come on after dark ---------------------------------------------
# A real light (no shadows) for a monument: use few (at most four each).
static func light(n: Node3D, pos: Vector3, c: Color, energy := 2.0, reach := 30.0, spot_to := Vector3.ZERO, angle := 40.0) -> void:
	var keeper := n.get_node_or_null("NightLights") as NightLights
	if keeper == null:
		keeper = NightLights.new()
		keeper.name = "NightLights"
		n.add_child(keeper)
	var l: Light3D
	if spot_to != Vector3.ZERO:
		var sp := SpotLight3D.new()
		sp.spot_range = reach
		sp.spot_angle = angle
		sp.spot_attenuation = 0.7
		l = sp
	else:
		var om := OmniLight3D.new()
		om.omni_range = reach
		om.omni_attenuation = 1.2
		l = om
	l.light_color = c
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.light_specular = 0.2
	l.position = pos
	keeper.add_child(l)
	if spot_to != Vector3.ZERO:
		l.look_at_from_position(pos, spot_to, Vector3.UP if absf((spot_to - pos).normalized().y) < 0.95 else Vector3.RIGHT)
	keeper.lights.append([l, energy])
