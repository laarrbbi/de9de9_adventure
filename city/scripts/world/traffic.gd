# The life of the streets: cars and minibuses going round their loops on
# the right-hand side, the tram, and people walking or standing in groups.
# They stop rather than run into Nemla or Nemla's car.
class_name Traffic
extends Node3D

const CAR_SPEED := 11.0
const STOP_AHEAD := 9.0

var builder: CityBuilder
var player: Player
var cars := []     # { node, lane, seg, t, speed, model }
var people := []   # { node, loop, seg, t, speed, phase }
var tram := {}     # { node, a, b, t, dir }
var rnd := RandomNumberGenerator.new()


func setup(b: CityBuilder, p: Player, car_count := 16, people_count := 32) -> void:
	builder = b
	player = p
	rnd.seed = hash(b.city.id) + 7
	var code: String = CityEconomy.PLATES.get(b.city.id, "16")
	var kinds := ["petite", "berline", "berline", "taxi", "suv", "minibus", "petite"]
	var paints := [Color("#f4f2ec"), Color("#f4f2ec"), Color("#c8c8c4"), Color("#2f3f47"), Color("#8a1f2a"), Color("#3d5a7a"), Color("#e8e2d0")]
	for i in car_count:
		if b.lanes.is_empty():
			break
		var lane: Array = b.lanes[i % b.lanes.size()]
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
		cars.append({"node": body, "lane": lane, "seg": rnd.randi() % lane.size(), "t": rnd.randf(), "speed": CAR_SPEED * rnd.randf_range(0.8, 1.15), "wheels": model.get_meta("wheels")})
	for i in people_count:
		if b.walks.is_empty():
			break
		var loop: Array = b.walks[rnd.randi() % b.walks.size()]
		var model := Models.person(rnd)
		add_child(model)
		people.append({"node": model, "loop": loop, "seg": rnd.randi() % loop.size(), "t": rnd.randf(), "speed": rnd.randf_range(1.1, 1.6), "phase": rnd.randf() * TAU, "dir": 1 if rnd.randf() < 0.5 else -1})
	# groups standing and chatting, as on the front de mer
	for g in b.groups:
		for k in rnd.randi_range(3, 4):
			var model := Models.person(rnd)
			People.chat(model, rnd)   # they talk and listen by turns
			var a := TAU * k / 4.0 + rnd.randf() * 0.4
			model.position = g + Vector3(cos(a), 0, sin(a)) * 1.1
			model.rotation.y = atan2(cos(a), sin(a))
			add_child(model)
	if b.city.has("tram"):
		var t: Dictionary = b.city.tram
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
		tram = {"node": node, "a": Vector3(t.a[0], 0, t.a[1]), "b": Vector3(t.b[0], 0, t.b[1]), "t": 0.3, "dir": 1}


func _obstacle_ahead(pos: Vector3, forward: Vector3) -> bool:
	var who: Vector3 = player.car.global_position if player.car else player.global_position
	var to := who - pos
	return to.length() < STOP_AHEAD and to.normalized().dot(forward) > 0.6


func _physics_process(delta: float) -> void:
	for c in cars:
		var lane: Array = c.lane
		var a: Vector3 = lane[c.seg]
		var b: Vector3 = lane[(c.seg + 1) % lane.size()]
		var length := a.distance_to(b)
		var forward := (b - a).normalized()
		var pos := a.lerp(b, c.t)
		var go: float = c.speed
		if _obstacle_ahead(pos, forward):
			go = 0.0
		elif (1.0 - c.t) * length < 10.0:
			go *= 0.55  # slow down for the corner
		c.t += go * delta / length
		if c.t >= 1.0:
			c.t = 0.0
			c.seg = (c.seg + 1) % lane.size()
		var node: AnimatableBody3D = c.node
		node.global_position = pos
		node.rotation.y = lerp_angle(node.rotation.y, atan2(-forward.x, -forward.z), minf(1.0, delta * 6.0))
		for w in c.wheels:
			w.rotation.x -= go * delta / 0.36
	for p in people:
		var loop: Array = p.loop
		var i: int = p.seg
		var j: int = (i + p.dir + loop.size()) % loop.size()
		var a: Vector3 = loop[i]
		var b: Vector3 = loop[j]
		var length := maxf(0.1, a.distance_to(b))
		p.t += p.speed * delta / length
		if p.t >= 1.0:
			p.t = 0.0
			p.seg = j
		var pos := a.lerp(b, p.t)
		var forward := (b - a).normalized()
		var node: Node3D = p.node
		node.position = pos
		node.rotation.y = atan2(-forward.x, -forward.z)
		p.phase += delta * p.speed * 4.0
		Models.walk(node, p.phase, 1.0)
	if not tram.is_empty():
		var length: float = tram.a.distance_to(tram.b)
		var pos: Vector3 = tram.a.lerp(tram.b, tram.t)
		var forward: Vector3 = (tram.b - tram.a).normalized() * tram.dir
		if not _obstacle_ahead(pos, forward):
			tram.t += tram.dir * 8.0 * delta / length
		if tram.t > 1.0 or tram.t < 0.0:
			tram.dir *= -1
			tram.t = clampf(tram.t, 0.0, 1.0)
		tram.node.global_position = pos
		tram.node.rotation.y = atan2(-forward.x, -forward.z)
