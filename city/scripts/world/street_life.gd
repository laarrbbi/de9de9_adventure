# The life of a real city's streets: cars, taxis and minibuses driving on
# the right along the real streets and choosing a way at each crossing,
# people on the pavements and in the alleys, the tram on its line. They are
# kept around Nemla (the city is far too big to fill): one that falls far
# behind comes back on a street a little way off. They stop rather than run
# into Nemla or Nemla's car.
class_name StreetLife
extends Node3D

const CAR_SPEED := 10.0
const STOP_AHEAD := 9.0
const CARS_NEAR := 90.0    # cars come in between these two distances
const CARS_FAR := 260.0
const PEOPLE_NEAR := 35.0
const PEOPLE_FAR := 130.0
const DRIVE := ["primary", "secondary", "tertiary", "residential", "unclassified", "trunk", "living_street", "primary_link", "secondary_link", "tertiary_link", "trunk_link"]

var city: RealCity
var player: Player
var cars := []     # { node, wheels, edge, dir, s, speed, side }
var people := []   # { node, edge, dir, s, speed, phase, off }
var tram := {}
var rnd := RandomNumberGenerator.new()
var _edges := []
var _adj := []


func setup(c: RealCity, p: Player, car_count := 22, people_count := 40) -> void:
	city = c
	player = p
	_edges = c.graph.edges
	_adj = c.graph.adj
	rnd.seed = hash(c.city.id) + 7
	var code: String = CityEconomy.PLATES.get(c.city.id, "16")
	var kinds := ["petite", "berline", "berline", "taxi", "suv", "minibus", "petite", "berline"]
	var paints := [Color("#f4f2ec"), Color("#f4f2ec"), Color("#c8c8c4"), Color("#2f3f47"), Color("#8a1f2a"), Color("#3d5a7a"), Color("#e8e2d0"), Color("#9aa0a4")]
	for i in car_count:
		var kind: String = kinds[rnd.randi() % kinds.size()]
		var paint: Color = Color("#ffd23c") if kind == "taxi" else (Color("#f4f4f2") if kind == "minibus" else paints[rnd.randi() % paints.size()])
		var body := AnimatableBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		body.sync_to_physics = false
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 1.6, 7.0 if kind == "minibus" else 4.4)
		shape.shape = box
		shape.position = Vector3(0, 0.9, 0)
		body.add_child(shape)
		var model := Models.car(kind, paint, Models.plate(code, rnd), rnd)
		body.add_child(model)
		add_child(body)
		var car := {"node": body, "wheels": model.get_meta("wheels"), "edge": -1, "dir": 1, "s": 0.0, "speed": CAR_SPEED * rnd.randf_range(0.8, 1.2), "long": kind == "minibus"}
		cars.append(car)
		_place_car(car, 30.0)
	for i in people_count:
		var model := Models.person(rnd)
		add_child(model)
		var person := {"node": model, "edge": -1, "dir": 1, "s": 0.0, "speed": rnd.randf_range(1.0, 1.6), "phase": rnd.randf() * TAU, "off": 0.0}
		people.append(person)
		_place_person(person, 12.0)
	# groups standing and chatting, as on the front de mer
	for g in c.groups:
		for k in rnd.randi_range(3, 4):
			var model := Models.person(rnd)
			People.chat(model, rnd)   # they talk and listen by turns
			var a := TAU * k / 4.0 + rnd.randf() * 0.4
			var at: Vector3 = g + Vector3(cos(a), 0, sin(a)) * 1.1
			model.position = Vector3(at.x, c.height_at(at.x, at.z), at.z)
			model.rotation.y = atan2(cos(a), sin(a))
			add_child(model)
	if not c.tram_lines.is_empty():
		var line: PackedVector3Array = c.tram_lines[0]
		for l in c.tram_lines:
			if l.size() > line.size():
				line = l
		var node := AnimatableBody3D.new()
		node.collision_layer = 2
		node.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.8, 3.6, 32)
		shape.shape = box
		shape.position = Vector3(0, 1.9, 0)
		node.add_child(shape)
		node.add_child(Models.tram())
		add_child(node)
		var cum := PackedFloat32Array([0.0])
		for i in range(1, line.size()):
			cum.append(cum[i - 1] + line[i].distance_to(line[i - 1]))
		tram = {"node": node, "edge": {"pts": line, "cum": cum, "len": cum[cum.size() - 1]}, "s": 20.0, "dir": 1}


func _who() -> Vector3:
	return player.car.global_position if player.car else player.global_position


# A random street near Nemla, between two distances; -1 if none was found.
func _pick(near: float, far: float, drive: bool) -> int:
	var who := _who()
	var cells: Dictionary = city.graph.cells
	var reach := int(ceil(far / RealCity.GRAPH_CELL))
	for attempt in 14:
		var cell := Vector2i(floori(who.x / RealCity.GRAPH_CELL) + rnd.randi_range(-reach, reach), floori(who.z / RealCity.GRAPH_CELL) + rnd.randi_range(-reach, reach))
		var ids: Array = cells.get(cell, [])
		if ids.is_empty():
			continue
		var id: int = ids[rnd.randi() % ids.size()]
		var e: Dictionary = _edges[id]
		if e.br or e.len < 6.0:
			continue
		if drive and (e.walk or not DRIVE.has(e.k)):
			continue
		if not drive and (e.k in ["motorway", "trunk", "motorway_link", "trunk_link", "service"]):
			continue
		var mid: Vector3 = e.pts[e.pts.size() / 2]
		var d := Vector2(mid.x - who.x, mid.z - who.z).length()
		if d >= near and d <= far:
			return id
	return -1


func _place_car(c: Dictionary, near := CARS_NEAR) -> void:
	var id := _pick(near, CARS_FAR, true)
	if id < 0:
		c.edge = -1
		c.node.visible = false
		return
	c.node.visible = true
	c.edge = id
	var e: Dictionary = _edges[id]
	c.dir = 1 if e.o or rnd.randf() < 0.5 else -1
	c.s = rnd.randf() * e.len
	c["fresh"] = true


func _place_person(p: Dictionary, near := PEOPLE_NEAR) -> void:
	var id := _pick(near, PEOPLE_FAR, false)
	if id < 0:
		p.edge = -1
		p.node.visible = false
		return
	p.node.visible = true
	p.edge = id
	var e: Dictionary = _edges[id]
	p.dir = 1 if rnd.randf() < 0.5 else -1
	p.s = rnd.randf() * e.len
	# on the pavement beside a street, anywhere across an alley
	p.off = rnd.randf_range(-0.7, 0.7) if e.walk else (e.w / 2 + rnd.randf_range(1.0, 1.8)) * (1 if rnd.randf() < 0.5 else -1)


# The next street at the end of this one: not back the way we came unless
# it is a dead end, never the wrong way up a one-way street.
func _next(edge_id: int, dir: int, drive: bool) -> Array:
	var e: Dictionary = _edges[edge_id]
	var node: int = e.b if dir > 0 else e.a
	var options := []
	for id in _adj[node]:
		if id == edge_id:
			continue
		var n: Dictionary = _edges[id]
		var forward: bool = n.a == node
		if drive:
			if n.walk or not DRIVE.has(n.k) or (n.o and not forward):
				continue
		elif n.k in ["motorway", "trunk", "motorway_link", "trunk_link"]:
			continue
		options.append([id, 1 if forward else -1])
	if options.is_empty():
		return [edge_id, -dir] if not (drive and e.o) else []
	return options[rnd.randi() % options.size()]


func _obstacle_ahead(pos: Vector3, forward: Vector3) -> bool:
	var to := _who() - pos
	return to.length() < STOP_AHEAD and to.normalized().dot(forward) > 0.6


func _physics_process(delta: float) -> void:
	if city == null:
		return
	var who := _who()
	for c in cars:
		if c.edge < 0:
			if rnd.randf() < 0.02:
				_place_car(c)
			continue
		var e: Dictionary = _edges[c.edge]
		var at: Array = RealCity.along(e, c.s if c.dir > 0 else e.len - c.s)
		var forward: Vector3 = at[1] * c.dir
		forward.y = 0.0
		forward = forward.normalized()
		var right := Vector3(-forward.z, 0, forward.x)
		var lane: float = e.w / 4.0 if not e.o else (e.w / 4.0 if e.w > 7.5 else 0.0)
		var pos: Vector3 = at[0] + right * lane
		if not e.br:
			pos.y = city.height_at(pos.x, pos.z)
		if Vector2(pos.x - who.x, pos.z - who.z).length() > CARS_FAR + 60.0:
			_place_car(c)
			continue
		var go: float = c.speed * (0.7 if e.k in ["residential", "living_street", "unclassified"] else 1.0)
		if _obstacle_ahead(pos, forward):
			go = 0.0
		elif e.len - c.s < 9.0:
			go *= 0.6  # slow down for the crossing
		c.s += go * delta
		if c.s >= e.len:
			var nxt := _next(c.edge, c.dir, true)
			if nxt.is_empty():
				_place_car(c)
				continue
			c.edge = nxt[0]
			c.dir = nxt[1]
			c.s = 0.0
		var node: AnimatableBody3D = c.node
		# nose up or down with the hill
		var ahead := pos + forward * 2.0
		var rise := 0.0 if e.br else (city.height_at(ahead.x, ahead.z) - pos.y) / 2.0
		var look := Vector3(forward.x, rise, forward.z).normalized()
		var want := Basis.looking_at(look, Vector3.UP)
		if c.get("fresh", false):
			node.global_transform = Transform3D(want, pos)
			c["fresh"] = false
		else:
			node.global_transform = Transform3D(node.global_basis.slerp(want, minf(1.0, delta * 5.0)).orthonormalized(), node.global_position.lerp(pos, minf(1.0, delta * 10.0)))
		for w in c.wheels:
			w.rotation.x -= go * delta / 0.36
	for p in people:
		if p.edge < 0:
			if rnd.randf() < 0.03:
				_place_person(p)
			continue
		var e: Dictionary = _edges[p.edge]
		p.s += p.speed * delta
		if p.s >= e.len:
			var nxt := _next(p.edge, p.dir, false)
			if nxt.is_empty():
				_place_person(p)
				continue
			var was_walk: bool = e.walk
			p.edge = nxt[0]
			p.dir = nxt[1]
			p.s = 0.0
			e = _edges[p.edge]
			if e.walk != was_walk or not e.walk:
				p.off = rnd.randf_range(-0.7, 0.7) if e.walk else (e.w / 2 + rnd.randf_range(1.0, 1.8)) * signf(p.off if p.off != 0.0 else 1.0)
		var at: Array = RealCity.along(e, p.s if p.dir > 0 else e.len - p.s)
		var forward: Vector3 = at[1] * p.dir
		forward.y = 0.0
		forward = forward.normalized()
		var pos: Vector3 = at[0] + Vector3(-forward.z, 0, forward.x) * p.off
		if not e.br:
			pos.y = city.height_at(pos.x, pos.z)
		if Vector2(pos.x - who.x, pos.z - who.z).length() > PEOPLE_FAR + 40.0:
			_place_person(p)
			continue
		var node: Node3D = p.node
		node.position = pos
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-forward.x, -forward.z), minf(1.0, delta * 8.0))
		p.phase += delta * p.speed * 4.0
		Models.walk(node, p.phase, 1.0)
	if not tram.is_empty():
		var e: Dictionary = tram.edge
		var at: Array = RealCity.along(e, tram.s)
		var forward: Vector3 = at[1] * tram.dir
		if not _obstacle_ahead(at[0], forward):
			tram.s += tram.dir * 8.0 * delta
		if tram.s > e.len - 18.0 or tram.s < 18.0:
			tram.dir *= -1
			tram.s = clampf(tram.s, 18.0, e.len - 18.0)
		tram.node.global_position = at[0]
		tram.node.rotation.y = atan2(-at[1].x, -at[1].z)
