# What dresses a real city's streets, worked out from its street map when
# the city is built:
# - on the road: zebra crossings where streets meet, manhole covers, gutter
#   grates, patches of new tarmac, and the tram's rails in their bed (thin
#   meshes lying on the ground, street_marks.gdshader);
# - beside it: road signs at the crossings, benches and litter bins by the
#   lamps, bollards, and the tram's stops.
# `seats` keeps where the benches are, so people can sit on them.
class_name StreetDress
extends RefCounted

const CELL := 128.0      # the marks are drawn in squares this big
const SEEN := 220.0      # and seen from this far
const GAUGE := 1.435     # between a tram's rails
# pieces of street_marks.png: [column, row]
const COVER := [0, 0]
const GRATE := [1, 0]
const PATCH := [2, 1]
const SIGN_CROSSING := 2
const SIGN_STOP := 3
const SIGN_NO_PARKING := 4
const SIGN_GIVE_WAY := 5
const SIGN_BUS := 7

var city: RealCity
var seats := []          # Transform3D of each bench: -z is the way a sitter looks
var _cells := {}         # Vector2i -> the mesh being put together there
static var _meshes := {}
static var _mats := {}


# A number in [0, 1) for thing `n` and purpose `salt`, the same every time.
static func _rand(n: int, salt: int) -> float:
	return Facades.chance(n, salt, 0, 0, 77)


func build(c: RealCity) -> void:
	city = c
	_crossings()
	_covers()
	_tram()
	_by_the_lamps()
	_commit()


# --- on the road -----------------------------------------------------------------
func _part(p: Vector3) -> Dictionary:
	var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not _cells.has(key):
		_cells[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "i": PackedInt32Array()}
	return _cells[key]


# A rectangle lying on the ground: `half` metres each way along `along`
# from `centre`, and from `lat0` to `lat1` metres to its right. It follows
# the ground (a point every 2.5 m). `uv0` and `uv1` are the picture's
# corners (across, along).
func _lay(centre: Vector3, along: Vector3, half: float, lat0: float, lat1: float, kind: float, uv0: Vector2, uv1: Vector2) -> void:
	var right := along.cross(Vector3.UP)
	var nu := maxi(1, ceili((lat1 - lat0) / 2.5))
	var nv := maxi(1, ceili(half * 2.0 / 2.5))
	var part := _part(centre)
	var v: PackedVector3Array = part.v
	var base := v.size()
	for j in nv + 1:
		var tv := float(j) / nv
		for i in nu + 1:
			var tu := float(i) / nu
			var p := centre + along * lerpf(-half, half, tv) + right * lerpf(lat0, lat1, tu)
			p.y = city.surface_at(p.x, p.z)
			v.append(p)
			part.n.append(city.normal_at(p.x, p.z))
			part.uv.append(Vector2(lerpf(uv0.x, uv1.x, tu), lerpf(uv0.y, uv1.y, tv)))
			part.uv2.append(Vector2(kind, 0.0))
	for j in nv:
		for i in nu:
			var a := base + j * (nu + 1) + i
			var b := a + 1
			var c := a + nu + 1
			var d := c + 1
			for k in [a, c, d, a, d, b]:  # clockwise seen from above
				part.i.append(k)


# One piece of the picture, `size` metres (across, along).
func _piece(at: Vector3, along: Vector3, size: Vector2, cell: Array) -> void:
	var u0 := Vector2(cell[0], cell[1]) * Vector2(0.25, 0.5)
	_lay(at, along, size.y / 2, -size.x / 2, size.x / 2, 1.0, u0 + Vector2(0.004, 0.008), u0 + Vector2(0.246, 0.492))


# A band along a line of points, from lat0 to lat1 metres to its right.
func _band(pts: PackedVector3Array, lat0: float, lat1: float, kind: float) -> void:
	var s := 0.0
	for i in pts.size() - 1:
		var a := Vector3(pts[i].x, 0, pts[i].z)
		var b := Vector3(pts[i + 1].x, 0, pts[i + 1].z)
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		var dir := (b - a) / length
		var n := maxi(1, ceili(length / 3.0))
		for k in n:
			var mid := a.lerp(b, (k + 0.5) / n)
			var half := length / n / 2
			_lay(mid, dir, half + 0.02, lat0, lat1, kind, Vector2(0.0, s + k * 2 * half), Vector2(1.0, s + (k + 1) * 2 * half))
		s += length


func _crossings() -> void:
	var nodes: PackedVector3Array = city.graph.nodes
	var edges: Array = city.graph.edges
	var adj: Array = city.graph.adj
	for ni in nodes.size():
		var roads := []
		var widest := 0.0
		for ei in adj[ni]:
			var e: Dictionary = edges[ei]
			if e.walk or e.br:
				continue
			roads.append(ei)
			widest = maxf(widest, float(e.w))
		if roads.size() < 3:
			continue
		for ei in roads:
			var e: Dictionary = edges[ei]
			var w: float = e.w
			var length: float = e.len
			if w < 5.5 or length < 28.0 or e.k == "service" or _rand(ei * 2 + (1 if e.b == ni else 0), 1) > 0.78:
				continue
			var from_a: bool = e.a == ni
			var s := clampf(widest / 2 + 3.2, 5.0, length * 0.35)
			var got := RealCity.along(e, s if from_a else length - s)
			var at: Vector3 = got[0]
			var heading: Vector3 = got[1]
			var away := Vector3(heading.x, 0, heading.z).normalized() * (1.0 if from_a else -1.0)
			_lay(at, away, 1.6, -w / 2 + 0.35, w / 2 - 0.35, 0.0, Vector2(-w / 2 + 0.35, 0.0), Vector2(w / 2 - 0.35, 1.0))
			# who comes to the crossroads drives on the right: their sign
			# stands on their right, before the stripes, facing them
			var coming := -away
			var kerb := coming.cross(Vector3.UP) * (w / 2 + 0.75)
			var minor := w < widest - 0.5
			_sign(at + away * 2.6 + kerb, away, (SIGN_STOP if _rand(ei, 2) < 0.5 else SIGN_GIVE_WAY) if minor else SIGN_CROSSING)
			if w >= 8.0:
				for side: float in [-1.0, 1.0]:
					for k in 2:
						_put("bollard", at + away * (k * 3.2 - 1.6) + coming.cross(Vector3.UP) * side * (w / 2 + 0.3), 0.0, 70.0)


func _covers() -> void:
	var edges: Array = city.graph.edges
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		var w: float = e.w
		var length: float = e.len
		if e.walk or e.br or w < 4.5:
			continue
		var s := 9.0 + _rand(ei, 3) * 30.0
		var k := 0
		while s < length - 6.0:
			var got := RealCity.along(e, s)
			var at: Vector3 = got[0]
			var heading: Vector3 = got[1]
			var dir := Vector3(heading.x, 0, heading.z).normalized()
			var right := dir.cross(Vector3.UP)
			var r := _rand(ei * 31 + k, 4)
			if r < 0.45:
				_piece(at + right * (_rand(ei * 31 + k, 5) - 0.5) * w * 0.5, dir, Vector2(0.78, 0.78), COVER)
			elif r < 0.8:
				var side := 1.0 if _rand(ei * 31 + k, 6) < 0.5 else -1.0
				_piece(at + right * side * (w / 2 - 0.32), dir, Vector2(0.42, 0.62), GRATE)
			elif w >= 6.0:
				var size := Vector2(1.2 + _rand(ei * 31 + k, 7) * 1.6, 1.6 + _rand(ei * 31 + k, 8) * 2.6)
				_piece(at + right * (_rand(ei * 31 + k, 9) - 0.5) * (w - size.x - 0.6), dir, size, PATCH)
			s += 17.0 + _rand(ei * 31 + k, 10) * 26.0
			k += 1


func _tram() -> void:
	for line in city.tram_lines:
		var pts: PackedVector3Array = line
		_band(pts, -1.25, 1.25, 3.0)
		for side: float in [-1.0, 1.0]:
			_band(pts, side * GAUGE / 2 - 0.045, side * GAUGE / 2 + 0.045, 2.0)


func _commit() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/world/street_marks.gdshader")
	mat.set_shader_parameter("marks", Kit.tex("street_marks"))
	city._lamp_light(mat)
	for key in _cells:
		var part: Dictionary = _cells[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = part.v
		arrays[Mesh.ARRAY_NORMAL] = part.n
		arrays[Mesh.ARRAY_TEX_UV] = part.uv
		arrays[Mesh.ARRAY_TEX_UV2] = part.uv2
		arrays[Mesh.ARRAY_INDEX] = part.i
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "Marks_%d_%d" % [key.x, key.y]
		mi.mesh = mesh
		mi.material_override = mat
		mi.layers = RealCity.MAPPED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = SEEN
		mi.visibility_range_end_margin = 20.0
		city.add_child(mi)
	_cells.clear()


# --- beside the road ---------------------------------------------------------------
func _put(key: String, at: Vector3, yaw: float, seen: float, shadow := true) -> Transform3D:
	at.y = city.surface_at(at.x, at.z)
	var x := Transform3D(Basis(Vector3.UP, yaw), at)
	city.batch.add(key, mesh(key), null, x)
	city.batch.set_range(key, 0.0, seen)
	if not shadow:
		city.batch.no_shadow(key)
	return x


# A road sign on its post, its plate turned towards `facing`.
func _sign(at: Vector3, facing: Vector3, which: int) -> void:
	_put("sign%d" % which, at, atan2(facing.x, facing.z), 110.0)


func _by_the_lamps() -> void:
	var p := city._floats(city.map.props)
	var k := 0
	var n := 0
	while k < p.size():
		if int(p[k]) == 1:
			var pos := Vector3(p[k + 1], p[k + 2], p[k + 3])
			var yaw: float = p[k + 4]
			var to_road := Vector3(sin(yaw), 0, cos(yaw))
			var along := to_road.cross(Vector3.UP)
			var r := _rand(int(p[k + 5]) + n, 11)
			if r < 0.3:
				# a bench with its back to the houses, looking at the street
				var x := _put("bench", pos + along * 2.3 - to_road * 0.55, yaw, 90.0)
				seats.append(Transform3D(Basis(Vector3.UP, yaw + PI), x.origin + Vector3(0, 0.46, 0)))
			elif r < 0.52:
				_put("bin", pos - along * 1.1 - to_road * 0.2, yaw, 70.0)
			elif r < 0.6:
				_sign(pos + along * 3.0, along if _rand(n, 12) < 0.5 else -along, SIGN_NO_PARKING)
			n += 1
		k += 6
	# a shelter and its sign at each tram stop: every 420 m or so of line
	for line in city.tram_lines:
		var pts: PackedVector3Array = line
		var s := 0.0
		var next := 60.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var length := Vector2(b.x - a.x, b.z - a.z).length()
			while next < s + length:
				var dir := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
				var at := a.lerp(b, (next - s) / maxf(length, 0.01)) + dir.cross(Vector3.UP) * 2.9
				var x := _put("shelter", at, atan2(dir.z, -dir.x), 140.0)  # open towards the rails
				_sign(at + dir * 2.4, -dir, SIGN_BUS)
				seats.append(Transform3D(x.basis.rotated(Vector3.UP, PI), x.origin + x.basis * Vector3(0, 0.46, -0.35)))
				next += 420.0
			s += length


# --- the things themselves: one mesh each, a few dozen triangles -------------------
static func mesh(key: String) -> ArrayMesh:
	if _meshes.has(key):
		return _meshes[key]
	var m := Mason.new()
	var out: ArrayMesh
	match key:
		"bench":
			# slats of varnished wood on two cast-iron ends; it faces +z
			m.color = Color("#7a4a26")
			for i in 4:
				m.box(Vector3(0, 0.44, -0.16 + i * 0.115), Vector3(1.7, 0.035, 0.095))
			for i in 3:
				m.push(Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.6 + i * 0.13, -0.25 - i * 0.03)))
				m.box(Vector3.ZERO, Vector3(1.7, 0.1, 0.03))
				m.pop()
			m.color = Color("#1c2420")
			for side: float in [-0.72, 0.72]:
				m.box(Vector3(side, 0.21, -0.02), Vector3(0.05, 0.42, 0.42))
				m.box(Vector3(side, 0.62, -0.28), Vector3(0.05, 0.6, 0.05))
				m.box(Vector3(side, 0.6, 0.0), Vector3(0.05, 0.04, 0.44))
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.6))
		"bin":
			# a green litter bin on a post
			m.color = Color("#2c5a3c")
			m.lathe([Vector2(0.0, 0.42), Vector2(0.17, 0.42), Vector2(0.2, 0.95), Vector2(0.21, 0.95), Vector2(0.21, 0.98), Vector2(0.18, 0.98), Vector2(0.17, 0.5)], 10)
			m.color = Color("#20242a")
			m.drum(Vector3.ZERO, 0.035, 0.45, 6)
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.55, 0.2))
		"bollard":
			m.color = Color("#262a2c")
			m.lathe([Vector2(0.075, 0.0), Vector2(0.06, 0.7), Vector2(0.08, 0.74), Vector2(0.08, 0.8), Vector2(0.0, 0.86)], 8)
			m.color = Color("#d8d4c8")
			m.lathe([Vector2(0.064, 0.58), Vector2(0.062, 0.66)], 8)
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.5, 0.3))
		"shelter":
			# a tram stop: glass back, a thin roof, a bench; open towards +z
			m.color = Color("#2a3a44")
			for side: float in [-1.9, 1.9]:
				m.box(Vector3(side, 1.2, -0.7), Vector3(0.08, 2.4, 0.08))
				m.box(Vector3(side, 1.2, 0.55), Vector3(0.06, 2.4, 0.06))
			m.box(Vector3(0, 2.44, -0.05), Vector3(4.2, 0.08, 1.7))
			m.color = Color("#7a4a26")
			m.box(Vector3(0, 0.44, -0.4), Vector3(2.6, 0.05, 0.4))
			m.color = Color("#1c2420")
			for side: float in [-1.1, 1.1]:
				m.box(Vector3(side, 0.21, -0.4), Vector3(0.05, 0.42, 0.36))
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.5, 0.2))
			var glass := Mason.new()
			glass.color = Color(0.3, 0.42, 0.46, 0.2)
			glass.box(Vector3(0, 1.3, -0.7), Vector3(3.7, 1.9, 0.02))
			glass.st.commit(out)
			out.surface_set_material(1, _glass())
		"cafe_table":
			# a small round café table on one foot
			m.color = Color("#d9d4c8")
			m.lathe([Vector2(0.0, 0.74), Vector2(0.34, 0.74), Vector2(0.34, 0.71), Vector2(0.0, 0.71)], 12)
			m.color = Color("#2a2c2e")
			m.lathe([Vector2(0.03, 0.71), Vector2(0.03, 0.04), Vector2(0.2, 0.02), Vector2(0.2, 0.0)], 8)
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.45, 0.2))
		"cafe_chair":
			# a bistro chair; whoever sits on it looks towards +z
			m.color = Color("#b9a06a")
			m.box(Vector3(0, 0.44, 0), Vector3(0.4, 0.03, 0.4))
			m.box(Vector3(0, 0.74, -0.19), Vector3(0.38, 0.2, 0.025))
			m.color = Color("#2a2c2e")
			for leg in [Vector3(-0.18, 0.22, 0.18), Vector3(0.18, 0.22, 0.18)]:
				m.box(leg, Vector3(0.025, 0.44, 0.025))
			for leg in [Vector3(-0.18, 0.42, -0.19), Vector3(0.18, 0.42, -0.19)]:
				m.box(leg, Vector3(0.025, 0.84, 0.025))
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.55, 0.1))
		"parasol":
			# white canvas (tinted for each café) on a pole
			m.lathe([Vector2(1.25, 2.08), Vector2(0.0, 2.5)], 8, Vector3.ZERO, true)
			m.lathe([Vector2(1.25, 2.08), Vector2(1.25, 1.98)], 8, Vector3.ZERO, true)
			out = m.st.commit()
			var canvas := Mason.paint(0.9)
			out.surface_set_material(0, _both_sides(canvas))
			var pole := Mason.new()
			pole.drum(Vector3.ZERO, 0.025, 2.5, 6)
			pole.lathe([Vector2(0.22, 0.0), Vector2(0.22, 0.06), Vector2(0.0, 0.06)], 8)
			pole.st.commit(out)
			out.surface_set_material(1, Kit.color(Color("#3a3c3e"), 0.5, 0.4))
		_:
			# "sign<n>": a post and a plate showing piece n of the picture
			var which := int(key.trim_prefix("sign"))
			m.color = Color("#8a9096")
			m.drum(Vector3.ZERO, 0.03, 2.75, 6)
			m.box(Vector3(0, 2.4, -0.012), Vector3(0.62, 0.62, 0.012))
			out = m.st.commit()
			out.surface_set_material(0, Mason.paint(0.5, 0.6))
			var plate := Mason.new()
			var cell := Vector2(which % 4, which / 4) * Vector2(0.25, 0.5)
			plate.picture(Vector3(-0.34, 2.06, 0.0), Vector3(0.68, 0, 0), Vector3(0, 0.68, 0), Rect2(cell, Vector2(0.25, 0.5)))
			plate.st.commit(out)
			out.surface_set_material(1, _plate())
	_meshes[key] = out
	return out


# The same paint, seen from underneath too (a parasol's canvas).
static func _both_sides(m: StandardMaterial3D) -> StandardMaterial3D:
	if not _mats.has("both"):
		var two: StandardMaterial3D = m.duplicate()
		two.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["both"] = two
	return _mats["both"]


static func _plate() -> StandardMaterial3D:
	if not _mats.has("plate"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Kit.tex("street_marks")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.45
		_mats["plate"] = m
	return _mats["plate"]


static func _glass() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic = 0.3
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["glass"] = m
	return _mats["glass"]
