# The city's buildings, made to look real.
#
# Each building has a body (a box drawn by building.gdshader: plaster,
# windows, shutters, shops and signs, all worked out in the shader) set back
# from its lot by RECESS. On the sides that face a street, real geometry
# stands in front of it: piers between the windows, sills and lintels (so
# every window has depth and casts shadows), ledges between floors,
# balconies with wrought-iron railings, open shutters folded against the
# wall or swung out, air conditioners, and awnings over the shops. That
# geometry goes into a "near" batch, which the city shows only close by,
# a block at a time. The shader and this file use the same hash (chance()),
# so both agree on every window.
class_name Facades

const FLOOR_H := 3.2
const GROUND_H := 4.2
const RECESS := 0.25
const BAY := 3.1
const M32 := 0xFFFFFFFF

# How each city builds. wall: photo material; tints: wall colours;
# shutter: up to three shutter colours; balcony: each | haussmann | few |
# bands | none.
const STYLES := {
	"alger": {"top": 0, "wall": "stucco", "tints": [Color("#f6f4ee"), Color("#efece4"), Color("#f4f0e6"), Color("#e6e4de"), Color("#f2eee2")],
		"shutter": [Color("#2f6fb0"), Color("#3f82c4"), Color("#f0f0ec")], "frame": Color("#f6f6f2"), "balcony": "each"},
	"oran": {"top": 1, "wall": "plaster", "tints": [Color("#f0e2c4"), Color("#e9d4ac"), Color("#f4e9d2"), Color("#e6cda2"), Color("#f2e4c8")],
		"shutter": [Color("#3d6b4f"), Color("#567a46"), Color("#7a5a3a")], "frame": Color("#f6efe0"), "balcony": "haussmann", "arch": true},
	"constantine": {"top": 1, "wall": "plaster_dirty", "tints": [Color("#e2ccaa"), Color("#d6bf98"), Color("#ead9bc")],
		"shutter": [Color("#6b4a2f"), Color("#4f6b4a"), Color("#7a3b2e")], "frame": Color("#ece0c8"), "balcony": "few", "arch": true},
	"bejaia": {"top": 0, "wall": "stucco", "tints": [Color("#f8f6f0"), Color("#f2efe6"), Color("#f6f1e4")],
		"shutter": [Color("#3f8a5b"), Color("#2f6fb0"), Color("#3f8a5b")], "frame": Color("#ffffff"), "balcony": "each"},
	"casbah": {"wall": "whitewash", "tints": [Color("#f6f4ee"), Color("#ece9e0"), Color("#e8eef4"), Color("#f0ece4")],
		"shutter": [Color("#2f6fb0")], "frame": Color("#6a4a2a"), "balcony": "none", "small": true, "shops": false},
	"glass": {"wall": "concrete", "tints": [Color("#c6ccd2"), Color("#d4d8dc")], "shutter": [Color("#888888")],
		"frame": Color("#8f989f"), "balcony": "none", "modern": true},
	"depot": {"top": 3, "wall": "concrete", "tints": [Color("#d6d2c8"), Color("#c4c8cc"), Color("#dcd0b8"), Color("#b8c4cc")], "shutter": [Color("#6a7278")],
		"frame": Color("#5a6066"), "balcony": "none", "small": true, "shops": false},
	"hotel": {"wall": "stucco", "tints": [Color("#f6f6f4")], "shutter": [Color("#f0f0f0")], "frame": Color("#e4e4e2"),
		"balcony": "bands", "modern": true, "shops": false},
}

# The styles in the order tools/osm_cities.py numbers them.
const STYLE_NAMES := ["alger", "oran", "constantine", "bejaia", "casbah", "glass", "hotel", "depot"]

static var _mats := {}
static var _meshes := {}
# The height of the ground at (x, z) in the city being built, for what is
# stood on the pavement in front of a wall (a real city sets it; without,
# things stand at the building's foot).
static var ground_at := Callable()


# --- The shared hash ----------------------------------------------------------
static func _mix(x: int) -> int:
	x &= M32
	x ^= x >> 16
	x = (x * 0x7feb352d) & M32
	x ^= x >> 15
	x = (x * 0x846ca68b) & M32
	x ^= x >> 16
	return x


# A number in [0, 1) for one window (or shop: floor -1) and one purpose
# (salt): 1 shutters, 2 light at night, 3 curtain, 5 air conditioner,
# 6 dish, 7 balcony, 9 casbah window, 11 shop kind, 12 sign.
static func chance(b: int, face: int, bay_i: int, floor_i: int, salt: int) -> float:
	var k := ((b * 73856093) & M32) ^ ((face * 19349663) & M32) ^ (((bay_i + 64) * 83492791) & M32) \
			^ (((floor_i + 8) * 2654435761) & M32) ^ ((salt * 97531) & M32)
	return float(_mix(k) & 0xFFFFFF) / 16777216.0


# --- Materials and meshes -------------------------------------------------------
static func style(name: String) -> Dictionary:
	return STYLES.get(name, STYLES.alger)


static func _fill(m: ShaderMaterial, st: Dictionary, no_shops: bool) -> void:
	var wall: String = st.wall
	m.set_shader_parameter("wall_albedo", load("res://assets/real/%s_diff.jpg" % wall))
	m.set_shader_parameter("wall_normal", load("res://assets/real/%s_nor.jpg" % wall))
	m.set_shader_parameter("wall_arm", load("res://assets/real/%s_arm.jpg" % wall))
	m.set_shader_parameter("wall_tile", Kit.REAL[wall][0])
	m.set_shader_parameter("kit_albedo", Kit.tex("facade_albedo"))
	m.set_shader_parameter("kit_detail", Kit.tex("facade_detail"))
	m.set_shader_parameter("kit_mask", Kit.tex("facade_mask"))
	m.set_shader_parameter("top_kind", float(st.get("top", 2)))
	m.set_shader_parameter("signs", Kit.tex("signs"))
	m.set_shader_parameter("signs_lit", Kit.tex("signs_night"))
	var sh: Array = st.shutter
	m.set_shader_parameter("shutter_a", sh[0])
	m.set_shader_parameter("shutter_b", sh[mini(1, sh.size() - 1)])
	m.set_shader_parameter("shutter_c", sh[mini(2, sh.size() - 1)])
	m.set_shader_parameter("frame_color", st.frame)
	m.set_shader_parameter("arch", 1.0 if st.get("arch", false) else 0.0)
	m.set_shader_parameter("shutters", 0.0 if st.get("modern", false) or st.get("small", false) else 1.0)
	m.set_shader_parameter("shops", 1.0 if st.get("shops", true) and not no_shops else 0.0)
	m.set_shader_parameter("modern", 1.0 if st.get("modern", false) else 0.0)
	m.set_shader_parameter("small", 1.0 if st.get("small", false) else 0.0)
	m.set_shader_parameter("ground_h", GROUND_H)
	m.set_shader_parameter("floor_h", FLOOR_H)
	m.set_shader_parameter("bay", BAY)


# The material of instanced box buildings (building.gdshader).
static func shell_material(name: String, no_shops := false) -> ShaderMaterial:
	var key := "shell_" + name + ("_upper" if no_shops else "")
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/building.gdshader")
		_fill(m, style(name), no_shops)
		_mats[key] = m
	return _mats[key]


# The material of a real city's baked buildings (shell.gdshader).
static func city_material(name: String, tiles := false) -> ShaderMaterial:
	var key := "city_%s_%s" % [name, tiles]
	if not _mats.has(key):
		var st := style(name)
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/shell.gdshader")
		_fill(m, st, false)
		var tints: Array = st.tints
		var five := PackedColorArray()
		for i in 5:
			five.append(tints[i % tints.size()])
		m.set_shader_parameter("tints", five)
		m.set_shader_parameter("roof_tiles", 1.0 if tiles else 0.0)
		m.set_shader_parameter("recess", 0.22)
		m.set_shader_parameter("night_glow", 0.35 if st.get("modern", false) else 1.0)
		_mats[key] = m
	return _mats[key]


# One street wall of a real city's building: 14 numbers baked by
# tools/osm_city.py, starting at w[o]: its two ends (left, then right, seen
# from the street), the building's foot and height, its ground floor's height
# and how many floors above, style, tint, shutter colour, building number,
# wall number, and whether it has shops. Adds its close-up details to `near`.
# `seats` (an Array, if given) gets a Transform3D for each café chair put out:
# its origin on the seat, -z the way a sitter looks.
static func wall(near: Batch, w: PackedFloat32Array, o: int, seats = null) -> void:
	var left := Vector2(w[o], w[o + 1])
	var right := Vector2(w[o + 2], w[o + 3])
	var length := left.distance_to(right)
	if length < 0.5:
		return
	var d := (right - left) / length
	var id := int(w[o + 11])
	var f := {"face": int(w[o + 12]), "o": left, "d": d, "n": Vector2(-d.y, d.x), "len": length}
	var st := style(STYLE_NAMES[int(w[o + 8]) % STYLE_NAMES.size()])
	var tints: Array = st.tints
	var shutters: Array = st.shutter
	var rnd := RandomNumberGenerator.new()
	rnd.seed = id * 7919 + int(w[o + 12])
	_face(near, f, w[o + 4], w[o + 6], int(w[o + 7]), st, tints[int(w[o + 9]) % tints.size()], shutters[mini(int(w[o + 10]), shutters.size() - 1)],
			id, Kit.surface(st.wall), rnd, w[o + 13] > 0.5, false, seats)


static func _std(key: String, setup: Callable) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		setup.call(m)
		_mats[key] = m
	return _mats[key]


static func iron_material() -> StandardMaterial3D:
	return _std("iron", func(m: StandardMaterial3D) -> void:
		m.albedo_texture = Kit.tex("ironwork")
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.metallic = 0.5
		m.roughness = 0.55)


static func shutter_material() -> StandardMaterial3D:
	return _std("shutter", func(m: StandardMaterial3D) -> void:
		m.albedo_texture = Kit.tex("shutter")
		m.normal_enabled = true
		m.normal_texture = Kit.tex("shutter_nor")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.62)


static func awning_material() -> StandardMaterial3D:
	return _std("awning", func(m: StandardMaterial3D) -> void:
		m.albedo_texture = Kit.tex("awning")
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9)


static func ac_material() -> StandardMaterial3D:
	return _std("ac", func(m: StandardMaterial3D) -> void:
		m.albedo_texture = Kit.tex("ac")
		m.roughness = 0.5)


static func plain(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	return _std("plain" + c.to_html() + str(rough) + str(metal), func(m: StandardMaterial3D) -> void:
		m.vertex_color_use_as_albedo = false
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal)


# A hipped roof of unit size: eaves at y 0 around [-0.5, 0.5]², ridge at y 1.
static func roof_mesh() -> Mesh:
	if not _meshes.has("hip"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := Vector3(-0.5, 0, -0.5)
		var b := Vector3(0.5, 0, -0.5)
		var c := Vector3(0.5, 0, 0.5)
		var d := Vector3(-0.5, 0, 0.5)
		var r0 := Vector3(-0.2, 1, 0)
		var r1 := Vector3(0.2, 1, 0)
		for tri in [[a, r1, r0], [a, b, r1], [b, c, r1], [c, r0, r1], [c, d, r0], [d, a, r0]]:
			for v in tri:
				st.add_vertex(v)
		st.generate_normals()
		_meshes["hip"] = st.commit()
	return _meshes["hip"]


static func dish_mesh() -> Mesh:
	if not _meshes.has("dish"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 0.25
		s.is_hemisphere = true
		s.radial_segments = 8
		s.rings = 2
		_meshes["dish"] = s
	return _meshes["dish"]


# --- A building -------------------------------------------------------------------
# lot: the building's footprint (x, z); floors: all of them, the ground
# floor included; street: for faces 0 (+z), 1 (-z), 2 (+x), 3 (-x), whether
# it faces a street and gets the close-up details. `far` holds what is always
# drawn, `near` the close-up details. `tiles`: a red-tiled hipped roof.
static func building(far: Batch, near: Batch, solid: Node3D, lot: Rect2, floors: int, style_name: String, id: int,
		street := [true, true, true, true], base_y := 0.0, tiles := false, no_shops := false) -> float:
	var st := style(style_name)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = id * 7919 + 17
	var tints: Array = st.tints
	var tint: Color = tints[rnd.randi() % tints.size()]
	var sh_i := rnd.randi() % (st.shutter as Array).size()
	var shutter_color: Color = st.shutter[sh_i]
	var shops: bool = st.get("shops", true) and not no_shops
	var g := GROUND_H if shops else 0.0
	var ups := maxi(1, floors - (1 if shops else 0))
	var h := g + ups * FLOOR_H + 0.05
	var c := lot.get_center()
	var body := Vector3(lot.size.x - 2 * RECESS, h, lot.size.y - 2 * RECESS)
	far.add("shell_" + style_name + ("_upper" if no_shops else ""), Kit.mesh("box"), shell_material(style_name, no_shops), Transform3D(Basis.from_scale(body), Vector3(c.x, base_y + h / 2, c.y)),
			tint, Color(id % 2048, sh_i, 0, 0))
	Kit.add_collision(solid, Vector3(lot.size.x, h, lot.size.y), Vector3(c.x, base_y + h / 2, c.y))
	var wall_mat := Kit.surface(st.wall)
	_roof(far, lot, base_y + h, wall_mat, tint, tiles, rnd, st.get("modern", false))
	for f in _faces(c, body):
		if street[f.face]:
			_face(near, f, base_y, g, ups, st, tint, shutter_color, id, wall_mat, rnd)
	return h


# A seafront building of Algiers: arcades two floors high along its -z side,
# with a gallery of shops behind them, and the floors above flush with the
# street. Its arches and piers are always drawn; you can walk the gallery.
const ARCADE_H := GROUND_H + FLOOR_H


static func arcade_building(far: Batch, near: Batch, solid: Node3D, lot: Rect2, floors: int, style_name: String, id: int,
		street := [false, true, false, false], gallery := 4.0) -> void:
	var st := style(style_name)
	var lower := Rect2(lot.position + Vector2(0, gallery), lot.size - Vector2(0, gallery))
	building(far, near, solid, lower, 2, style_name, id, [false, true, street[2], street[3]])
	building(far, near, solid, lot, maxi(1, floors - 2), style_name, id + 1, street, ARCADE_H, false, true)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = id
	var tints: Array = st.tints
	var tint: Color = tints[rnd.randi() % tints.size()]
	var mat := Kit.surface(st.wall)
	var n_bays := maxi(1, int(round(lot.size.x / 6.2)))
	var bay_w := lot.size.x / n_bays
	var pier := 1.1
	var depth := 0.9
	var z0 := lot.position.y
	for k in n_bays + 1:
		var x := lot.position.x + k * bay_w
		var w := pier * (0.5 if k == 0 or k == n_bays else 1.0)
		var cx := x + (w / 2 if k == 0 else (-w / 2 if k == n_bays else 0.0))
		far.add("wall", Kit.mesh("box"), mat, Transform3D(Basis.from_scale(Vector3(w, ARCADE_H, depth)), Vector3(cx, ARCADE_H / 2, z0 + depth / 2)), tint)
		Kit.add_collision(solid, Vector3(w, ARCADE_H, depth), Vector3(cx, ARCADE_H / 2, z0 + depth / 2))
	for k in n_bays:
		var span := bay_w - pier
		var cx := lot.position.x + (k + 0.5) * bay_w
		var top := 0.5 + ARCH_BAND
		far.add("arch", arch_mesh(), mat, Transform3D(Basis(Vector3.RIGHT * span, Vector3.UP * span, Vector3.BACK * depth), Vector3(cx, ARCADE_H - top * span, z0 + depth / 2)), tint)
	# the gallery's ceiling
	far.add("wall", Kit.mesh("box"), mat, Transform3D(Basis.from_scale(Vector3(lot.size.x, 0.3, gallery)), Vector3(lot.get_center().x, ARCADE_H - 0.15, z0 + gallery / 2)), tint * 0.9)


const ARCH_BAND := 0.06


# The top of one arch between two piers, span 1, springing at y 0 and
# reaching 0.5 + ARCH_BAND, 1 deep (z -0.5 .. 0.5): its two faces and the
# curved underside.
static func arch_mesh() -> Mesh:
	if not _meshes.has("arch"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 18
		var top := 0.5 + ARCH_BAND
		for i in n:
			var a0 := PI * (1.0 - float(i) / n)
			var a1 := PI * (1.0 - float(i + 1) / n)
			var p0 := Vector2(cos(a0) * 0.5, sin(a0) * 0.5)
			var p1 := Vector2(cos(a1) * 0.5, sin(a1) * 0.5)
			for z in [-0.5, 0.5]:
				var nz := Vector3(0, 0, z * 2)
				var quad := [Vector3(p0.x, p0.y, z), Vector3(p1.x, p1.y, z), Vector3(p1.x, top, z), Vector3(p0.x, top, z)]
				var order := [0, 2, 1, 0, 3, 2] if z > 0 else [0, 1, 2, 0, 2, 3]
				for k in order:
					st.set_normal(nz)
					st.add_vertex(quad[k])
			# the underside, facing the arch's centre
			var mid := (p0 + p1) / 2
			var inward := Vector3(-mid.x, -mid.y, 0).normalized()
			var soffit := [Vector3(p0.x, p0.y, -0.5), Vector3(p1.x, p1.y, -0.5), Vector3(p1.x, p1.y, 0.5), Vector3(p0.x, p0.y, 0.5)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal(inward)
				st.add_vertex(soffit[k])
		_meshes["arch"] = st.commit()
	return _meshes["arch"]


# The four sides of a body centred at c: where u = 0 is, which way u runs,
# which way is out, and how long it is; numbered as building.gdshader does.
static func _faces(c: Vector2, body: Vector3) -> Array:
	var hx := body.x / 2
	var hz := body.z / 2
	return [
		{"face": 0, "o": Vector2(c.x - hx, c.y + hz), "d": Vector2(1, 0), "n": Vector2(0, 1), "len": body.x},
		{"face": 1, "o": Vector2(c.x + hx, c.y - hz), "d": Vector2(-1, 0), "n": Vector2(0, -1), "len": body.x},
		{"face": 2, "o": Vector2(c.x + hx, c.y + hz), "d": Vector2(0, -1), "n": Vector2(1, 0), "len": body.z},
		{"face": 3, "o": Vector2(c.x - hx, c.y - hz), "d": Vector2(0, 1), "n": Vector2(-1, 0), "len": body.z},
	]


# A box on a face: u0..u1 along it, y0..y1 high, t0..t1 out from the body.
static func _box(batch: Batch, key: String, f: Dictionary, u0: float, u1: float, y0: float, y1: float, t0: float, t1: float, mat: Material, color := Color.WHITE, mesh := "box") -> void:
	var d: Vector2 = f.d
	var n: Vector2 = f.n
	var o: Vector2 = f.o
	var dx := Vector3(d.x, 0, d.y)
	var nz := Vector3(n.x, 0, n.y)
	var mid := o + d * (u0 + u1) / 2 + n * (t0 + t1) / 2
	var basis := Basis(dx * (u1 - u0), Vector3.UP * (y1 - y0), nz * maxf(t1 - t0, 0.001))
	batch.add(key, Kit.mesh(mesh), mat, Transform3D(basis, Vector3(mid.x, (y0 + y1) / 2, mid.y)), color)


# A flat panel (railing, shutter leaf, awning) from hinge point (u, y, t),
# running `w` along direction `dir` (in the face's u/t plane) and `h` up.
static func _panel(batch: Batch, key: String, f: Dictionary, u: float, y: float, t: float, dir: Vector2, w: float, h: float, mat: Material, color := Color.WHITE, tilt := 0.0) -> void:
	var d: Vector2 = f.d
	var n: Vector2 = f.n
	var o: Vector2 = f.o
	var along := Vector3(d.x, 0, d.y) * dir.x + Vector3(n.x, 0, n.y) * dir.y
	var up := Vector3.UP.rotated(along.normalized(), tilt) if tilt != 0.0 else Vector3.UP
	var normal := along.cross(up).normalized()
	var hinge := o + d * u + n * t
	var centre := Vector3(hinge.x, y, hinge.y) + along * w / 2 + up * h / 2
	batch.add(key, Kit.mesh("quad"), mat, Transform3D(Basis(along * w, up * h, normal), centre), color)


# Which shop signs (tools/make_details.py: café, pizzeria, fast food,
# crèmerie) put tables out on the pavement.
const TERRACES := [0, 7, 11, 15]
const CANVAS := [Color("#b8323a"), Color("#2f7a4a"), Color("#2f5f9a"), Color("#c8742a"), Color("#6a3a7a")]


# A thing standing on the pavement in front of a face: `u` metres along it,
# `t` out from it, turned `turn` from facing the street.
static func _stand(near: Batch, key: String, f: Dictionary, u: float, y: float, t: float, turn := 0.0, color := Color.WHITE) -> Transform3D:
	var d: Vector2 = f.d
	var n: Vector2 = f.n
	var at: Vector2 = (f.o as Vector2) + d * u + n * t
	if ground_at.is_valid():
		y = ground_at.call(at.x, at.y)
	var x := Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(n.x, 0, n.y)).rotated(Vector3.UP, turn), Vector3(at.x, y, at.y))
	near.add(key, StreetDress.mesh(key), null, x, color)
	return x


# A café's terrace in front of bay k: two small tables, four chairs, and a
# parasol where no awning shades them.
static func _terrace(near: Batch, f: Dictionary, base_y: float, centre: float, id: int, k: int, shaded: bool, seats) -> void:
	var face: int = f.face
	for side: float in [-1.0, 1.0]:
		var u := centre + side * 0.78
		_stand(near, "cafe_table", f, u, base_y, 1.3)
		for chair in [[u, 0.72, 0.0], [u + side * 0.6, 1.36, -side * PI / 2]]:
			var x := _stand(near, "cafe_chair", f, chair[0], base_y, chair[1], chair[2] + (chance(id, face, k, -1, 21 + int(side)) - 0.5) * 0.5)
			if seats != null:
				seats.append(Transform3D(x.basis.rotated(Vector3.UP, PI), x.origin + Vector3(0, 0.45, 0)))
	if not shaded:
		_stand(near, "parasol", f, centre, base_y, 1.3, 0.0, CANVAS[int(chance(id, face, k, -1, 13) * CANVAS.size())])


static func _face(near: Batch, f: Dictionary, base_y: float, g: float, ups: int, st: Dictionary, tint: Color, shutter_color: Color, id: int, wall_mat: Material, rnd: RandomNumberGenerator, shop := true, rows := true, seats = null) -> void:
	# rows: build the wall's depth around the openings (piers, sills, lintels)
	# in front of a body set back by RECESS; without, the shader gives the
	# openings their depth and only what sticks out of the wall is built
	var length: float = f.len
	var nb := maxi(1, int(floor(length / BAY + 0.5)))
	var bw := length / nb
	var r := RECESS if rows else 0.0
	var face: int = f.face
	var modern: bool = st.get("modern", false)
	var small: bool = st.get("small", false)
	var balcony: String = st.get("balcony", "none")
	var has_shutters := not modern and not small
	# --- ground floor: shops between stone piers, a band and a ledge above
	if g > 0.0 and not shop:
		if rows:
			_box(near, "wall", f, -r, length + r, base_y, base_y + g, 0, r, wall_mat, tint * 0.88)
		_box(near, "wall", f, -r - 0.1, length + r + 0.1, base_y + g - 0.08, base_y + g + 0.12, r, r + 0.16, wall_mat, tint)
	elif g > 0.0:
		var ow := bw - 0.6
		var openings := []
		for k in nb:
			openings.append([(k + 0.5) * bw - ow / 2, (k + 0.5) * bw + ow / 2])
		if rows:
			_row(near, f, base_y, base_y + g - 0.3, openings, length, wall_mat, tint * 0.88)
			_box(near, "wall", f, -r, length + r, base_y + g - 0.3, base_y + g, 0, r, wall_mat, tint)
		_box(near, "wall", f, -r - 0.1, length + r + 0.1, base_y + g - 0.08, base_y + g + 0.12, r, r + 0.16, wall_mat, tint)
		for k in nb:
			var kind := chance(id, face, k, -1, 11)
			if kind >= 0.42 and kind < 0.78:
				var awning: Color = CANVAS[int(chance(id, face, k, -1, 13) * CANVAS.size())]
				_panel(near, "awning", f, (k + 0.5) * bw - ow / 2, base_y + g - 1.08, r + 0.02, Vector2(1, 0), ow, 1.15, awning_material(), awning, 2.0)
			if kind >= 0.42 and bw >= 2.6 and int(chance(id, face, k, -1, 12) * 16.0) in TERRACES:
				_terrace(near, f, base_y, (k + 0.5) * bw, id, k, kind < 0.78, seats)
	# --- the floors above
	var ww := 1.2
	var wb := 0.25
	var wt := 2.55
	if modern:
		ww = bw - 0.5
		wb = 0.9
		wt = FLOOR_H - 0.35
	elif small:
		ww = 0.7
		wb = 1.1
		wt = 2.1
	for fi in ups:
		var y0 := base_y + g + fi * FLOOR_H
		var openings := []
		var bays := []
		for k in nb:
			if small and chance(id, face, k, fi, 9) >= 0.45:
				continue
			openings.append([(k + 0.5) * bw - ww / 2, (k + 0.5) * bw + ww / 2])
			bays.append(k)
		if rows:
			_box(near, "wall", f, -r, length + r, y0, y0 + wb, 0, r, wall_mat, tint)
			_row(near, f, y0 + wb, y0 + wt, openings, length, wall_mat, tint)
			_box(near, "wall", f, -r, length + r, y0 + wt, y0 + FLOOR_H, 0, r, wall_mat, tint)
		if not small:
			_box(near, "wall", f, -r - 0.06, length + r + 0.06, y0 - 0.02, y0 + 0.13, r, r + 0.08, wall_mat, tint)
		# a continuous balcony along the whole face
		var long := (balcony == "haussmann" and (fi == 1 or fi == ups - 1) and ups > 2) or balcony == "bands"
		if long:
			var depth := 1.2 if balcony == "bands" else 0.85
			_box(near, "wall", f, -r, length + r, y0 + 0.06, y0 + 0.22, r, r + depth, wall_mat, tint)
			if balcony == "bands":
				_box(near, "wall", f, -r, length + r, y0 + 0.22, y0 + 1.15, r + depth - 0.12, r + depth, wall_mat, tint)
			else:
				var segs := maxi(1, int(round((length + 2 * r) / 2.0)))
				var sw := (length + 2 * r) / segs
				for s in segs:
					_panel(near, "iron", f, -r + s * sw, y0 + 0.22, r + depth - 0.03, Vector2(1, 0), sw, 1.0, iron_material())
				_panel(near, "iron", f, -r + 0.02, y0 + 0.22, r, Vector2(0, 1), depth - 0.03, 1.0, iron_material())
				_panel(near, "iron", f, length + r - 0.02, y0 + 0.22, r, Vector2(0, 1), depth - 0.03, 1.0, iron_material())
		for i in openings.size():
			var k: int = bays[i]
			var u := (k + 0.5) * bw
			# a little balcony at this window
			var own := not long and not modern and not small and (balcony == "each" or (balcony == "haussmann") or (balcony == "few" and chance(id, face, k, fi, 7) < 0.3))
			if own:
				var bw2 := ww + 0.5
				_box(near, "wall", f, u - bw2 / 2, u + bw2 / 2, y0 + 0.08, y0 + 0.22, r, r + 0.7, wall_mat, tint)
				_panel(near, "iron", f, u - bw2 / 2, y0 + 0.22, r + 0.67, Vector2(1, 0), bw2, 1.0, iron_material())
				_panel(near, "iron", f, u - bw2 / 2 + 0.02, y0 + 0.22, r, Vector2(0, 1), 0.67, 1.0, iron_material())
				_panel(near, "iron", f, u + bw2 / 2 - 0.02, y0 + 0.22, r, Vector2(0, 1), 0.67, 1.0, iron_material())
			# shutters that are open: folded back flat, or swung out
			var state := chance(id, face, k, fi, 1)
			var right_open := has_shutters and state < 0.58
			var left_open := has_shutters and state < 0.38
			for side in [-1, 1]:
				# (without rows the baked facade already has its shutters, slat by slat)
				if rows and ((side == 1 and right_open) or (side == -1 and left_open)):
					var swing := 0.0 if rnd.randf() < 0.7 else rnd.randf_range(0.9, 1.4)
					var dir := Vector2(side * cos(swing), sin(swing))
					_panel(near, "shutter", f, u + side * ww / 2, y0 + wb, r + 0.03, dir, 0.62, wt - wb, shutter_material(), shutter_color)
			# an air conditioner on the wall beside some windows
			if not small and chance(id, face, k, fi, 5) < 0.12:
				var side := -1 if right_open and not left_open else 1
				if not (right_open and left_open):
					var cu := u + side * (ww / 2 + 0.7)
					_box(near, "ac_box", f, cu - 0.42, cu + 0.42, y0 + 1.0, y0 + 1.56, r, r + 0.3, plain(Color("#dcdcd6"), 0.5))
					_panel(near, "ac", f, cu - 0.42, y0 + 1.0, r + 0.305, Vector2(1, 0), 0.84, 0.56, ac_material())
			# a satellite dish on some balconies
			if own and chance(id, face, k, fi, 6) < 0.08:
				var p: Vector2 = f.o + (f.d as Vector2) * (u + 0.45) + (f.n as Vector2) * (r + 0.55)
				near.add("dish", dish_mesh(), plain(Color("#ecebe6"), 0.4), Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.6).rotated(Vector3.UP, atan2(f.n.x, f.n.y)).scaled(Vector3(0.7, 0.7, 0.7)), Vector3(p.x, y0 + 1.3, p.y)))


# A row of wall between openings ([u0, u1] pairs), from y0 to y1, closing at
# both corners.
static func _row(near: Batch, f: Dictionary, y0: float, y1: float, openings: Array, length: float, mat: Material, tint: Color) -> void:
	var r := RECESS
	var start := -r
	for o in openings:
		if o[0] > start + 0.01:
			_box(near, "wall", f, start, o[0], y0, y1, 0, r, mat, tint)
		start = o[1]
	if length + r > start + 0.01:
		_box(near, "wall", f, start, length + r, y0, y1, 0, r, mat, tint)


# The top: a cornice, then a parapet round a flat roof with water tanks and
# satellite dishes (or a red-tiled hipped roof).
static func _roof(far: Batch, lot: Rect2, top: float, wall_mat: Material, tint: Color, tiles: bool, rnd: RandomNumberGenerator, modern: bool) -> void:
	var c := lot.get_center()
	var s := lot.size
	far.add("wall", Kit.mesh("box"), wall_mat, Transform3D(Basis.from_scale(Vector3(s.x + 0.5, 0.32, s.y + 0.5)), Vector3(c.x, top + 0.1, c.y)), tint)
	if tiles:
		far.add("roof_tiles", roof_mesh(), Kit.surface("roof_tiles"), Transform3D(Basis.from_scale(Vector3(s.x + 0.7, minf(s.x, s.y) * 0.28, s.y + 0.7)), Vector3(c.x, top + 0.26, c.y)))
		return
	far.add("roof", Kit.mesh("box"), Kit.surface("concrete"), Transform3D(Basis.from_scale(Vector3(s.x - 0.3, 0.1, s.y - 0.3)), Vector3(c.x, top + 0.28, c.y)))
	var ph := 0.4 if modern else 0.95
	for side in [[Vector3(s.x, ph, 0.22), Vector3(0, 0, s.y / 2 - 0.11)], [Vector3(s.x, ph, 0.22), Vector3(0, 0, -s.y / 2 + 0.11)],
			[Vector3(0.22, ph, s.y), Vector3(s.x / 2 - 0.11, 0, 0)], [Vector3(0.22, ph, s.y), Vector3(-s.x / 2 + 0.11, 0, 0)]]:
		far.add("wall", Kit.mesh("box"), wall_mat, Transform3D(Basis.from_scale(side[0]), Vector3(c.x, top + 0.26 + ph / 2, c.y) + side[1]), tint)
	for key in ["tank_blue", "tank_steel", "dish"]:
		far.set_range(key, 0.0, 380.0)
	for k in rnd.randi_range(1, 4):
		var p := Vector3(c.x + rnd.randf_range(-s.x, s.x) * 0.35, top + 0.33, c.y + rnd.randf_range(-s.y, s.y) * 0.35)
		var roll := rnd.randf()
		if roll < 0.5:
			# a water tank: blue plastic or steel
			var blue := rnd.randf() < 0.6
			far.add("tank_blue" if blue else "tank_steel", Kit.mesh("cyl"), plain(Color("#2f6fb4") if blue else Color("#c8cacc"), 0.4 if blue else 0.3, 0.0 if blue else 0.7),
					Transform3D(Basis.from_scale(Vector3(1.2, 1.5, 1.2)), p + Vector3(0, 0.75, 0)))
		elif roll < 0.85:
			far.add("dish", dish_mesh(), plain(Color("#ecebe6"), 0.4), Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.7).rotated(Vector3.UP, rnd.randf() * TAU).scaled(Vector3(1.1, 1.1, 1.1)), p + Vector3(0, 0.9, 0)))
		else:
			# a small room on the roof (a wash house, stairs)
			far.add("wall", Kit.mesh("box"), wall_mat, Transform3D(Basis.from_scale(Vector3(3.0, 2.4, 2.6)), p + Vector3(0, 1.2, 0)), tint)
