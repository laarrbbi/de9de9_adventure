# The city's palms, built once in a few shapes and then copied everywhere:
# the Canary date palm (thick trunk with diamond scars, a round crown of
# long arching feather fronds) and the tall Washingtonia of the seafronts
# (slim trunk, a skirt of dry leaves, a crown of fans).
class_name Plants

static var _meshes := {}
static var _mats := {}

const DATE_HEIGHT := 8.0
const FAN_HEIGHT := 13.0


static func bark_material() -> StandardMaterial3D:
	if not _mats.has("bark"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Kit.tex("palm_bark")
		m.normal_enabled = true
		m.normal_texture = Kit.tex("palm_bark_nor")
		m.normal_scale = 1.2
		m.roughness = 0.95
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["bark"] = m
	return _mats["bark"]


static func leaf_material(texture: String, crown: Vector3, sway: float, tint := Color.WHITE) -> ShaderMaterial:
	var key := texture + str(crown)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/world/foliage.gdshader")
		m.set_shader_parameter("leaf", Kit.tex(texture))
		m.set_shader_parameter("leaf_nor", Kit.tex(texture + "_nor"))
		m.set_shader_parameter("crown", crown)
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("tint", tint)
		_mats[key] = m
	return _mats[key]


static func skirt_material() -> StandardMaterial3D:
	if not _mats.has("skirt"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#8a7350")
		m.albedo_texture = Kit.tex("palm_bark")
		m.uv1_scale = Vector3(3, 1, 1)
		m.roughness = 1.0
		_mats["skirt"] = m
	return _mats["skirt"]


# A broad-leaved tree (ficus, plane, olive...) about 6 m tall: a trunk that
# forks, and a crown of crossed cards of leaves whose light comes from the
# crown's centre outwards, so it reads as one round mass of leaves.
static func tree(variant: int, low := false) -> ArrayMesh:
	var key := "tree%d%s" % [variant, "low" if low else ""]
	if _meshes.has(key):
		return _meshes[key]
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 500 + variant * 13
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := Vector3(rnd.randf_range(-0.3, 0.3), rnd.randf_range(4.4, 5.2), rnd.randf_range(-0.3, 0.3))
	if low:
		Props._tube(wood, [Vector3.ZERO, crown], 0.18, 4)
	else:
		Props._tube(wood, [Vector3.ZERO, Vector3(0, 1.6, 0), crown * 0.6 + Vector3(0, 0.6, 0), crown], 0.2, 7)
		for k in 3:
			var a := TAU * k / 3 + rnd.randf()
			Props._tube(wood, [Vector3(0, 1.8, 0), crown + Vector3(cos(a), -0.4, sin(a)) * 1.4], 0.09, 5)
	var mesh := wood.commit()
	mesh.surface_set_material(0, Kit.color(Color("#5e4a3a"), 0.95))
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := Vector3(2.6, 2.0, 2.6) * rnd.randf_range(0.9, 1.15)
	for i in (5 if low else 16):
		var c := crown + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-0.7, 0.9), rnd.randf_range(-1, 1)) * radius * (0.3 if low else 0.55)
		var b := Basis.from_euler(Vector3(rnd.randf_range(-1.2, 1.2), rnd.randf() * TAU, rnd.randf_range(-0.6, 0.6)))
		var size := rnd.randf_range(2.6, 3.6) * (1.5 if low else 1.0)
		var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var verts := []
		for q in corners:
			verts.append([c + b * Vector3(q.x, q.y, 0) * size * 0.5, Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5)])
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = verts[k][0]
			leaves.set_normal(((p - crown) / radius).normalized())
			leaves.set_uv(verts[k][1])
			leaves.add_vertex(p)
	leaves.generate_tangents()
	leaves.commit(mesh)
	mesh.surface_set_material(1, leaf_material("foliage", crown, 0.04))
	_meshes[key] = mesh
	return mesh


# One palm of a kind ("date" or "fan") and variant: a mesh with its own
# materials (trunk, leaves), the base at the origin.
# With `low`, a light version for far away: fewer, coarser leaves.
static func palm(kind: String, variant: int, low := false) -> ArrayMesh:
	var key := "%s%d%s" % [kind, variant, "low" if low else ""]
	if not _meshes.has(key):
		var rnd := RandomNumberGenerator.new()
		rnd.seed = 1000 + variant * 31 + (7 if kind == "fan" else 0)
		_meshes[key] = _date_palm(rnd, low) if kind == "date" else _fan_palm(rnd, low)
	return _meshes[key]


# A trunk: a tube that tapers and leans a little, wrapped in bark.
static func _trunk(st: SurfaceTool, rnd: RandomNumberGenerator, height: float, r0: float, r1: float, lean: Vector2, low := false) -> Vector3:
	var rings := 2 if low else 12
	var sides := 5 if low else 10
	var top := Vector3.ZERO
	var pts := []
	for j in rings + 1:
		var t := float(j) / rings
		var c := Vector3(lean.x * t * t * height, t * height, lean.y * t * t * height)
		var r := lerpf(r0, r1, t) * (1.0 + 0.25 * maxf(0.0, 0.15 - t) / 0.15)
		pts.append([c, r, t])
		top = c
	for j in rings:
		for i in sides:
			var quad := []
			for q in [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]:
				var p: Array = pts[q[0]]
				var a: float = TAU * q[1] / sides
				var nrm := Vector3(cos(a), 0, sin(a))
				quad.append([p[0] + nrm * p[1], nrm, Vector2(float(q[1]) / sides * 2.0, -p[2] * height / 1.6)])
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(quad[idx][1])
				st.set_uv(quad[idx][2])
				st.add_vertex(quad[idx][0])
	return top


# A feather frond: a strip folded in a V along an arching, drooping rachis.
static func _frond(st: SurfaceTool, base: Vector3, yaw: float, rise: float, length: float, droop: float, width: float, steps := 7) -> void:
	var dir := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-sin(yaw), 0, cos(yaw))
	var pts := []
	for i in steps + 1:
		var t := float(i) / steps
		var s := t * length
		# integrate the curve: outwards and up, bending down towards the tip
		var x := s * cos(rise) - droop * length * pow(t, 3) * 0.35
		var y := s * sin(rise) - droop * length * t * t * 0.55
		pts.append([base + dir * maxf(x, s * 0.35) + Vector3.UP * y, t])
	var fold := 0.35
	for i in steps:
		for half in [-1, 1]:
			var a: Vector3 = pts[i][0]
			var b: Vector3 = pts[i + 1][0]
			var lift := Vector3.UP * width * sin(fold)
			var out: Vector3 = side * half * width * cos(fold)
			var la: Vector3 = a + out + lift
			var lb: Vector3 = b + out + lift
			var ta: float = pts[i][1]
			var tb: float = pts[i + 1][1]
			var v_edge := 0.0 if half < 0 else 1.0
			var tri := [[a, Vector2(ta, 0.5)], [b, Vector2(tb, 0.5)], [lb, Vector2(tb, v_edge)], [a, Vector2(ta, 0.5)], [lb, Vector2(tb, v_edge)], [la, Vector2(ta, v_edge)]]
			var nrm: Vector3 = (b - a).cross(out).normalized() * half
			if nrm.y < 0:
				nrm = -nrm
			for v in tri:
				st.set_normal(nrm)
				st.set_uv(v[1])
				st.add_vertex(v[0])


static func _date_palm(rnd: RandomNumberGenerator, low := false) -> ArrayMesh:
	var h := DATE_HEIGHT * rnd.randf_range(0.9, 1.1)
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _trunk(trunk, rnd, h, 0.42, 0.36, Vector2(rnd.randf_range(-0.05, 0.05), rnd.randf_range(-0.05, 0.05)), low)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 10 if low else 26
	for i in count:
		var layer := float(i % 3)
		var yaw := TAU * i / count + rnd.randf_range(-0.12, 0.12) + layer * 0.7
		var rise := deg_to_rad(lerpf(62.0, -12.0, layer / 2.0) + rnd.randf_range(-8, 8))
		_frond(leaves, top + Vector3(0, 0.1 - layer * 0.25, 0), yaw, rise, rnd.randf_range(3.6, 4.6), rnd.randf_range(0.5, 0.8), 0.8 if low else 0.62, 2 if low else 7)
	var mesh := trunk.commit()
	mesh.surface_set_material(0, bark_material())
	leaves.generate_tangents()
	leaves.commit(mesh)
	mesh.surface_set_material(1, leaf_material("palm_frond", top, 0.1))
	return mesh


static func _fan_palm(rnd: RandomNumberGenerator, low := false) -> ArrayMesh:
	var h := FAN_HEIGHT * rnd.randf_range(0.92, 1.08)
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := _trunk(trunk, rnd, h, 0.3, 0.22, Vector2(rnd.randf_range(-0.04, 0.04), rnd.randf_range(-0.04, 0.04)), low)
	var mesh := trunk.commit()
	mesh.surface_set_material(0, bark_material())
	# the skirt of dry fronds below the crown
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 10
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var up0 := top + Vector3(cos(a0), 0, sin(a0)) * 0.42
		var up1 := top + Vector3(cos(a1), 0, sin(a1)) * 0.42
		var dn0 := top + Vector3(cos(a0) * 0.5, -1.1, sin(a0) * 0.5)
		var dn1 := top + Vector3(cos(a1) * 0.5, -1.1, sin(a1) * 0.5)
		var nrm := Vector3(cos((a0 + a1) / 2), 0.2, sin((a0 + a1) / 2)).normalized()
		for v in [[up0, Vector2(0, 0)], [dn1, Vector2(1, 1)], [up1, Vector2(1, 0)], [up0, Vector2(0, 0)], [dn0, Vector2(0, 1)], [dn1, Vector2(1, 1)]]:
			skirt.set_normal(nrm)
			skirt.set_uv(v[1])
			skirt.add_vertex(v[0])
	skirt.commit(mesh)
	mesh.surface_set_material(1, skirt_material())
	# the fans, each on a stalk, facing out and up
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 12 if low else 28
	for i in count:
		var yaw := TAU * i / count + rnd.randf_range(-0.15, 0.15)
		var dir := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-sin(yaw), 0, cos(yaw))
		var rise := deg_to_rad(rnd.randf_range(-15, 55))
		var stalk_end := top + (dir * cos(rise) + Vector3.UP * sin(rise)) * 1.3
		var size := rnd.randf_range(2.6, 3.2)
		# the fan stands across its stalk, facing out, bending out at the top
		var lean := (Vector3.UP * cos(rise) - dir * sin(rise)).normalized()
		var base := stalk_end
		var mid := base + lean * size * 0.28 + dir * size * 0.08
		var tip := mid + (lean + dir * 0.7).normalized() * size * 0.3
		var face := dir
		for v in [[base - side * size * 0.08, Vector2(0.45, 1)], [base + side * size * 0.08, Vector2(0.55, 1)], [mid + side * size * 0.5, Vector2(1, 0.45)],
				[base - side * size * 0.08, Vector2(0.45, 1)], [mid + side * size * 0.5, Vector2(1, 0.45)], [mid - side * size * 0.5, Vector2(0, 0.45)],
				[mid - side * size * 0.5, Vector2(0, 0.45)], [mid + side * size * 0.5, Vector2(1, 0.45)], [tip + side * size * 0.45, Vector2(1, 0)],
				[mid - side * size * 0.5, Vector2(0, 0.45)], [tip + side * size * 0.45, Vector2(1, 0)], [tip - side * size * 0.45, Vector2(0, 0)]]:
			leaves.set_normal((face + Vector3.UP * 0.4).normalized())
			leaves.set_uv(v[1])
			leaves.add_vertex(v[0])
		# its stalk, as a thin strip of frond texture's base
		for v in [[top, Vector2(0.49, 0.99)], [stalk_end, Vector2(0.49, 0.95)], [stalk_end + Vector3.UP * 0.06, Vector2(0.51, 0.95)],
				[top, Vector2(0.49, 0.99)], [stalk_end + Vector3.UP * 0.06, Vector2(0.51, 0.95)], [top + Vector3.UP * 0.06, Vector2(0.51, 0.99)]]:
			leaves.set_normal(Vector3.UP)
			leaves.set_uv(v[1])
			leaves.add_vertex(v[0])
	leaves.generate_tangents()
	leaves.commit(mesh)
	mesh.surface_set_material(2, leaf_material("palm_fan", top, 0.06, Color(0.78, 0.8, 0.74)))
	return mesh
