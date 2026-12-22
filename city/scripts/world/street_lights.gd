# What a real city keeps only around Nemla, because there is far too much of
# it to keep everywhere: the light the nearest street lamps really cast at
# night (on the walls, the palms, the cars), and the solid bodies of the
# parked cars.
class_name StreetLights
extends Node3D

const CELL := 64.0
const LIGHTS := 10

var lamps := {}    # Vector2i cell -> Array of Vector3 (the lamp's head)
var parked := {}   # Vector2i cell -> Array of [Vector3 pos, yaw, length]
var color := Color("#ffc980")
var _lights := []
var _bodies := {}  # cell -> StaticBody3D
var _wait := 0.0


func add_lamp(head: Vector3) -> void:
	var cell := Vector2i(floori(head.x / CELL), floori(head.z / CELL))
	if not lamps.has(cell):
		lamps[cell] = []
	lamps[cell].append(head)


func add_parked(pos: Vector3, yaw: float, length: float) -> void:
	var cell := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	if not parked.has(cell):
		parked[cell] = []
	parked[cell].append([pos, yaw, length])


func _ready() -> void:
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.omni_range = 24.0
		l.omni_attenuation = 1.0
		l.light_color = color
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.light_specular = 0.3
		l.light_cull_mask = 0xfffff & ~RealCity.MAPPED  # the ground and the walls have the lamp map
		add_child(l)
		_lights.append(l)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var energy := 4.2 * smoothstep(0.3, 0.85, DaySky.dark)
	for l in _lights:
		l.light_energy = move_toward(l.light_energy, energy if l.get_meta("on", false) else 0.0, delta * 6.0)
		l.visible = l.light_energy > 0.01
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.3
	# what Nemla stands on, a little ahead of the camera
	var at := cam.global_position - cam.global_basis.z * 6.0
	var here := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if energy > 0.0:
		var near := []
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				for p in lamps.get(here + Vector2i(dx, dz), []):
					near.append(p)
		near.sort_custom(func(a, b): return a.distance_squared_to(at) < b.distance_squared_to(at))
		# a lamp that is already lit keeps its light: no flicker as Nemla moves
		var want := near.slice(0, LIGHTS)
		var free := []
		for l in _lights:
			var keep := false
			for p in want:
				if l.get_meta("on", false) and l.position.distance_squared_to(p) < 0.01:
					keep = true
					want.erase(p)
					break
			if not keep:
				free.append(l)
		for l in free:
			if want.is_empty():
				l.set_meta("on", false)
			elif l.light_energy < 0.05 or not l.get_meta("on", false):
				l.position = want.pop_front()
				l.set_meta("on", true)
			else:
				l.set_meta("on", false)  # fades out, then moves
	# parked cars are solid within a block or two
	var wanted := {}
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var cell := here + Vector2i(dx, dz)
			if parked.has(cell):
				wanted[cell] = true
	for cell in _bodies.keys():
		if not wanted.has(cell):
			_bodies[cell].queue_free()
			_bodies.erase(cell)
	for cell in wanted:
		if _bodies.has(cell):
			continue
		var body := StaticBody3D.new()
		body.collision_layer = 1
		for car in parked[cell]:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.8, 1.5, car[2])
			cs.shape = box
			cs.position = car[0] + Vector3(0, 0.8, 0)
			cs.rotation.y = car[1]
			body.add_child(cs)
		add_child(body)
		_bodies[cell] = body
