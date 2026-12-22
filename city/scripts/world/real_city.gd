# A city built from its real map (assets/maps/<city>/, made from
# OpenStreetMap and elevation data by tools/osm_city.py): the real hills,
# every real street painted on the ground, every real building's footprint
# raised with the facade kit, the real coast with its quays and the sea,
# palms and lamps along the real boulevards, bridges, and the landmarks at
# their real spots. It gives the game the same things as the hand-built
# CityBuilder (places, markers, where to start, height_at), plus the street
# graph that traffic and people follow.
class_name RealCity
extends CityBuilder

const MAPS := "res://assets/maps/%s/"
const GRID := 8.0       # metres between two heights of the ground
const CHUNK := 32       # the ground is drawn in chunks of 32 x 32 cells
const GROUND_NEAR := 650.0   # beyond this a chunk of ground is drawn lighter
const BUILDINGS_FAR := 2600.0
# The ground and the buildings get the lamps' light from the lamp map, so
# they are drawn on a layer of their own that the real lights around Nemla
# (StreetLights) leave alone.
const MAPPED := 1 << 4

var map := {}
var data := PackedByteArray()
var heights := PackedFloat32Array()
var nx := 0
var nz := 0
var width := 0.0
var depth := 0.0
var paint: Texture2D
var lamp_map: Texture2D   # the street lamps' light at night (R how much, GB from where)
var graph := {}       # nodes, edges, adj, cells (see _graph)
var tram_lines := []  # PackedVector3Array each
var details: NearDetails
var dress: StreetDress    # crossings, rails, signs, benches
var lights: StreetLights


static func has_map(id: String) -> bool:
	return FileAccess.file_exists(MAPS % id + "map.json")


func build(what: Dictionary) -> void:
	var id: String = what.id
	var dir := MAPS % id
	map = JSON.parse_string(FileAccess.get_file_as_string(dir + "map.json"))
	data = FileAccess.get_file_as_bytes(dir + "city.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	width = map.size[0]
	depth = map.size[1]
	nx = int(map.grid[0])
	nz = int(map.grid[1])
	heights = _floats(map.heights)
	city = {"id": id, "name": map.get("name", id), "car": [map.car[0], map.car[2], map.car[3]], "tiles": map.get("tiles", false)}
	if map.has("lamp"):
		city["lamp"] = Color(map.lamp)
	rnd.seed = hash(id)
	fall_y = -3.0
	bounds = Rect2(-width / 2 + 24, -depth / 2 + 24, width - 48, depth - 48)
	paint = load(dir + "paint.png")
	lamp_map = load(dir + "lamps.png") if ResourceLoader.exists(dir + "lamps.png") else null
	lights = StreetLights.new()
	lights.color = city.get("lamp", Color("#ffc980"))
	add_child(lights)
	_terrain(load(dir + "cover.png"))
	_shells()
	_sea()
	_props()
	_roofs()
	_graph(JSON.parse_string(FileAccess.get_file_as_string(dir + "roads.json")))
	dress = StreetDress.new()
	dress.build(self)
	for lm in map.landmarks:
		var spec: Dictionary = lm.duplicate()
		spec["at"] = [lm.x, lm.z]
		if lm.get("far", false):
			_far_shore(Vector3(lm.x, lm.y, lm.z))
		if _knows(spec.kind):
			Landmarks.build(self, spec)
	for p in map.places:
		add_place(p.id, p.name, Vector3(p.x, p.y, p.z))
	for m in map.markers:
		markers.append({"kind": m.kind, "id": m.id, "pos": Vector3(m.x, m.y, m.z)})
	spawn = Vector3(map.spawn[0], map.spawn[1] + 0.6, map.spawn[2])
	spawn_yaw = map.get("spawn_yaw", 0.0)
	batch.build(self, 0.0, true, 256.0)
	_walls()
	details = NearDetails.new()
	details.setup(self)
	add_child(details)
	data = PackedByteArray()  # all read: free the 40 MB


# True if landmarks.gd can build this kind of landmark.
static func _knows(kind: String) -> bool:
	for m in (Landmarks as Script).get_script_method_list():
		if m.name == kind:
			return true
	return false


# --- reading city.bin ------------------------------------------------------------
func _bytes(at: Array) -> PackedByteArray:
	return data.slice(int(at[0]), int(at[0]) + int(at[1]))


func _floats(at: Array) -> PackedFloat32Array:
	return _bytes(at).to_float32_array()


func _points(at: Array) -> PackedVector3Array:
	return _bytes(at).to_vector3_array()


# --- the ground -----------------------------------------------------------------
# The ground's height at (x, z): between the four heights around it.
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + width / 2) / GRID, 0.0, nx - 1.001)
	var fz := clampf((z + depth / 2) / GRID, 0.0, nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := iz * nx + ix
	return lerpf(lerpf(heights[k], heights[k + 1], tx), lerpf(heights[k + nx], heights[k + nx + 1], tx), tz)


# The height of the ground as it is drawn at (x, z): each square of the
# grid is two flat triangles (see _grid_indices), which is a few centimetres
# off height_at() where the ground bends. For what must lie on the ground.
func surface_at(x: float, z: float) -> float:
	var fx := clampf((x + width / 2) / GRID, 0.0, nx - 1.001)
	var fz := clampf((z + depth / 2) / GRID, 0.0, nz - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := iz * nx + ix
	var a := heights[k]
	var d := heights[k + nx + 1]
	if tx >= tz:
		var b := heights[k + 1]
		return a + (b - a) * tx + (d - b) * tz
	var c := heights[k + nx]
	return a + (d - c) * tx + (c - a) * tz


# Which way is up on the ground at (x, z).
func normal_at(x: float, z: float) -> Vector3:
	var e := 2.0
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


static func _grid_indices(n: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(n * n * 6)
	var k := 0
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + n + 1
			var d := c + 1
			for v in [a, b, d, a, d, c]:  # clockwise seen from above
				out[k] = v
				k += 1
	return out


# What each city's pavements are laid with: [photo, metres it covers, tint],
# and how much of its kerbs is painted red and white.
const PAVING := {
	"alger": ["checker", 2.6, Color(1.0, 0.97, 0.94), 0.35],
	"oran": ["pavers", 2.4, Color(1.0, 0.98, 0.95), 0.3],
	"constantine": ["pavers", 2.4, Color(0.96, 0.93, 0.9), 0.2],
	"bejaia": ["checker", 2.6, Color(1.0, 0.98, 0.96), 0.3],
}


func ground_material(cover: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/world/ground.gdshader")
	m.set_shader_parameter("paint", paint)
	m.set_shader_parameter("cover", cover)
	var paving: Array = PAVING.get(city.id, PAVING.oran)
	for pair in [["asphalt_tex", "asphalt_diff"], ["asphalt_nor", "asphalt_nor"], ["paving_tex", paving[0] + "_diff"], ["paving_nor", paving[0] + "_nor"],
			["setts_tex", "cobble_diff"], ["setts_nor", "cobble_nor"], ["grass_tex", "grass_diff"], ["earth_tex", "sand_diff"], ["rock_tex", "rock_diff"],
			["bank_tex", "stone_bricks_diff"]]:
		m.set_shader_parameter(pair[0], load("res://assets/real/%s.jpg" % pair[1]))
	m.set_shader_parameter("paving_scale", paving[1])
	m.set_shader_parameter("paving_tint", paving[2])
	m.set_shader_parameter("painted_kerbs", paving[3])
	m.set_shader_parameter("setts_in_town", float(map.get("setts", 0.0)))
	_lamp_light(m)
	return m


# The street lamps' light at night, baked by tools/bake_lamps.py: the ground
# and the buildings read it instead of being lit by thousands of lamps.
func _lamp_light(m: ShaderMaterial) -> void:
	m.set_shader_parameter("lamps", lamp_map)
	m.set_shader_parameter("map_size", Vector2(width, depth))
	m.set_shader_parameter("lamp_color", lights.color)


func _terrain(cover: Texture2D) -> void:
	var t: Dictionary = map.terrain
	var cw := int(t.chunks[0])
	var cd := int(t.chunks[1])
	var per := (CHUNK + 1) * (CHUNK + 1) * 12
	var low := CHUNK / 4
	var per_low := (low + 1) * (low + 1) * 12
	var v := _bytes(t.v)
	var n := _bytes(t.n)
	var lv := _bytes(t.lv)
	var ln := _bytes(t.ln)
	var idx := _grid_indices(CHUNK)
	var idx_low := _grid_indices(low)
	var mat := ground_material(cover)
	var span := CHUNK * GRID
	for cz in cd:
		for cx in cw:
			var k := cz * cw + cx
			var centre := Vector3((cx + 0.5) * span - width / 2, 0, (cz + 0.5) * span - depth / 2)
			for lod in 2:
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				if lod == 0:
					arrays[Mesh.ARRAY_VERTEX] = v.slice(k * per, (k + 1) * per).to_vector3_array()
					arrays[Mesh.ARRAY_NORMAL] = n.slice(k * per, (k + 1) * per).to_vector3_array()
					arrays[Mesh.ARRAY_INDEX] = idx
				else:
					arrays[Mesh.ARRAY_VERTEX] = lv.slice(k * per_low, (k + 1) * per_low).to_vector3_array()
					arrays[Mesh.ARRAY_NORMAL] = ln.slice(k * per_low, (k + 1) * per_low).to_vector3_array()
					arrays[Mesh.ARRAY_INDEX] = idx_low
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.material_override = mat
				mi.layers = MAPPED
				mi.position = centre
				# the ground takes shadows but casts none (a smooth hill in a
				# low sun would shadow itself in ripples)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if lod == 0:
					mi.visibility_range_end = GROUND_NEAR
					mi.visibility_range_end_margin = 20.0
				else:
					mi.visibility_range_begin = GROUND_NEAR
					mi.visibility_range_begin_margin = 20.0
				add_child(mi)
	# one height field for everything that walks or drives
	var shape := HeightMapShape3D.new()
	shape.map_width = nx
	shape.map_depth = nz
	shape.map_data = heights
	var body := StaticBody3D.new()
	body.name = "Ground"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.scale = Vector3(GRID, 1.0, GRID)
	body.add_child(cs)
	add_child(body)


# --- buildings --------------------------------------------------------------------
func _shells() -> void:
	var cell: float = map.bcell
	var tiles: bool = map.get("tiles", false)
	for b in map.buildings:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points(b.v)
		arrays[Mesh.ARRAY_NORMAL] = _points(b.n)
		arrays[Mesh.ARRAY_TEX_UV] = _bytes(b.uv).to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = _bytes(b.uv2).to_vector2_array()
		arrays[Mesh.ARRAY_CUSTOM0] = _floats(b.c)
		arrays[Mesh.ARRAY_INDEX] = _bytes(b.i).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Facades.city_material(b.style, tiles)
		_lamp_light(mi.material_override)
		mi.layers = MAPPED
		mi.position = Vector3((b.cell[0] + 0.5) * cell - width / 2, 0, (b.cell[1] + 0.5) * cell - depth / 2)
		mi.visibility_range_end = BUILDINGS_FAR
		add_child(mi)
	var solid := StaticBody3D.new()
	solid.name = "Buildings"
	add_child(solid)
	for c in map.collision:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(_points(c.f))
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3((c.cell[0] + 0.5) * cell - width / 2, 0, (c.cell[1] + 0.5) * cell - depth / 2)
		solid.add_child(cs)


# Water tanks and satellite dishes on the roofs.
func _roofs() -> void:
	var r := _floats(map.roofs)
	for key in ["tank_blue", "tank_steel", "dish"]:
		batch.set_range(key, 0.0, 300.0)
		batch.no_shadow(key)
	var k := 0
	while k < r.size():
		var id := int(r[k + 5])
		var size: float = r[k + 3]
		var count := int(Facades.chance(id, 0, 0, 0, 21) * 3.0) if size > 7.0 else 0
		for j in count:
			var p := Vector3(r[k] + (Facades.chance(id, j, 1, 0, 22) - 0.5) * size * 0.5, r[k + 1], r[k + 2] + (Facades.chance(id, j, 2, 0, 22) - 0.5) * size * 0.5)
			var roll := Facades.chance(id, j, 3, 0, 23)
			if roll < 0.5:
				var blue := roll < 0.3
				batch.add("tank_blue" if blue else "tank_steel", Kit.mesh("cyl"), Facades.plain(Color("#2f6fb4") if blue else Color("#c8cacc"), 0.4 if blue else 0.3, 0.0 if blue else 0.7),
						Transform3D(Basis.from_scale(Vector3(1.2, 1.5, 1.2)), p + Vector3(0, 0.75, 0)))
			else:
				batch.add("dish", Facades.dish_mesh(), Facades.plain(Color("#ecebe6"), 0.4),
						Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.7).rotated(Vector3.UP, roll * 40.0).scaled(Vector3(1.1, 1.1, 1.1)), p + Vector3(0, 0.9, 0)))
		k += 6


# --- the sea and the quays ---------------------------------------------------------
func _sea() -> void:
	var coast: Array = map.get("coast", [])
	if coast.is_empty():
		return
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(16000, 16000)
	sea.mesh = plane
	sea.material_override = Kit.water()
	sea.position = Vector3(0, -0.5, 0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# the quay wall down into the water, with a low stone edge along its top;
	# an unseen wall above the edge keeps Nemla and the cars out of the sea
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for line in coast:
		for i in line.size() - 1:
			var a := Vector3(line[i][0], line[i][1], line[i][2])
			var b := Vector3(line[i + 1][0], line[i + 1][1], line[i + 1][2])
			var n := (b - a).cross(Vector3.UP).normalized()
			var up := Vector3(0, 0.45, 0)
			var quad := [Vector3(a.x, -6, a.z), a + up, b + up, Vector3(b.x, -6, b.z)]
			for order in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
				for k in order:
					st.set_normal(n if order[1] == 1 else -n)
					st.add_vertex(quad[k])
			# the edge's top, 40 cm wide
			var w := n * 0.2
			var top := [a + up - w, b + up - w, b + up + w, a + up + w]
			for order in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
				for k in order:
					st.set_normal(Vector3.UP)
					st.add_vertex(top[k])
			var high := Vector3(0, 2.2, 0)
			for p in [Vector3(a.x, -6, a.z), a + high, b + high, Vector3(a.x, -6, a.z), b + high, Vector3(b.x, -6, b.z)]:
				faces.append(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Kit.surface("concrete")
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "Quays"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# A strip of far shore under a landmark that stands outside the map (the
# Djamaa El Djazair across the bay of Algiers).
func _far_shore(at: Vector3) -> void:
	Kit.box(self, Vector3(900, 8, 700), at + Vector3(0, -4.05, 0), Kit.surface("sand"), true)


# --- palms, lamps, trees --------------------------------------------------------
func _props() -> void:
	var p := _floats(map.props)
	var lamp_color: Color = city.get("lamp", Color("#ffd28a"))
	for v in 2:
		batch.set_range("tree%d" % v, 0.0, 180.0)
		batch.set_range("treelow%d" % v, 180.0, 900.0)
		batch.no_shadow("treelow%d" % v)
	batch.no_shadow("trunk_lights")
	batch.set_range("flag3.0true", 0.0, 260.0)
	batch.no_shadow("flag3.0true")
	batch.set_range("trunk_lights", 0.0, 420.0)
	var paints := [Color("#f4f2ec"), Color("#f4f2ec"), Color("#d9d9d4"), Color("#c8c8c4"), Color("#2f3438"), Color("#8a1f2a"), Color("#3d5a7a"), Color("#e8e2d0"),
			Color("#9aa0a4"), Color("#1f2428"), Color("#b8442a"), Color("#4a6a52")]
	var kinds := ["petite", "berline", "petite", "suv", "berline", "petite"]
	for kind in ["petite", "berline", "suv"]:
		batch.set_range("parked_" + kind, 0.0, 180.0)
	var k := 0
	while k < p.size():
		var pos := Vector3(p[k + 1], p[k + 2], p[k + 3])
		var seed := int(p[k + 5])
		match int(p[k]):
			0, 3:
				var h := 8.0 + Facades.chance(seed, 0, 0, 0, 31) * 3.0
				Kit.palm(batch, pos, h, seed)
				if int(p[k]) == 3:
					# a trunk wrapped in strings of green, white and red lights
					for j in 15:
						batch.add("trunk_lights", Kit.mesh("cyl"), Kit.bulbs(1.5), Transform3D(Basis.from_scale(Vector3(0.74, 0.09, 0.74)), pos + Vector3(0, 0.5 + j * 0.36, 0)),
								Kit.FLAG[(j / 5) % 3])
			1:
				Kit.lamp(batch, pos, p[k + 4], lamp_color, false)  # its light on the ground is in the lamp map
				lights.add_lamp(pos + Vector3(sin(p[k + 4]), 5.0, cos(p[k + 4])))
			2:
				var v := seed % 2
				var basis := Basis(Vector3.UP, Facades.chance(seed, 0, 0, 0, 33) * TAU).scaled(Vector3.ONE * (4.5 + Facades.chance(seed, 0, 0, 0, 32) * 3.5) / 6.0)
				batch.add("tree%d" % v, Plants.tree(v), null, Transform3D(basis, pos))
				batch.add("treelow%d" % v, Plants.tree(v, true), null, Transform3D(basis, pos))
			5:
				Landmarks.flag(batch, pos, 3.0, p[k + 4], true)
			4:
				var kind: String = kinds[seed % kinds.size()]
				var up := normal_at(pos.x, pos.z)
				var basis := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, p[k + 4])
				batch.add("parked_" + kind, Models.parked(kind), null, Transform3D(basis, pos), paints[(seed / 7) % paints.size()])
				lights.add_parked(pos, p[k + 4], 4.4)
		k += 6


# --- the streets as a graph ---------------------------------------------------------
# nodes: PackedVector3Array. edges: { a, b, k (kind), w (width), o (one-way),
# walk, n (name), br (bridge), pts: PackedVector3Array from a to b, cum:
# distance along at each point, len }. adj: for each node, its edges.
# cells: Vector2i (128 m squares) -> edges whose middle is there.
const GRAPH_CELL := 128.0


func _graph(raw: Dictionary) -> void:
	var nodes := PackedVector3Array()
	for n in raw.nodes:
		nodes.append(Vector3(n[0], n[1], n[2]))
	var edges := []
	var adj := []
	adj.resize(nodes.size())
	for i in nodes.size():
		adj[i] = []
	var cells := {}
	for e in raw.edges:
		var a := int(e.a)
		var b := int(e.b)
		var pts := PackedVector3Array([nodes[a]])
		var flat: Array = e.p
		for i in range(0, flat.size(), 3):
			pts.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
		pts.append(nodes[b])
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			cum.append(cum[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length())
		if cum[cum.size() - 1] < 0.5:
			continue
		var edge := {"a": a, "b": b, "k": e.k, "w": float(e.w), "o": int(e.o) == 1, "walk": int(e.walk) == 1, "n": e.n, "br": int(e.br) == 1,
				"pts": pts, "cum": cum, "len": cum[cum.size() - 1]}
		var id := edges.size()
		edges.append(edge)
		adj[a].append(id)
		adj[b].append(id)
		var mid := pts[pts.size() / 2]
		var cell := Vector2i(floori(mid.x / GRAPH_CELL), floori(mid.z / GRAPH_CELL))
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(id)
	graph = {"nodes": nodes, "edges": edges, "adj": adj, "cells": cells}
	for line in raw.get("tram", []):
		var pts := PackedVector3Array()
		for q in line:
			pts.append(Vector3(q[0], q[1], q[2]))
		tram_lines.append(pts)
	_bridges(raw.get("bridges", []))


# The point `s` metres along an edge from its a end, and the way it heads.
static func along(edge: Dictionary, s: float) -> Array:
	var cum: PackedFloat32Array = edge.cum
	var pts: PackedVector3Array = edge.pts
	var i := 0
	var last := cum.size() - 2
	while i < last and cum[i + 1] < s:
		i += 1
	var seg := maxf(cum[i + 1] - cum[i], 0.001)
	var t := clampf((s - cum[i]) / seg, 0.0, 1.0)
	return [pts[i].lerp(pts[i + 1], t), (pts[i + 1] - pts[i]).normalized()]


# The name of the street nearest to p (within `reach` m), or "".
func street_at(p: Vector3, reach := 30.0) -> String:
	var best := ""
	var best_d := reach
	var cell := Vector2i(floori(p.x / GRAPH_CELL), floori(p.z / GRAPH_CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in graph.cells.get(cell + Vector2i(dx, dz), []):
				var e: Dictionary = graph.edges[id]
				if e.n == "":
					continue
				var pts: PackedVector3Array = e.pts
				for i in pts.size() - 1:
					var q := Geometry3D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
					var d := Vector2(q.x - p.x, q.z - p.z).length()
					if d < best_d:
						best_d = d
						best = e.n
	return best


# Bridges: a deck with low walls from one bank to the other, on piers.
func _bridges(spans: Array) -> void:
	if spans.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Bridges"
	add_child(body)
	var concrete := Kit.surface("concrete")
	var asphalt := Kit.surface("asphalt")
	for span in spans:
		var w: float = float(span.w) + 1.6
		var pts: Array = span.p
		var run := 0.0
		for i in pts.size() - 1:
			var a := Vector3(pts[i][0], pts[i][1], pts[i][2])
			var b := Vector3(pts[i + 1][0], pts[i + 1][1], pts[i + 1][2])
			var length := a.distance_to(b)
			if length < 0.3:
				continue
			var mid := (a + b) / 2
			var basis := Basis.looking_at((b - a).normalized(), Vector3.UP)
			var deck := Transform3D(basis.scaled(Vector3(w, 0.9, length + 0.3)), mid + Vector3(0, -0.47, 0))
			batch.add("bridge", Kit.mesh("box"), concrete, deck)
			batch.add("bridge_road", Kit.mesh("box"), asphalt if int(span.walk) == 0 else Kit.surface("cobble"),
					Transform3D(basis.scaled(Vector3(w - 1.0, 0.06, length + 0.3)), mid + Vector3(0, 0.0, 0)))
			for side in [-1.0, 1.0]:
				batch.add("bridge", Kit.mesh("box"), concrete, Transform3D(basis.scaled(Vector3(0.3, 1.0, length + 0.3)), mid + basis.x * side * (w / 2 - 0.15) + Vector3(0, 0.5, 0)))
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(w, 0.9, length + 0.3)
			cs.shape = box
			cs.transform = Transform3D(basis, mid + Vector3(0, -0.45, 0))
			body.add_child(cs)
			for side in [-1.0, 1.0]:
				var rail := CollisionShape3D.new()
				var rb := BoxShape3D.new()
				rb.size = Vector3(0.3, 1.4, length + 0.3)
				rail.shape = rb
				rail.transform = Transform3D(basis, mid + basis.x * side * (w / 2 - 0.15) + Vector3(0, 0.7, 0))
				body.add_child(rail)
			# a pier where the ground is far below
			run += length
			if run > 28.0:
				run = 0.0
				var drop := mid.y - 0.9 - height_at(mid.x, mid.z)
				if drop > 3.0 and drop < 200.0:
					batch.add("bridge", Kit.mesh("box"), concrete, Transform3D(Basis(Vector3.UP, atan2(basis.z.x, basis.z.z)).scaled(Vector3(w * 0.7, drop + 1.0, 1.6)), mid + Vector3(0, -0.9 - drop / 2, 0)))


# Unseen walls at the edge of the map, high enough for the hills.
func _walls() -> void:
	var b := bounds
	for side in [[Vector3(b.size.x, 700, 2), Vector3(b.get_center().x, 300, b.position.y)], [Vector3(b.size.x, 700, 2), Vector3(b.get_center().x, 300, b.end.y)],
			[Vector3(2, 700, b.size.y), Vector3(b.position.x, 300, b.get_center().y)], [Vector3(2, 700, b.size.y), Vector3(b.end.x, 300, b.get_center().y)]]:
		Kit.add_collision(self, side[0], side[1])
