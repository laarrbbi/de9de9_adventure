# The vehicles, modelled in Blender (tools/blender/cars.py writes one .glb
# for each into assets/models): cars with real bodies, glass, lamps that
# light at night, wheels that spin and steer, and Algerian plates; the light
# PARKED version of each, one mesh for the thousands along the kerbs; the
# minibus and the tram. Each faces -Z and stands on y = 0.
class_name CarModels

const PATH := "res://assets/models/%s.glb"
# The file each kind is in (a taxi is the saloon, in yellow, with its sign).
const FILES := {"petite": "petite", "berline": "berline", "taxi": "berline", "suv": "suv", "sport": "sport", "minibus": "minibus"}
# The surface "rest" of every model is coloured by a palette, 16 swatches in
# a row: colour, roughness, metallic. The same list, in the same order, is
# REST in cars.py (each face's UV points at its swatch).
const REST := [
	[Color("#1b1d1f"), 0.62, 0.0],  # trim: dark plastic and rubber
	[Color("#d2d5d8"), 0.2, 0.95],  # chrome
	[Color("#17181a"), 0.9, 0.0],   # tyre
	[Color("#b9bdc1"), 0.32, 0.9],  # rim
	[Color("#2a2a2c"), 0.9, 0.0],   # interior
	[Color("#2bb3b0"), 0.4, 0.1],   # the minibus's teal band
	[Color("#d21f34"), 0.4, 0.1],   # the tram's red band
	[Color("#f2f2ee"), 0.4, 0.1],   # white
	[Color("#f59a23"), 0.25, 0.1],  # amber (indicators)
	[Color("#7d8185"), 0.6, 0.2],   # grey (roof gear, skid plates)
	[Color("#f4f4f2"), 0.5, 0.0],   # a white plate (parked cars)
	[Color("#f2c21c"), 0.5, 0.0],   # a yellow plate
	[Color("#232325"), 0.95, 0.0],  # the tram's bellows
	[Color("#34373a"), 0.78, 0.0],  # unpainted bumpers
	[Color("#b9c2ca"), 0.1, 0.55],  # a lamp's clear lens (parked cars)
	[Color("#7c0c16"), 0.12, 0.2],  # a red lens
]
const PLATE_SIZE := Vector2(0.52, 0.115)

static var _lib := {}
static var _mats := {}


# --- materials ---------------------------------------------------------------
# Glossy paint: metallic, under a clear coat; the mesh's vertex colours (its
# baked shadows: under the sills, in the arches) darken it.
static func paint_material(c: Color) -> StandardMaterial3D:
	var key := "paint" + c.to_html()
	if not _mats.has(key):
		var m := _paint()
		m.albedo_color = c
		_mats[key] = m
	return _mats[key]


static func _paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = 0.45
	m.roughness = 0.32
	m.clearcoat_enabled = true
	m.clearcoat = 0.8
	m.clearcoat_roughness = 0.08
	return m


# Dark glass that reflects the sky: nothing is seen through it.
static func glass_material() -> StandardMaterial3D:
	if not _mats.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.045, 0.055)
		m.metallic = 0.35
		m.roughness = 0.04
		_mats["glass"] = m
	return _mats["glass"]


# The palette material; with `shaded` the vertex colours darken it (not for
# parked cars: their vertex colour is each copy's paint).
static func rest_material(shaded: bool) -> StandardMaterial3D:
	var key := "rest%s" % shaded
	if not _mats.has(key):
		if not _mats.has("palette"):
			var albedo := Image.create(16, 1, false, Image.FORMAT_RGB8)
			var orm := Image.create(16, 1, false, Image.FORMAT_RGB8)
			for i in 16:
				var s: Array = REST[mini(i, REST.size() - 1)]
				albedo.set_pixel(i, 0, s[0])
				orm.set_pixel(i, 0, Color(1.0, s[1], s[2]))
			_mats["palette"] = ImageTexture.create_from_image(albedo)
			_mats["palette_orm"] = ImageTexture.create_from_image(orm)
		var m := StandardMaterial3D.new()
		m.albedo_texture = _mats["palette"]
		m.roughness_texture = _mats["palette_orm"]
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = _mats["palette_orm"]
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.vertex_color_use_as_albedo = shaded
		_mats[key] = m
	return _mats[key]


# Lamps: Kit.glow materials, so the sky lights them at night; by day a
# glossy lens.
static func lamp_material(name: String) -> StandardMaterial3D:
	if not _mats.has(name):
		var m: StandardMaterial3D
		match name:
			"lamp_front":
				m = Kit.glow(Color("#fff5d6"), 3.2, Color("#b9c2ca"))
				m.roughness = 0.1
				m.metallic = 0.55
			"lamp_rear":
				m = Kit.glow(Color("#ff0608"), 1.0, Color("#7c0c16"))
				m.roughness = 0.12
				m.metallic = 0.2
			"lamp_sign":
				m = Kit.glow(Color("#ffe89e"), 2.0, Color("#fff3c8"))
			"plate_rear":
				m = Kit.glow(Color("#f6c820"), 0.35, Color("#f2c21c"))
			_:  # "glass_lit": the tram's windows, lit from inside at night
				m = Kit.glow(Color("#ffe8c2"), 1.0, Color("#24384c"))
				m.roughness = 0.08
				m.metallic = 0.3
		_mats[name] = m
	return _mats[name]


static func _material(name: String, shaded: bool) -> Material:
	match name:
		"paint":
			return paint_material(Color("#f4f2ec"))
		"glass":
			return glass_material()
		"rest":
			return rest_material(shaded)
	return lamp_material(name)


# --- the models ---------------------------------------------------------------
# What a .glb holds: its meshes with the game's materials on them, and where
# its wheels and plates go.
static func _load(file: String) -> Dictionary:
	if _lib.has(file):
		return _lib[file]
	var scene: PackedScene = load(PATH % file)
	var root := scene.instantiate()
	var lib := {"meshes": {}, "at": {}}
	for node in root.find_children("*", "Node3D", true, false):
		if node is MeshInstance3D:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				mesh.surface_set_material(i, _material(_surface_name(mesh, i), node.name != "parked"))
			lib.meshes[String(node.name)] = mesh
		else:
			lib.at[String(node.name)] = (node as Node3D).position
	root.free()
	_lib[file] = lib
	return lib


static func _surface_name(mesh: Mesh, i: int) -> String:
	var m := mesh.surface_get_material(i)
	return String(m.resource_name) if m != null else ""


static func _paint_surface(mesh: Mesh) -> int:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == paint_material(Color("#f4f2ec")):
			return i
	return -1


# A car to drive or for the traffic: its body in glossy paint, glass, lamps,
# four wheels (meta "wheels": front-left, rear-left, front-right,
# rear-right; each turns about its x axis, the front two steer about y), a
# plate front and back.
static func car(kind: String, paint: Color, plate: String, _rnd: RandomNumberGenerator = null) -> Node3D:
	var lib := _load(FILES.get(kind, "berline"))
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = lib.meshes["body"]
	var surface := _paint_surface(body.mesh)
	if surface >= 0:
		body.set_surface_override_material(surface, paint_material(paint))
	root.add_child(body)
	if kind == "taxi" and lib.meshes.has("taxi_sign"):
		var roof_sign := MeshInstance3D.new()
		roof_sign.name = "Sign"
		roof_sign.mesh = lib.meshes["taxi_sign"]
		root.add_child(roof_sign)
		var top: AABB = roof_sign.mesh.get_aabb()
		for face in [1.0, -1.0]:
			var l := _label("TAXI", 0.4, 0.085)
			l.modulate = Color("#2a2418")
			l.position = Vector3(0, top.get_center().y + 0.005, top.get_center().z + face * (top.size.z / 2 + 0.004))
			l.rotation.y = 0.0 if face > 0.0 else PI
			root.add_child(l)
	var wheels := []
	for name in ["wheel_fl", "wheel_rl", "wheel_fr", "wheel_rr"]:
		var wheel := Node3D.new()
		wheel.name = name.capitalize().replace(" ", "")
		wheel.position = lib.at[name]
		root.add_child(wheel)
		var tyre := MeshInstance3D.new()
		tyre.mesh = lib.meshes["wheel"]
		if wheel.position.x > 0.0:
			tyre.rotation.y = PI  # the mesh is a left wheel
		wheel.add_child(tyre)
		wheels.append(wheel)
	root.set_meta("wheels", wheels)
	plate_node(root, plate, lib.at["plate_front"], true)
	plate_node(root, plate, lib.at["plate_rear"], false)
	return root


# An Algerian plate: black figures, on white at the front and on yellow at
# the back (which is lit a little at night).
static func plate_node(root: Node3D, text: String, pos: Vector3, front: bool) -> void:
	var out := -1.0 if front else 1.0
	var mat: Material = Kit.color(Color("#f4f4f2"), 0.5) if front else lamp_material("plate_rear")
	Kit.piece(root, "box", Kit.at(pos + Vector3(0, 0, out * 0.008), Vector3(PLATE_SIZE.x, PLATE_SIZE.y, 0.016)), mat)
	var l := _label(text, PLATE_SIZE.x - 0.05, PLATE_SIZE.y - 0.03)
	l.position = pos + Vector3(0, 0, out * 0.019)
	l.rotation.y = PI if front else 0.0
	root.add_child(l)


# Text that fits in a box `width` by `height` metres.
static func _label(text: String, width: float, height: float) -> Label3D:
	var l := Label3D.new()
	var font := ThemeDB.fallback_font
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32)
	l.font = font
	l.text = text
	l.font_size = 32
	l.outline_size = 3
	l.outline_modulate = Color("#1c1f22")
	l.pixel_size = minf(width / maxf(size.x, 1.0), height / 24.0)
	l.modulate = Color("#1c1f22")
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return l


# A parked car in one mesh, to be drawn many times: its first surface is the
# paint, which takes each copy's colour; then glass, then the rest (trim,
# tyres, lamps, plates).
static func parked(kind: String) -> ArrayMesh:
	var lib := _load(FILES.get(kind, "berline"))
	if not lib.has("parked"):
		var mesh: ArrayMesh = lib.meshes.get("parked", lib.meshes["body"])
		var surface := _paint_surface(mesh)
		if not _mats.has("parked_paint"):
			# each copy's colour is an sRGB colour (the mesh's baked shadows
			# are stored to match: see bake_ao in cars.py)
			var m := _paint()
			m.vertex_color_is_srgb = true
			_mats["parked_paint"] = m
		if surface >= 0:
			mesh.surface_set_material(surface, _mats["parked_paint"])
		lib["parked"] = mesh
	return lib["parked"]


# The tram: three white cars with a red band, joined by bellows; its windows
# are lit at night.
static func tram() -> Node3D:
	var lib := _load("tram")
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = lib.meshes["body"]
	root.add_child(body)
	return root
