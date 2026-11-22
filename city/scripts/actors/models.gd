# Low-poly models built in code: cars (with Algerian plates), the minibus,
# the tram, and the people of the city. Each faces -Z.
class_name Models

const GLASS := Color("#24384a")
const TYRE := Color("#1c1f22")

# Car shapes: width, the side outline from the front bumper (-z) round to
# the rear (points [z, y], the front facing -z), the belt line where the
# windows start, and where the wheels sit (z, from the middle).
const SHAPES := {
	"petite": {"w": 1.72, "belt": 0.98, "axle": 1.25, "outline": [[-1.95, 0.32], [-1.95, 0.72], [-1.78, 0.86], [-0.95, 0.98], [-0.2, 1.47], [1.3, 1.45], [1.88, 1.06], [1.95, 0.76], [1.95, 0.32]]},
	"berline": {"w": 1.8, "belt": 0.98, "axle": 1.45, "outline": [[-2.25, 0.32], [-2.25, 0.74], [-2.02, 0.87], [-1.05, 0.98], [-0.38, 1.44], [0.78, 1.44], [1.48, 1.0], [2.16, 0.97], [2.25, 0.78], [2.25, 0.32]]},
	"taxi": {"w": 1.8, "belt": 0.98, "axle": 1.45, "outline": [[-2.25, 0.32], [-2.25, 0.74], [-2.02, 0.87], [-1.05, 0.98], [-0.38, 1.44], [0.78, 1.44], [1.48, 1.0], [2.16, 0.97], [2.25, 0.78], [2.25, 0.32]]},
	"suv": {"w": 1.95, "belt": 1.14, "axle": 1.45, "outline": [[-2.3, 0.38], [-2.3, 0.88], [-2.08, 1.06], [-1.22, 1.15], [-0.55, 1.8], [1.95, 1.78], [2.24, 1.22], [2.3, 0.92], [2.3, 0.38]]},
	"sport": {"w": 1.9, "belt": 0.86, "axle": 1.35, "outline": [[-2.2, 0.28], [-2.2, 0.6], [-1.92, 0.72], [-0.62, 0.86], [0.12, 1.2], [0.92, 1.18], [1.9, 0.9], [2.2, 0.76], [2.2, 0.28]]},
	"minibus": {"w": 2.2, "belt": 1.38, "axle": 2.35, "outline": [[-3.5, 0.38], [-3.5, 1.12], [-3.32, 1.38], [-3.02, 2.62], [3.4, 2.62], [3.5, 2.42], [3.5, 0.38]]},
}
static var _car_mats := {}


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return Kit.piece(parent, "box", Kit.at(pos, size), mat)


static func paint_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if not _car_mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.metallic = 0.45
		m.roughness = 0.32
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.clearcoat_roughness = 0.08
		_car_mats[key] = m
	return _car_mats[key]


static func glass_material() -> StandardMaterial3D:
	if not _car_mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.045, 0.055)
		m.metallic = 0.3
		m.roughness = 0.04
		_car_mats["glass"] = m
	return _car_mats["glass"]


# Adds triangle a b c facing n (Godot draws clockwise as the front).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for v in [[a, na], [b, nb], [c, nc]]:
		st.set_normal(n if v[1] == Vector3.ZERO else v[1])
		st.add_vertex(v[0])


# The body: its outline extruded across the car, the sides leaning in above
# the belt line; paint below and on the roof, glass for the windows.
static func _body(kind: String) -> ArrayMesh:
	var key := "body_" + kind
	if _car_mats.has(key):
		return _car_mats[key]
	var spec: Dictionary = SHAPES.get(kind, SHAPES.berline)
	var w: float = spec.w
	var belt: float = spec.belt
	var outline := PackedVector2Array()
	for p in spec.outline:
		outline.append(Vector2(p[0], p[1]))
	var top := 0.0
	for p in outline:
		top = maxf(top, p.y)
	var half := func(y: float) -> float:
		return w / 2 if y <= belt else lerpf(w / 2, w / 2 * 0.8, clampf((y - belt) / maxf(top - belt, 0.01), 0.0, 1.0))
	var paint := SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark := SurfaceTool.new()
	dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the sides: below the belt in paint; above it a window framed in paint
	var below := Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(-9, -1), Vector2(9, -1), Vector2(9, belt), Vector2(-9, belt)]))
	var above := Geometry2D.intersect_polygons(outline, PackedVector2Array([Vector2(-9, belt), Vector2(9, belt), Vector2(9, 9), Vector2(-9, 9)]))
	for side in [-1.0, 1.0]:
		var n := Vector3(side, 0, 0)
		for part in below:
			_side(paint, part, side, half, n)
		for part in above:
			var window := Geometry2D.offset_polygon(part, -0.07)
			_side(paint, part, side, half, n, 0.0)
			for wpoly in window:
				_side(glass, wpoly, side, half, n, 0.004)
	# round the outline: bonnet, windscreen, roof, rear window, boot, bumpers
	var count := outline.size()
	var centre := Vector2.ZERO
	for p in outline:
		centre += p
	centre /= count
	var normals := []
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var d := (b - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		if nrm.dot((a + b) / 2 - centre) < 0:
			nrm = -nrm
		normals.append(nrm)
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var nrm: Vector2 = normals[i]
		var bottom := a.y < 0.45 and b.y < 0.45
		var slope := absf(b.y - a.y) / maxf(absf(b.x - a.x), 0.001)
		var is_glass := (a.y + b.y) / 2 > belt + 0.05 and slope > 0.3 and not bottom
		var st: SurfaceTool = dark if bottom else (glass if is_glass else paint)
		# smooth across gentle bends
		var na: Vector2 = normals[(i - 1 + count) % count]
		var nb: Vector2 = normals[(i + 1) % count]
		var n0 := (nrm + na).normalized() if nrm.dot(na) > 0.75 else nrm
		var n1 := (nrm + nb).normalized() if nrm.dot(nb) > 0.75 else nrm
		var ha: float = half.call(a.y)
		var hb: float = half.call(b.y)
		var pa0 := Vector3(-ha, a.y, a.x)
		var pa1 := Vector3(ha, a.y, a.x)
		var pb0 := Vector3(-hb, b.y, b.x)
		var pb1 := Vector3(hb, b.y, b.x)
		var nn := Vector3(0, nrm.y, nrm.x)
		var nv0 := Vector3(0, n0.y, n0.x)
		var nv1 := Vector3(0, n1.y, n1.x)
		_tri(st, pa0, pa1, pb1, nn, nv0, nv0, nv1)
		_tri(st, pa0, pb1, pb0, nn, nv0, nv1, nv1)
	var mesh := paint.commit()
	glass.commit(mesh)
	dark.commit(mesh)
	mesh.surface_set_material(1, glass_material())
	mesh.surface_set_material(2, Kit.color(Color("#141618"), 0.9))
	_car_mats[key] = mesh
	return mesh


# A parked car in one mesh, to be drawn many times: the body (its paint takes
# each copy's colour), glass, underside and four wheels.
static func parked(kind: String) -> ArrayMesh:
	var key := "parked_" + kind
	if _car_mats.has(key):
		return _car_mats[key]
	var body := _body(kind)
	var mesh := ArrayMesh.new()
	for si in body.get_surface_count():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.surface_get_arrays(si))
	if not _car_mats.has("parked_paint"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.metallic = 0.45
		m.roughness = 0.32
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.clearcoat_roughness = 0.08
		_car_mats["parked_paint"] = m
	mesh.surface_set_material(0, _car_mats["parked_paint"])
	mesh.surface_set_material(1, glass_material())
	mesh.surface_set_material(2, Kit.color(Color("#141618"), 0.9))
	var spec: Dictionary = SHAPES.get(kind, SHAPES.berline)
	var w: float = spec.w
	var axle: float = spec.axle
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 10
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var c := Vector3(x * (w / 2 - 0.12), 0.34, z * axle)
			for i in sides:
				var a0 := TAU * i / sides
				var a1 := TAU * (i + 1) / sides
				var p0 := Vector3(0, sin(a0), cos(a0)) * 0.34
				var p1 := Vector3(0, sin(a1), cos(a1)) * 0.34
				var out := Vector3(x * 0.12, 0, 0)
				_tri(st, c + out, c + out + p0, c + out + p1, Vector3(x, 0, 0))
				_tri(st, c + out + p0, c - out + p0, c - out + p1, (p0 + p1).normalized())
				_tri(st, c + out + p0, c - out + p1, c + out + p1, (p0 + p1).normalized())
	st.commit(mesh)
	mesh.surface_set_material(3, Kit.color(TYRE, 0.85))
	_car_mats[key] = mesh
	return mesh


# One side of the body: a flat polygon (z, y) at x = ±half(y), pushed out a
# little (`out`) for windows so they sit on the frame.
static func _side(st: SurfaceTool, poly: PackedVector2Array, side: float, half: Callable, n: Vector3, out := 0.0) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	for k in range(0, tris.size(), 3):
		var pts := []
		for j in 3:
			var p := poly[tris[k + j]]
			pts.append(Vector3(side * (half.call(p.y) + out), p.y, p.x))
		_tri(st, pts[0], pts[1], pts[2], n)


# A car: a shaped body in glossy paint with glass all round, four wheels
# (returned so they can spin), lights that come on at night, and a plate
# "12345 116 16".
static func car(kind: String, paint: Color, plate: String, rnd: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var spec: Dictionary = SHAPES.get(kind, SHAPES.berline)
	var w: float = spec.w
	var outline: Array = spec.outline
	var l: float = absf(outline[0][0]) * 2
	var body := MeshInstance3D.new()
	body.mesh = _body(kind)
	body.set_surface_override_material(0, paint_material(paint))
	root.add_child(body)
	if kind == "taxi":
		# Algiers' yellow taxis: a dark stripe and the roof sign
		_box(root, Vector3(w + 0.02, 0.12, l * 0.86), Vector3(0, 0.7, 0), Kit.color(Color("#2f3f47"), 0.5))
		_box(root, Vector3(0.7, 0.2, 0.32), Vector3(0, 1.54, 0.2), Kit.glow(Color("#ffe9a0"), 2.0, Color("#fff4cc")))
	if kind == "minibus":
		_box(root, Vector3(w + 0.02, 0.26, l * 0.97), Vector3(0, 0.82, 0), Kit.color(Color("#2bb3b0"), 0.4))
	var wheels := []
	var axle: float = spec.axle
	for x in [-1, 1]:
		for z in [-1, 1]:
			var wheel := Node3D.new()
			wheel.position = Vector3(x * (w / 2 - 0.12), 0.34, z * axle)
			root.add_child(wheel)
			Kit.piece(wheel, "cyl", Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(0.68, 0.24, 0.68)), Vector3.ZERO), Kit.color(TYRE, 0.85))
			Kit.piece(wheel, "cyl", Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(0.4, 0.26, 0.4)), Vector3.ZERO), Kit.color(Color("#c4c8cc"), 0.25, 0.9))
			wheels.append(wheel)
	root.set_meta("wheels", wheels)
	var front: Array = outline[1]
	var back: Array = outline[outline.size() - 2]
	for x in [-1, 1]:
		_box(root, Vector3(0.38, 0.13, 0.08), Vector3(x * (w / 2 - 0.3), front[1] - 0.06, -l / 2 + 0.02), Kit.glow(Color("#fff6d8"), 3.0, Color("#eef2f4")))
		_box(root, Vector3(0.34, 0.13, 0.08), Vector3(x * (w / 2 - 0.28), back[1] - 0.06, l / 2 - 0.02), Kit.glow(Color("#ff2030"), 2.0, Color("#a8202a")))
	_plate(root, plate, Vector3(0, 0.5, l / 2 + 0.03), 0.0)
	_plate(root, plate, Vector3(0, 0.5, -l / 2 - 0.03), PI)
	return root


static func _plate(root: Node3D, text: String, pos: Vector3, yaw: float) -> void:
	_box(root, Vector3(0.62, 0.15, 0.02), pos, Kit.color(Color("#f4f4f2"), 0.5))
	var l := Label3D.new()
	l.text = text
	l.font_size = 28
	l.pixel_size = 0.0045
	l.modulate = Color("#1c1f22")
	l.outline_size = 0
	l.position = pos + Vector3(0, 0, 0.012 if yaw == 0.0 else -0.012)
	l.rotation.y = yaw
	root.add_child(l)


# An Algerian plate: serial, type and year, wilaya.
static func plate(city_code: String, rnd: RandomNumberGenerator) -> String:
	return "%05d %d%02d %s" % [rnd.randi_range(10000, 99999), rnd.randi_range(1, 2), rnd.randi_range(5, 24), city_code]


# The tram: three white cars with a red band, as in Algiers and Oran.
static func tram() -> Node3D:
	var root := Node3D.new()
	var white := Kit.color(Color("#f2f2ee"), 0.4)
	for k in 3:
		var z := (k - 1) * 10.5
		_box(root, Vector3(2.6, 3.0, 10), Vector3(0, 1.9, z), white)
		_box(root, Vector3(2.62, 1.2, 9.4), Vector3(0, 2.3, z), Kit.glow(Color("#ffe8c0"), 1.0, GLASS))
		_box(root, Vector3(2.64, 0.35, 10.02), Vector3(0, 0.8, z), Kit.color(Color("#d21f34")))
	_box(root, Vector3(1.8, 0.1, 6), Vector3(0, 3.7, 0), Kit.color(Color("#7a7e82"), 0.3, 0.8))
	return root


# --- People ---------------------------------------------------------------
const SKIN := [Color("#e9c3a0"), Color("#d8a77f"), Color("#b98560"), Color("#8f5f40")]


# A person: legs and arms that swing (returned in meta "limbs"), dressed in
# one of the outfits seen on the streets.
static func person(rnd: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var skin := Kit.color(SKIN[rnd.randi() % SKIN.size()], 0.8)
	var outfit := rnd.randi() % 6
	var top: Color
	var legs: Color
	var long_robe := false
	var head_cover := Color(0, 0, 0, 0)
	var cap := false
	match outfit:
		0:  # white tracksuit with dark stripes and a cap
			top = Color("#f2f2f0")
			legs = Color("#f2f2f0")
			cap = true
		1:  # maroon polo and white trousers
			top = Color("#7e2a3a")
			legs = Color("#f0efea")
		2:  # light blue tracksuit
			top = Color("#7fb6d8")
			legs = Color("#7fb6d8")
			cap = rnd.randf() < 0.5
		3:  # white djellaba
			top = Color("#f1ece0")
			legs = Color("#f1ece0")
			long_robe = true
		4:  # long dress and hijab
			top = [Color("#3d5a7a"), Color("#7a3d5a"), Color("#4f6b4f"), Color("#2f3438")][rnd.randi() % 4]
			legs = top
			long_robe = true
			head_cover = [Color("#e8d8c8"), Color("#c8a0a8"), Color("#a8c0d8"), Color("#f0f0ee")][rnd.randi() % 4]
		_:  # jacket and jeans
			top = [Color("#2f3438"), Color("#5a4a3a"), Color("#3a4f6a")][rnd.randi() % 3]
			legs = Color("#33465e")
	var limbs := []
	for s in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(s * 0.11, 0.9, 0)
		root.add_child(hip)
		Kit.piece(hip, "box", Kit.at(Vector3(0, -0.45, 0), Vector3(0.16, 0.9, 0.18)), Kit.fabric(legs))
		Kit.piece(hip, "box", Kit.at(Vector3(0, -0.86, -0.05), Vector3(0.14, 0.1, 0.28)), Kit.color(Color("#f4f4f4") if outfit < 3 else Color("#2a2a2a"), 0.7))
		limbs.append(hip)
	if long_robe:
		Kit.piece(root, "cone", Kit.at(Vector3(0, 0.85, 0), Vector3(0.62, 1.4, 0.5)), Kit.fabric(top))
	Kit.piece(root, "box", Kit.at(Vector3(0, 1.22, 0), Vector3(0.44, 0.62, 0.26)), Kit.fabric(top))
	if outfit == 0:
		for s in [-1, 1]:
			Kit.piece(root, "box", Kit.at(Vector3(s * 0.23, 1.22, 0), Vector3(0.02, 0.62, 0.27)), Kit.color(Color("#2f3438")))
	for s in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(s * 0.28, 1.48, 0)
		root.add_child(shoulder)
		Kit.piece(shoulder, "box", Kit.at(Vector3(0, -0.3, 0), Vector3(0.12, 0.6, 0.14)), Kit.fabric(top))
		Kit.piece(shoulder, "sphere", Kit.at(Vector3(0, -0.62, 0), Vector3(0.11, 0.11, 0.11)), skin)
		limbs.append(shoulder)
	Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.72, 0), Vector3(0.28, 0.32, 0.28)), skin)
	if head_cover.a > 0:
		Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.74, 0.02), Vector3(0.33, 0.37, 0.33)), Kit.fabric(head_cover))
		Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.71, -0.06), Vector3(0.24, 0.27, 0.2)), skin)
	elif cap:
		Kit.piece(root, "dome", Kit.at(Vector3(0, 1.8, 0), Vector3(0.3, 0.26, 0.3)), Kit.color(Color("#f2f2f0"), 0.8))
		Kit.piece(root, "box", Kit.at(Vector3(0, 1.82, -0.17), Vector3(0.22, 0.03, 0.14)), Kit.color(Color("#f2f2f0"), 0.8))
	else:
		Kit.piece(root, "dome", Kit.at(Vector3(0, 1.78, 0.01), Vector3(0.29, 0.22, 0.29)), Kit.color(Color("#1f1a16"), 0.9))
	root.set_meta("limbs", limbs)
	return root


static func walk(model: Node3D, phase: float, amount: float) -> void:
	var limbs: Array = model.get_meta("limbs")
	var swing := sin(phase) * 0.6 * amount
	limbs[0].rotation.x = swing
	limbs[1].rotation.x = -swing
	limbs[2].rotation.x = -swing * 0.8
	limbs[3].rotation.x = swing * 0.8
