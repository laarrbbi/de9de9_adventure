# The building kit: materials (photo materials, fabric, water, lights that
# glow at night), simple shapes, and the things a city repeats (palms,
# street lamps, the seafront railing). Repeated things go through a Batch.
class_name Kit

const TEX := "res://assets/textures/%s.png"
const MINT := Color("#7fd4b6")
const FLAG := [Color("#1f9d55"), Color("#f4f4f2"), Color("#d21f34")]

static var _mats := {}
static var _meshes := {}
# Materials that glow at night: material → its full glow strength.
static var night := {}
# Pools of lamp light on the ground: material → their colour at full night.
static var pools := {}
# Wall materials (the facade shader): their `night` follows the sky.
static var walls := []
static var _facade_shader: Shader


static func tex(name: String) -> Texture2D:
	return load(TEX % name)


static func color(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var key := "c%s|%s|%s" % [c.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


# Cloth: soft, matt, with a sheen at its edges and a fine fleece grain
# (Nemla's costume, people's clothes).
static func fabric(c: Color) -> StandardMaterial3D:
	var key := "f" + c.to_html()
	if not _mats.has(key):
		if not _mats.has("fleece"):
			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
			noise.frequency = 0.09
			var t := NoiseTexture2D.new()
			t.width = 256
			t.height = 256
			t.seamless = true
			t.as_normal_map = true
			t.bump_strength = 3.0
			t.generate_mipmaps = true
			t.noise = noise
			_mats["fleece"] = t
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 1.0
		m.rim_enabled = true
		m.rim = 0.3
		m.rim_tint = 0.7
		m.normal_enabled = true
		m.normal_texture = _mats["fleece"]
		m.normal_scale = 0.5
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(3, 3, 3)
		_mats[key] = m
	return _mats[key]


# Lights that glow at night in each copy's own colour (bulbs.gdshader).
static func bulbs(strength := 3.0) -> ShaderMaterial:
	var key := "bulbs%s" % strength
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/bulbs.gdshader")
		m.set_shader_parameter("strength", strength)
		_mats[key] = m
	return _mats[key]


# Something that lights up at night (lamps, monument floodlights).
static func glow(c: Color, strength := 2.0, base := Color.BLACK) -> StandardMaterial3D:
	var key := "g%s|%s|%s" % [c.to_html(), strength, base.to_html()]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = base if base != Color.BLACK else c.darkened(0.2)
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.0
		m.roughness = 0.6
		_mats[key] = m
		night[m] = strength
	return _mats[key]


# A texture laid in world space: `tile` is how many metres one repeat
# covers (x, y, z). With `lit`, its *_night mask glows after dark.
static func world(name: String, tile: Vector3, lit := false, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "w%s|%s|%s|%s" % [name, tile, lit, tint.to_html()]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(name)
		m.albedo_color = tint
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(1.0 / tile.x, 1.0 / tile.y, 1.0 / tile.z)
		m.uv1_triplanar_sharpness = 8.0
		m.roughness = 0.95
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if lit:
			m.emission_enabled = true
			m.emission_texture = tex(name + "_night")
			m.emission = Color.WHITE
			m.emission_energy_multiplier = 0.0
			night[m] = 1.4
		_mats[key] = m
	return _mats[key]


# Walls laid in world space with lit windows at night (facade.gdshader).
static func wall(name: String, tile: Vector3, tint := Color.WHITE, has_night := true) -> ShaderMaterial:
	var key := "s%s|%s|%s" % [name, tile, tint.to_html()]
	if not _mats.has(key):
		if _facade_shader == null:
			_facade_shader = load("res://scripts/world/facade.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _facade_shader
		m.set_shader_parameter("day", tex(name))
		m.set_shader_parameter("lit", tex(name + "_night") if has_night else tex("black"))
		m.set_shader_parameter("tile", tile)
		m.set_shader_parameter("tint", tint)
		_mats[key] = m
		walls.append(m)
	return _mats[key]


static func facade(style: String) -> ShaderMaterial:
	return wall("facade_" + style, Vector3(6, 6.4, 6))


# Photo materials (assets/real, from Poly Haven): how many metres one repeat
# of each covers, and how it is tinted.
const REAL := {
	"asphalt": [3.5, Color(0.92, 0.92, 0.92)],
	"sidewalk": [2.6, Color(1.0, 0.98, 0.95)],
	"promenade": [2.6, Color(1.0, 0.97, 0.93)],
	"plaza": [3.2, Color(1.0, 0.98, 0.95)],
	"plaza_dark": [3.0, Color.WHITE],
	"tiles": [2.4, Color.WHITE],
	"cobble": [2.2, Color.WHITE],
	"concrete": [3.0, Color(0.95, 0.94, 0.92)],
	"plaster": [3.0, Color.WHITE],
	"plaster_dirty": [3.0, Color.WHITE],
	"stucco": [3.0, Color.WHITE],
	"whitewash": [3.0, Color.WHITE],
	"sandstone": [2.6, Color.WHITE],
	"stone_bricks": [2.4, Color.WHITE],
	"roof_tiles": [2.4, Color.WHITE],
	"sand": [3.0, Color.WHITE],
	"rock": [7.0, Color(0.95, 0.9, 0.85)],
	"rock_dark": [6.0, Color.WHITE],
	"grass": [3.0, Color(0.74, 0.98, 0.58)],
	"bark": [1.3, Color(0.92, 0.86, 0.8)],
}
# The old names of the ground textures, and the photo material each became.
const GROUND := {"asphalt": "asphalt", "sidewalk": "sidewalk", "plaza": "plaza", "concrete": "concrete",
		"sand": "sand", "rock": "rock", "grass": "grass", "cobble": "cobble"}
static var _surface_shader: Shader


# A photo material laid in world space (surface.gdshader). `tint` multiplies
# its colour; `grime` darkens walls towards the ground of each floor.
static func surface(name: String, tint := Color.WHITE, grime := 0.0) -> ShaderMaterial:
	var key := "r%s|%s|%s" % [name, tint.to_html(), grime]
	if not _mats.has(key):
		if _surface_shader == null:
			_surface_shader = load("res://scripts/world/surface.gdshader")
		var spec: Array = REAL[name]
		var m := ShaderMaterial.new()
		m.shader = _surface_shader
		m.set_shader_parameter("albedo_tex", load("res://assets/real/%s_diff.jpg" % name))
		m.set_shader_parameter("normal_tex", load("res://assets/real/%s_nor.jpg" % name))
		m.set_shader_parameter("arm_tex", load("res://assets/real/%s_arm.jpg" % name))
		m.set_shader_parameter("tile", spec[0])
		m.set_shader_parameter("tint", (spec[1] as Color) * tint)
		m.set_shader_parameter("grime", grime)
		_mats[key] = m
	return _mats[key]


# Water (sea.gdshader), with its ripples: a seamless noise turned into a
# normal map, made once.
static func water(river := false) -> ShaderMaterial:
	var key := "water%s" % river
	if not _mats.has(key):
		if not _mats.has("waves"):
			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.frequency = 0.012
			noise.fractal_octaves = 4
			var t := NoiseTexture2D.new()
			t.width = 512
			t.height = 512
			t.seamless = true
			t.as_normal_map = true
			t.bump_strength = 6.0
			t.generate_mipmaps = true
			t.noise = noise
			_mats["waves"] = t
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/sea.gdshader")
		m.set_shader_parameter("waves", _mats["waves"])
		if river:
			m.set_shader_parameter("deep", Color(0.04, 0.08, 0.06))
			m.set_shader_parameter("shallow", Color(0.12, 0.16, 0.1))
			m.set_shader_parameter("speed", 2.5)
		_mats[key] = m
	return _mats[key]


# A monument's painted plaster or stone, in colour c (light colours read as
# plaster, the photo texture's grain and wear tinted to c).
static func stone(c: Color) -> ShaderMaterial:
	return surface("plaster", Color(c.r * 1.08, c.g * 1.08, c.b * 1.08))


# The ground: streets, pavements, plazas, sand, rock and grass.
static func ground(name: String, _tile := 4.0) -> ShaderMaterial:
	return surface(GROUND.get(name, name))


# A picture on one face (the Grande Poste's front, the logo).
static func picture(name: String, lit := false, transparent := false) -> StandardMaterial3D:
	var key := "p%s|%s|%s" % [name, lit, transparent]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex(name)
		m.roughness = 0.9
		if transparent:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if lit:
			m.emission_enabled = true
			m.emission_texture = tex(name + "_night")
			m.emission = Color.WHITE
			m.emission_energy_multiplier = 0.0
			night[m] = 1.6
		_mats[key] = m
	return _mats[key]


# Unit meshes, scaled by the transform that places them.
static func mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: Mesh
	match kind:
		"box":
			m = BoxMesh.new()
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 12
			c.rings = 1
			m = c
		"cone":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 12
			c.rings = 1
			m = c
		"sphere":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 16
			s.rings = 8
			m = s
		"dome":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 0.5
			s.is_hemisphere = true
			s.radial_segments = 20
			s.rings = 6
			m = s
		"plane":
			var p := PlaneMesh.new()
			p.size = Vector2(1, 1)
			m = p
		"quad":
			var q := QuadMesh.new()
			q.size = Vector2(1, 1)
			m = q
	_meshes[kind] = m
	return m


# A solid box, with collision unless `solid` is false.
static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := true, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	parent.add_child(mi)
	if solid:
		add_collision(parent, size, pos, yaw)
	return mi


static func add_collision(parent: Node3D, size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var body := parent.get_node_or_null("Solid") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		parent.add_child(body)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = pos
	shape.rotation.y = yaw
	body.add_child(shape)


static func piece(parent: Node3D, kind: String, xform: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(kind)
	mi.material_override = mat
	mi.transform = xform
	parent.add_child(mi)
	return mi


static func at(pos: Vector3, scale := Vector3.ONE, yaw := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)).scaled(scale)
	return Transform3D(basis, pos)


# --- Things a city repeats, added to a batch ---------------------------------
const PALM_NEAR := 140.0  # closer than this, palms are drawn in full
const PALM_FAR := 750.0   # and not at all beyond this
const LAMP_FAR := 230.0   # lamps further than this are not drawn


# A palm (plants.gd): a Canary date palm, or (two in five) a tall
# Washingtonia; `height` is the date palm's height, the Washingtonia stands
# a third taller.
static func palm(batch: Batch, pos: Vector3, height := 9.0, seed := 0) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = seed
	var fan := posmod(seed, 5) < 2
	var kind := "fan" if fan else "date"
	var variant := posmod(seed, 2)
	var size := height * (1.35 / Plants.FAN_HEIGHT if fan else 1.0 / Plants.DATE_HEIGHT) * rnd.randf_range(0.92, 1.08)
	var basis := Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3.ONE * size)
	var key := kind + str(variant)
	batch.add("palm_" + key, Plants.palm(kind, variant), null, Transform3D(basis, pos))
	batch.add("palmlow_" + key, Plants.palm(kind, variant, true), null, Transform3D(basis, pos))
	batch.set_range("palm_" + key, 0.0, PALM_NEAR)
	batch.set_range("palmlow_" + key, PALM_NEAR, PALM_FAR)
	batch.no_shadow("palmlow_" + key)


# A street lamp with a warm globe; `color` for the front de mer's flag lights.
# `pool`: with a soft pool of light under it at night (a real city has its
# lamp map for that).
static func lamp(batch: Batch, pos: Vector3, yaw := 0.0, light := Color("#ffd28a"), pool := true) -> void:
	var arm := Vector3(sin(yaw), 0, cos(yaw)) * 1.0
	batch.add("lamp" + light.to_html(), Props.lamp(light), null, Transform3D(Basis(Vector3.UP, yaw - PI / 2), pos))
	batch.set_range("lamp" + light.to_html(), 0.0, LAMP_FAR)
	if not pool:
		return
	batch.add("pool" + light.to_html(), mesh("plane"), pool_material(light * 0.55), at(pos + arm + Vector3(0, 0.2, 0), Vector3(11, 1, 11)))
	batch.set_range("pool" + light.to_html(), 0.0, LAMP_FAR)
	batch.no_shadow("pool" + light.to_html())


# A soft pool of light on the ground, shown at night under lamps.
static func pool_material(c: Color) -> StandardMaterial3D:
	var key := "pool" + c.to_html()
	if not _mats.has(key):
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 64
		t.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = t
		m.albedo_color = Color(0, 0, 0)
		m.disable_receive_shadows = true
		_mats[key] = m
		pools[m] = c
	return _mats[key]


# The seafront railing: white balusters with green, white and red bulbs.
static func railing(batch: Batch, from: Vector3, to: Vector3, flag_lights := true) -> void:
	var length := from.distance_to(to)
	var dir := (to - from).normalized()
	var yaw := atan2(dir.x, dir.z)
	var mid := (from + to) / 2
	batch.add("rail", mesh("box"), color(Color("#f2f0ea")), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.25, 0.18, length)), mid + Vector3(0, 1.05, 0)))
	batch.add("rail", mesh("box"), color(Color("#f2f0ea")), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(0.35, 0.3, length)), mid + Vector3(0, 0.15, 0)))
	var n := int(length / 0.6)
	for i in n:
		var p := from + dir * (i + 0.5) * 0.6
		batch.add("baluster", mesh("cyl"), color(Color("#ece8de")), at(p + Vector3(0, 0.6, 0), Vector3(0.14, 0.8, 0.14)))
	if flag_lights:
		var k := int(length / 4.0)
		for i in k:
			var p := from + dir * (i + 0.5) * 4.0
			var c: Color = FLAG[i % 3]
			batch.add("flag" + c.to_html(), mesh("sphere"), glow(c, 4.0, c), at(p + Vector3(0, 1.3, 0), Vector3(0.3, 0.3, 0.3)))
