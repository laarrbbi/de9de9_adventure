# The building kit: materials, simple shapes, and the things a city repeats
# (palms, street lamps, lights in Algeria's colours). Repeated things go
# through a Batch, so a whole city's palms are one draw call.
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


# Ground textures, a little darker than drawn so sunny pavements don't glare.
const GROUND_TINT := {"plaza": Color(0.8, 0.79, 0.77), "sidewalk": Color(0.84, 0.83, 0.81), "concrete": Color(0.82, 0.81, 0.79), "sand": Color(0.92, 0.9, 0.86)}


static func ground(name: String, tile := 4.0) -> StandardMaterial3D:
	return world("ground_" + name, Vector3(tile, tile, tile), false, GROUND_TINT.get(name, Color.WHITE))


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
		"trunk":
			var c := CylinderMesh.new()
			c.top_radius = 0.32
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 7
			c.rings = 4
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
		"frond":
			m = _frond()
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


# A palm frond: a long leaf that arches out and droops, with a crease.
static func _frond() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 8
	var length := 1.0
	var pts := []
	for i in steps + 1:
		var t := float(i) / steps
		var x := t * length
		var y := 0.35 * sin(t * PI * 0.8) - 0.55 * t * t
		var w := 0.16 * sin(t * PI) + 0.02
		pts.append([Vector3(x, y, 0), w])
	for i in steps:
		var a: Vector3 = pts[i][0]
		var b: Vector3 = pts[i + 1][0]
		var wa: float = pts[i][1]
		var wb: float = pts[i + 1][1]
		var la := a + Vector3(0, -0.05, -wa)
		var ra := a + Vector3(0, -0.05, wa)
		var lb := b + Vector3(0, -0.05, -wb)
		var rb := b + Vector3(0, -0.05, wb)
		for tri in [[a, la, lb], [a, lb, b], [a, b, rb], [a, rb, ra]]:
			for v in tri:
				st.set_color(Color("#3f8a3c").lerp(Color("#6fae4a"), v.x))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func frond_material() -> StandardMaterial3D:
	if not _mats.has("frond"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.8
		_mats["frond"] = m
	return _mats["frond"]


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
static func palm(batch: Batch, pos: Vector3, height := 9.0, seed := 0) -> void:
	var rnd := RandomNumberGenerator.new()
	rnd.seed = seed
	var lean := Vector3(rnd.randf_range(-0.06, 0.06), 0, rnd.randf_range(-0.06, 0.06))
	batch.add("trunk", mesh("trunk"), color(Color("#8a6a4a")), at(pos + Vector3(0, height / 2, 0), Vector3(0.55, height, 0.55), 0, lean))
	var top := pos + Vector3(lean.z * -height, height, lean.x * height)
	for i in 10:
		var yaw := TAU * i / 10.0 + rnd.randf() * 0.3
		var size := rnd.randf_range(3.6, 4.6)
		batch.add("frond", mesh("frond"), frond_material(), Transform3D(Basis.from_euler(Vector3(0, yaw, rnd.randf_range(-0.15, 0.25))).scaled(Vector3(size, size, size)), top))


# A street lamp with a warm globe; `color` for the front de mer's flag lights.
static func lamp(batch: Batch, pos: Vector3, yaw := 0.0, light := Color("#ffd28a")) -> void:
	batch.add("pole", mesh("cyl"), color(Color("#2f3438"), 0.5, 0.6), at(pos + Vector3(0, 3, 0), Vector3(0.16, 6, 0.16)))
	var arm := Vector3(sin(yaw), 0, cos(yaw)) * 0.9
	batch.add("pole", mesh("cyl"), color(Color("#2f3438"), 0.5, 0.6), Transform3D(Basis.from_euler(Vector3(PI / 2, yaw, 0)).scaled(Vector3(0.1, 1.8, 0.1)), pos + Vector3(0, 6, 0)))
	batch.add("bulb" + light.to_html(), mesh("sphere"), glow(light, 3.0, Color("#f6efe0")), at(pos + Vector3(0, 5.85, 0) + arm, Vector3(0.45, 0.45, 0.45)))
	batch.add("pool" + light.to_html(), mesh("plane"), pool_material(light * 0.55), at(pos + arm + Vector3(0, 0.04, 0), Vector3(11, 1, 11)))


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
