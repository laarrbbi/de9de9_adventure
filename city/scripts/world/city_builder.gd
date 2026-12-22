# Builds a city from its description in cities.gd: the ground, hills, the
# street grid with its blocks of buildings, the seafront, the landmarks,
# and what the game needs to know about it (places for jobs, lanes for
# traffic, walks for people, roads for the minimap, where to start).
class_name CityBuilder
extends Node3D

const FLOOR := 3.2
const NEAR := 170.0  # how close the camera must be for a block's fine details
const CELL := 160.0  # the city's repeated things are drawn in cells this big

var city: Dictionary
var batch := Batch.new()
var places := {}      # place id → position, for jobs
var place_names := {} # place id → name shown to the player
var markers := []     # { kind: station | dealer | house, id, pos }
var roads := []       # { a: Vector2, b: Vector2, w } for the minimap
var lanes := []       # traffic loops: Array of Vector3
var walks := []       # pedestrian loops: Array of Vector3
var groups := []      # people standing together: Vector3
var hills := []       # { at: Vector2, radius, height }
var spawn := Vector3.ZERO
var spawn_yaw := 0.0
var bounds := Rect2()
var gorge := {}
var rnd := RandomNumberGenerator.new()
var _buildings := 0
var fall_y := -25.0  # below this Nemla has fallen out of the world
var hills_near := Batch.new()  # hill houses have no close-up details: never filled


func build(data: Dictionary) -> void:
	city = data
	Facades.ground_at = Callable()  # a hand-built city's pavements are level
	rnd.seed = hash(data.id)
	gorge = data.get("gorge", {})
	hills = data.get("hills", [])
	var g: Dictionary = data.grid
	bounds = Rect2(g.x0 - g.road * 2, g.z0 - g.road * 2, grid_width() + g.road * 4, grid_depth() + g.road * 4)
	bounds = bounds.merge(data.get("extra_bounds", bounds))
	_ground()
	for hill in hills:
		_hill(hill)
	hills_near.build(self, NEAR)
	_grid()
	if data.has("coast"):
		_coast(data.coast)
	if not gorge.is_empty():
		_gorge()
	for lm in data.landmarks:
		Landmarks.build(self, lm)
	for p in data.places:
		add_place(p.id, p.name, Vector3(p.at[0], height_at(p.at[0], p.at[1]), p.at[1]))
	for m in data.markers:
		markers.append({"kind": m.kind, "id": m.id, "pos": Vector3(m.at[0], height_at(m.at[0], m.at[1]), m.at[1])})
	spawn = Vector3(data.spawn[0], height_at(data.spawn[0], data.spawn[1]) + 0.5, data.spawn[1])
	spawn_yaw = data.get("spawn_yaw", 0.0)
	batch.build(self, 0.0, true, CELL)
	_walls()


func add_place(id: String, name: String, pos: Vector3) -> void:
	places[id] = pos
	place_names[id] = name


# --- Grid -----------------------------------------------------------------
func grid_width() -> float:
	var g: Dictionary = city.grid
	return g.cols * g.bw + (g.cols - 1) * g.road


func grid_depth() -> float:
	var g: Dictionary = city.grid
	return g.rows * g.bd + (g.rows - 1) * g.road


func block_rect(i: int, j: int) -> Rect2:
	var g: Dictionary = city.grid
	return Rect2(g.x0 + i * (g.bw + g.road), g.z0 + j * (g.bd + g.road), g.bw, g.bd)


func in_gorge(x0: float, x1: float) -> bool:
	return not gorge.is_empty() and x1 > gorge.x - gorge.width / 2 and x0 < gorge.x + gorge.width / 2


func _grid() -> void:
	var g: Dictionary = city.grid
	var reserved: Dictionary = city.get("reserved", {})
	var asphalt := Kit.ground("asphalt", 6)
	var x_end: float = g.x0 + grid_width()
	var z_end: float = g.z0 + grid_depth()
	# Roads between and around the blocks.
	for j in g.rows + 1:
		var z: float = g.z0 - g.road / 2 + j * (g.bd + g.road)
		if gorge.is_empty():
			_road(Vector2(g.x0 - g.road, z), Vector2(x_end + g.road, z), g.road, asphalt)
		else:
			_road(Vector2(g.x0 - g.road, z), Vector2(gorge.x - gorge.width / 2 - 2, z), g.road, asphalt)
			_road(Vector2(gorge.x + gorge.width / 2 + 2, z), Vector2(x_end + g.road, z), g.road, asphalt)
	for i in g.cols + 1:
		var x: float = g.x0 - g.road / 2 + i * (g.bw + g.road)
		if in_gorge(x - g.road / 2, x + g.road / 2):
			continue
		_road(Vector2(x, g.z0 - g.road), Vector2(x, z_end + g.road), g.road, asphalt)
	# Blocks.
	for j in g.rows:
		for i in g.cols:
			var r := block_rect(i, j)
			if in_gorge(r.position.x, r.end.x):
				continue
			var kind: String = reserved.get("%d,%d" % [i, j], "build")
			_sidewalk(r)
			match kind:
				"build":
					_block(r)
				"plaza":
					_plaza(r)
				"park":
					_park(r)
			walks.append(_loop(r.grow(-1.6), 0.0))
	# Traffic: loops around groups of 2 × 2 blocks, on the right-hand lane.
	for j in range(0, g.rows, 2):
		for i in range(0, g.cols, 2):
			var a := block_rect(i, j)
			var b := block_rect(mini(i + 1, g.cols - 1), mini(j + 1, g.rows - 1))
			var rect := Rect2(a.position, b.end - a.position).grow(g.road / 2)
			if not gorge.is_empty() and in_gorge(rect.position.x, rect.end.x):
				continue
			lanes.append(_loop(rect.grow(-3.0), 0.0, true))
	for road in city.get("extra_roads", []):
		_road(Vector2(road.a[0], road.a[1]), Vector2(road.b[0], road.b[1]), road.w, asphalt)
	for lane in city.get("extra_lanes", []):
		lanes.append(lane.map(func(p): return Vector3(p[0], 0, p[1])))
	if city.has("tram"):
		var t: Dictionary = city.tram
		for s in [-1, 1]:
			var a := Vector3(t.a[0] + s * 0.75, 0.03, t.a[1])
			var c := Vector3(t.b[0] + s * 0.75, 0.03, t.b[1])
			batch.add("rail", Kit.mesh("box"), Kit.color(Color("#6f7478"), 0.3, 0.8), Kit.at((a + c) / 2, Vector3(0.12, 0.06, a.distance_to(c))))
	# Palms along the boulevards.
	for blv in city.get("boulevards", []):
		var a := Vector3(blv.a[0], 0, blv.a[1])
		var b := Vector3(blv.b[0], 0, blv.b[1])
		var n: int = int(a.distance_to(b) / blv.get("every", 14.0))
		var side: Vector3 = (b - a).normalized().cross(Vector3.UP) * blv.get("offset", 8.0)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			for s in ([-1, 1] if blv.get("both", true) else [1]):
				Kit.palm(batch, p + side * s, rnd.randf_range(8.0, 11.0), rnd.randi())


func _road(a: Vector2, b: Vector2, width: float, mat: Material) -> void:
	var length := a.distance_to(b)
	var mid := (a + b) / 2
	var horizontal := absf(b.x - a.x) > absf(b.y - a.y)
	var size := Vector3(length, 0.1, width) if horizontal else Vector3(width, 0.1, length)
	Kit.box(self, size, Vector3(mid.x, -0.05, mid.y), mat, false)
	roads.append({"a": a, "b": b, "w": width})
	# dashed centre line
	var dir := (b - a).normalized()
	var k := 0.0
	while k < length:
		var p := a + dir * k
		var dash := Vector3(3.0, 0.02, 0.18) if horizontal else Vector3(0.18, 0.02, 3.0)
		batch.add("dash", Kit.mesh("box"), Kit.color(Color("#f2efe4"), 0.6), Kit.at(Vector3(p.x, 0.01, p.y), dash))
		k += 7.0


func _sidewalk(r: Rect2) -> void:
	# the pavement stands 15 cm above the road, edged with a stone kerb;
	# people step up onto it, cars ride over it
	var c := r.get_center()
	var pave := Kit.box(self, Vector3(r.size.x - 0.4, 0.2, r.size.y - 0.4), Vector3(c.x, 0.05, c.y), Kit.ground("sidewalk", 4), false)
	pave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [[Vector3(r.size.x, 0.22, 0.25), Vector3(c.x, 0.04, r.position.y + 0.12)], [Vector3(r.size.x, 0.22, 0.25), Vector3(c.x, 0.04, r.end.y - 0.12)],
			[Vector3(0.25, 0.22, r.size.y), Vector3(r.position.x + 0.12, 0.04, c.y)], [Vector3(0.25, 0.22, r.size.y), Vector3(r.end.x - 0.12, 0.04, c.y)]]:
		batch.add("kerb", Kit.mesh("box"), Kit.surface("concrete", Color(1.08, 1.06, 1.02)), Transform3D(Basis.from_scale(side[0]), side[1]))
	_step(Vector3(r.size.x, 0.2, r.size.y), Vector3(c.x, 0.05, c.y))
	# street lamps at the block's corners and along its long sides
	var lamp_color: Color = city.get("lamp", Color("#ffd28a"))
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var inward: Vector2 = (r.get_center() - corner).normalized()
		var p: Vector2 = corner + inward * 1.2
		Kit.lamp(batch, Vector3(p.x, 0, p.y), atan2(-inward.x, -inward.y), lamp_color)


# Something people walk up onto but cars drive over (collision layer 4,
# which only people meet).
func _step(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 8
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	body.position = pos
	add_child(body)


# A block of buildings: four lots side by side, each with its own height and
# style, making one continuous street wall, shops on the ground floor. Their
# close-up details come in as one batch for the block.
func _block(r: Rect2) -> void:
	var inner := r.grow(-3.0)
	var half := inner.size / 2
	var near := Batch.new()
	for lot in [Rect2(inner.position, half), Rect2(inner.position + Vector2(half.x, 0), half),
			Rect2(inner.position + Vector2(0, half.y), half), Rect2(inner.position + half, half)]:
		var street := [is_equal_approx(lot.end.y, inner.end.y), is_equal_approx(lot.position.y, inner.position.y),
				is_equal_approx(lot.end.x, inner.end.x), is_equal_approx(lot.position.x, inner.position.x)]
		building(lot.grow(-0.05), rnd.randi_range(city.floors[0], city.floors[1]), "", 0.0, street, near)
	near.build(self, NEAR)


# One building (see facades.gd). Returns its height.
func building(lot: Rect2, floors: int, style := "", base_y := 0.0, street := [true, true, true, true], near: Batch = null) -> float:
	if style == "":
		style = _pick_style()
	var own := near == null
	if own:
		near = Batch.new()
	_buildings += 1
	var h := Facades.building(batch, near, self, lot, floors, style, _buildings, street, base_y, city.get("tiles", false))
	if own:
		near.build(self, NEAR)
	return h


func _pick_style() -> String:
	var styles: Dictionary = city.styles
	var total := 0.0
	for s in styles:
		total += styles[s]
	var x := rnd.randf() * total
	for s in styles:
		x -= styles[s]
		if x <= 0:
			return s
	return styles.keys()[0]


func _plaza(r: Rect2) -> void:
	Kit.box(self, Vector3(r.size.x, 0.1, r.size.y), Vector3(r.get_center().x, -0.02, r.get_center().y), Kit.ground("plaza", 6), false)
	var c := r.get_center()
	Kit.box(self, Vector3(6, 0.8, 6), Vector3(c.x, 0.4, c.y), Kit.color(Color("#e8e2d6")))
	Kit.piece(self, "cyl", Kit.at(Vector3(c.x, 0.85, c.y), Vector3(4.6, 0.1, 4.6)), Kit.color(Color("#5ab4d6"), 0.1))
	for k in 6:
		var a := TAU * k / 6.0
		Kit.palm(batch, Vector3(c.x + cos(a) * r.size.x * 0.36, 0, c.y + sin(a) * r.size.y * 0.36), rnd.randf_range(8, 10), rnd.randi())
	groups.append(Vector3(c.x + 6, 0, c.y + 4))


func _park(r: Rect2) -> void:
	Kit.box(self, Vector3(r.size.x - 4, 0.1, r.size.y - 4), Vector3(r.get_center().x, -0.01, r.get_center().y), Kit.ground("grass", 6), false)
	for k in 8:
		var p := Vector3(rnd.randf_range(r.position.x + 5, r.end.x - 5), 0, rnd.randf_range(r.position.y + 5, r.end.y - 5))
		if rnd.randf() < 0.5:
			Kit.palm(batch, p, rnd.randf_range(7, 10), rnd.randi())
		else:
			tree(p, rnd.randf_range(4, 6))


func tree(p: Vector3, h: float) -> void:
	var v := rnd.randi() % 3
	batch.add("tree%d" % v, Plants.tree(v), null, Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3.ONE * h / 6.0), p))


# A closed loop around a rectangle. With `drive`, it runs clockwise on the
# right-hand side.
func _loop(r: Rect2, y: float, _drive := false) -> Array:
	return [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]


# --- Ground, hills, coast ----------------------------------------------------
func _ground() -> void:
	var b := bounds.grow(400)
	var mat: Material = Kit.ground(city.get("ground", "concrete"), 8)
	if city.has("coast"):
		# land only south of the seafront; the sea is to the north
		var z0: float = city.coast.z
		b = Rect2(Vector2(b.position.x, z0), Vector2(b.size.x, b.end.y - z0))
	if gorge.is_empty():
		Kit.box(self, Vector3(b.size.x, 1, b.size.y), Vector3(b.get_center().x, -0.6, b.get_center().y), mat)
	else:
		# two plateaus with the gorge between them
		var gx: float = gorge.x
		var w: float = gorge.width
		var left := Rect2(b.position, Vector2(gx - w / 2 - b.position.x, b.size.y))
		var right := Rect2(Vector2(gx + w / 2, b.position.y), Vector2(b.end.x - gx - w / 2, b.size.y))
		for part in [left, right]:
			Kit.box(self, Vector3(part.size.x, 1, part.size.y), Vector3(part.get_center().x, -0.6, part.get_center().y), mat)


# Height of the ground at (x, z): the hills are smooth bumps.
func height_at(x: float, z: float) -> float:
	var h := 0.0
	for hill in hills:
		var d := Vector2(x, z).distance_to(Vector2(hill.at[0], hill.at[1]))
		if d < hill.radius:
			var bump: float = hill.height * (cos(PI * d / hill.radius) + 1.0) / 2.0
			h = maxf(h, bump + _rough(hill, x - hill.at[0], z - hill.at[1], d))
	return h


# Ridges and gullies on mountains marked "rough", fading out at their foot.
static func _rough(hill: Dictionary, x: float, z: float, d: float) -> float:
	var r: float = hill.get("rough", 0.0)
	if r == 0.0:
		return 0.0
	var fade := clampf(1.0 - d / hill.radius, 0.0, 1.0) * 2.0
	return r * fade * (sin(x * 0.031 + z * 0.012) + 0.6 * sin(z * 0.047 - x * 0.021) + 0.4 * sin((x + z) * 0.09))


func _hill(hill: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 36
	var r: float = hill.radius
	var cx: float = hill.at[0]
	var cz: float = hill.at[1]
	var hh := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return hill.height * (cos(PI * d / r) + 1.0) / 2.0 + _rough(hill, x, z, d) - 0.3 if d < r else -0.3
	for j in n:
		for i in n:
			var x0 := -r + 2 * r * i / n
			var x1 := -r + 2 * r * (i + 1) / n
			var z0 := -r + 2 * r * j / n
			var z1 := -r + 2 * r * (j + 1) / n
			var quad := [Vector3(x0, hh.call(x0, z0), z0), Vector3(x1, hh.call(x1, z0), z0), Vector3(x1, hh.call(x1, z1), z1), Vector3(x0, hh.call(x0, z1), z1)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(quad[k])
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Kit.ground(hill.get("ground", "grass"), 8)
	mi.position = Vector3(cx, 0, cz)
	add_child(mi)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	body.position = mi.position
	add_child(body)
	# what grows or stands on the hill
	for k in hill.get("trees", 0):
		var a := rnd.randf() * TAU
		var d := sqrt(rnd.randf()) * r * 0.85
		var p := Vector3(cx + cos(a) * d, 0, cz + sin(a) * d)
		p.y = height_at(p.x, p.z)
		if rnd.randf() < 0.3:
			Kit.palm(batch, p, rnd.randf_range(7, 10), rnd.randi())
		else:
			tree(p, rnd.randf_range(4, 7))
	for k in hill.get("houses", 0):
		var a := rnd.randf_range(hill.get("arc", [0.0, TAU])[0], hill.get("arc", [0.0, TAU])[1])
		var d := rnd.randf_range(0.25, 0.92) * r
		var p := Vector3(cx + cos(a) * d, 0, cz + sin(a) * d)
		var size := Vector2(rnd.randf_range(6, 11), rnd.randf_range(6, 11))
		var low := minf(minf(height_at(p.x - size.x / 2, p.z - size.y / 2), height_at(p.x + size.x / 2, p.z - size.y / 2)),
				minf(height_at(p.x - size.x / 2, p.z + size.y / 2), height_at(p.x + size.x / 2, p.z + size.y / 2)))
		building(Rect2(Vector2(p.x, p.z) - size / 2, size), rnd.randi_range(1, 3), hill.get("house_style", "casbah"), low - 0.5, [false, false, false, false], hills_near)


func _coast(c: Dictionary) -> void:
	var z: float = c.z
	var x0: float = c.x0
	var x1: float = c.x1
	var width: float = c.get("promenade", 11.0)
	var mid := (x0 + x1) / 2
	var drop: float = c.get("drop", 3.0)
	# the promenade, its railing with flag lights, palms and lamps
	Kit.box(self, Vector3(x1 - x0, 0.1, width), Vector3(mid, -0.02, z + width / 2), Kit.ground("plaza", 5), false)
	Kit.railing(batch, Vector3(x0, 0, z + 0.3), Vector3(x1, 0, z + 0.3), true)
	Kit.add_collision(self, Vector3(x1 - x0, 3, 0.6), Vector3(mid, 1.5, z + 0.3))
	var x := x0 + 6
	while x < x1 - 4:
		if not _on_pier(x):
			Kit.palm(batch, Vector3(x, 0, z + width * 0.55), rnd.randf_range(8, 11), rnd.randi())
		Kit.lamp(batch, Vector3(x + 7, 0, z + 1.4), 0.0, Color("#ffd28a"))
		x += 16
	groups.append(Vector3(mid - 40, 0, z + 4))
	groups.append(Vector3(mid + 60, 0, z + 4))
	# the quay wall down to the sea, the sea, and the piers
	Kit.box(self, Vector3(x1 - x0 + 200, drop + 2, 2), Vector3(mid, -drop / 2 - 1, z - 1), Kit.ground("concrete", 4))
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(5000, 2600)
	sea.mesh = plane
	sea.material_override = Kit.water()
	sea.position = Vector3(mid, -drop + 0.4, z - 1300)
	add_child(sea)
	for pier in c.get("piers", []):
		var p := Vector3(pier[0], 0, z)
		var length: float = pier[1]
		var w: float = pier[2]
		Kit.box(self, Vector3(w, drop + 1, length), Vector3(p.x, -(drop + 1) / 2, z - length / 2), Kit.ground("concrete", 6))
		for k in int(length / 30):
			Landmarks.boat(self, Vector3(p.x + (w / 2 + 6) * (1 if k % 2 == 0 else -1), -drop + 0.4, z - 20 - k * 28), rnd)


func _on_pier(x: float) -> bool:
	for pier in city.coast.get("piers", []):
		if absf(x - pier[0]) < pier[2] / 2 + 2:
			return true
	return false


# Constantine's gorge: rock walls down to the Rhumel, between two plateaus.
func _gorge() -> void:
	var gx: float = gorge.x
	var w: float = gorge.width
	var depth: float = gorge.depth
	var b := bounds.grow(400)
	var rock := Kit.ground("rock", 10)
	for s in [-1, 1]:
		Kit.box(self, Vector3(4, depth, b.size.y), Vector3(gx + s * (w / 2 + 2), -depth / 2, b.get_center().y), rock)
	var river := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w, b.size.y)
	river.mesh = plane
	river.material_override = Kit.water(true)
	river.position = Vector3(gx, -depth + 4, b.get_center().y)
	add_child(river)
	Kit.box(self, Vector3(w, 2, b.size.y), Vector3(gx, -depth + 2, b.get_center().y), rock)
	# low walls along both edges, open where the bridges cross
	var bridges: Array = gorge.get("bridges", [])
	var z := b.position.y + 200
	while z < b.end.y - 200:
		var near := bridges.any(func(bz): return absf(z - bz) < 9)
		if not near:
			for s in [-1, 1]:
				Kit.box(self, Vector3(0.6, 1.1, 4), Vector3(gx + s * (w / 2 + 0.6), 0.55, z), Kit.color(Color("#d8cbb2")))
		z += 4
	# rocks in the gorge
	for k in 30:
		var p := Vector3(gx + rnd.randf_range(-w / 2, w / 2), -depth + rnd.randf_range(4, 30), rnd.randf_range(b.position.y + 200, b.end.y - 200))
		batch.add("gorge_rock", Kit.mesh("sphere"), rock, Kit.at(p, Vector3(rnd.randf_range(6, 14), rnd.randf_range(8, 20), rnd.randf_range(6, 14))))


# Invisible walls at the edge of the playable city.
func _walls() -> void:
	var b := bounds
	for side in [[Vector3(b.size.x, 40, 2), Vector3(b.get_center().x, 20, b.position.y)], [Vector3(b.size.x, 40, 2), Vector3(b.get_center().x, 20, b.end.y)],
			[Vector3(2, 40, b.size.y), Vector3(b.position.x, 20, b.get_center().y)], [Vector3(2, 40, b.size.y), Vector3(b.end.x, 20, b.get_center().y)]]:
		Kit.add_collision(self, side[0], side[1])
