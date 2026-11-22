# Street furniture built once and copied everywhere: the cast-iron street
# lamp of Algiers' boulevards (fluted base, slim post, swan-neck arm and a
# lantern that lights up at night).
class_name Props

static var _meshes := {}


# A shape turned round the y axis from a profile of (radius, height) points.
static func _lathe(st: SurfaceTool, profile: Array, sides := 10, at := Vector3.ZERO) -> void:
	for j in profile.size() - 1:
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()  # outward normal in (r, y)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var q := [at + d0 * p0.x + Vector3.UP * p0.y, at + d1 * p0.x + Vector3.UP * p0.y, at + d1 * p1.x + Vector3.UP * p1.y, at + d0 * p1.x + Vector3.UP * p1.y]
			var nrm := [(d0 * slope.x + Vector3.UP * slope.y).normalized(), (d1 * slope.x + Vector3.UP * slope.y).normalized()]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nrm[0] if k in [0, 3] else nrm[1])
				st.add_vertex(q[k])


# A thin tube along a list of points.
static func _tube(st: SurfaceTool, pts: Array, r: float, sides := 6) -> void:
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
			var q := [a + o0 * r, b + o0 * r, b + o1 * r, a + o1 * r]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_normal((o0 if k in [0, 1] else o1))
				st.add_vertex(q[k])


# The lamp: iron (surface 0) and its lantern glass (surface 1, glowing in
# `light` at night). The arm reaches +x, the lantern 1 m out, 5.4 m up.
static func lamp(light: Color) -> ArrayMesh:
	var key := light.to_html()
	if _meshes.has(key):
		return _meshes[key]
	var iron := SurfaceTool.new()
	iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(iron, [Vector2(0.26, 0.0), Vector2(0.26, 0.14), Vector2(0.2, 0.2), Vector2(0.17, 0.5), Vector2(0.2, 0.56), Vector2(0.11, 0.7),
			Vector2(0.09, 0.75), Vector2(0.08, 2.4), Vector2(0.1, 2.45), Vector2(0.1, 2.55), Vector2(0.075, 2.6), Vector2(0.06, 5.25),
			Vector2(0.09, 5.32), Vector2(0.05, 5.5), Vector2(0.0, 5.62)])
	# swan-neck arm
	var arm := []
	for i in 9:
		var t := float(i) / 8
		arm.append(Vector3(t * 1.0, 5.0 + sin(t * PI * 0.85) * 0.55, 0))
	_tube(iron, arm, 0.035)
	_tube(iron, [Vector3(0.15, 5.05, 0), Vector3(0.55, 5.42, 0)], 0.02)
	var tip: Vector3 = arm[arm.size() - 1]
	# the lantern's cap and bottom
	_lathe(iron, [Vector2(0.0, 0.18), Vector2(0.24, 0.0), Vector2(0.24, -0.04), Vector2(0.0, -0.04)], 8, tip + Vector3(0, -0.05, 0))
	_lathe(iron, [Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.14, 0.04), Vector2(0.0, 0.06)], 8, tip + Vector3(0, -0.52, 0))
	var mesh := iron.commit()
	mesh.surface_set_material(0, Kit.color(Color("#25302b"), 0.45, 0.6))
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(glass, [Vector2(0.12, 0.0), Vector2(0.19, 0.42), Vector2(0.0, 0.42)], 8, tip + Vector3(0, -0.5, 0))
	glass.commit(mesh)
	mesh.surface_set_material(1, Kit.glow(light, 4.0, Color("#e8e4d8")))
	_meshes[key] = mesh
	return mesh
