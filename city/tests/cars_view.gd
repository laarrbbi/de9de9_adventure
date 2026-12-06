# Looks at the vehicles (tools/blender/cars.py, scripts/actors/car_models.gd):
# each one on a street under the game's sky, by day and at night, from the
# front, the side and behind, and as the game's camera sees the car Nemla
# drives; then a row of parked cars in several colours. Prints how many
# triangles and surfaces each is made of.
#   xvfb-run -a -s "-screen 0 1800x900x24" godot --path city --resolution 1266x585 \
#       -s res://tests/cars_view.gd -- /tmp/cars_view [kind[,kind...]] [day,night,parked]
extends SceneTree

const KINDS := ["petite", "berline", "taxi", "suv", "sport", "minibus", "tram"]
const PAINT := {"petite": "#f4f2ec", "berline": "#c8343c", "taxi": "#ffd23c", "suv": "#f4f2ec", "sport": "#ffc93c", "minibus": "#f4f4f2"}
# eye and look-at in the vehicle's own space (it faces -z), for a 4.4 m car;
# "rear" is the game's camera behind the car Nemla drives.
const VIEWS := {
	"front": [Vector3(-3.0, 1.45, -5.2), Vector3(0, 0.6, 0), 34.0],
	"side": [Vector3(-7.4, 1.15, 0.0), Vector3(0, 0.65, 0), 34.0],
	"back": [Vector3(3.2, 1.5, 5.4), Vector3(0, 0.6, 0), 34.0],
	"rear": [Vector3(0, 3.85, 8.3), Vector3(0, 2.0, 0), 68.0],
}
# The tram is 31 m long and stands along the street: its cab from the front,
# all of it from the side (the walls of the street are put away for that
# one), its tail.
const TRAM := {
	"front": [Vector3(-5.2, 2.5, -24.5), Vector3(0, 1.75, -12.5), 50.0],
	"side": [Vector3(-33.0, 5.0, -9.0), Vector3(0, 1.6, 0), 50.0],
	"back": [Vector3(5.6, 2.7, 25.0), Vector3(0, 1.75, 12.5), 50.0],
}

var out := "/tmp/cars_view"
var only := []
var shots := ["day", "night", "parked"]
var stage: Node3D
var sky: DaySky
var cam: Camera3D
var lamps := []
var walls := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	if args.size() > 1 and args[1] != "":
		only = Array(args[1].split(","))
	if args.size() > 2:
		shots = Array(args[2].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot %s: %d draw calls, %dk triangles in the frame" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _triangles(mesh: Mesh) -> int:
	var n := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		n += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	return n


# Triangles, surfaces (draw calls) and labels of everything under `node`.
func _count(node: Node, total: Array) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		total[0] += _triangles((node as MeshInstance3D).mesh)
		total[1] += (node as MeshInstance3D).mesh.get_surface_count()
	elif node is Label3D:
		total[1] += 1
	for c in node.get_children():
		_count(c, total)


# Sets the hour, and waits for the sky's light to follow.
func _time(hour: float) -> void:
	sky.hour = hour
	sky.apply()
	for l in lamps:
		l.light_energy = 4.2 * smoothstep(0.3, 0.85, DaySky.dark)
		l.visible = l.light_energy > 0.01
	for i in 12:
		await process_frame


# A street: asphalt, a pavement and a wall along each side, street lamps.
func _street() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	Kit.box(stage, Vector3(600, 0.2, 600), Vector3(0, -0.1, 0), Kit.ground("asphalt"), false)
	var batch := Batch.new()
	for side in [-1.0, 1.0]:
		Kit.box(stage, Vector3(5, 0.16, 600), Vector3(side * 9.0, 0.08, 0), Kit.ground("sidewalk"), false)
		Kit.box(stage, Vector3(0.3, 0.18, 600), Vector3(side * 6.4, 0.09, 0), Kit.ground("concrete"), false)
		walls.append(Kit.box(stage, Vector3(2, 14, 600), Vector3(side * 12.5, 7, 0), Kit.stone(Color("#efe3c8")), false))
		for k in range(-3, 4):
			var at := Vector3(side * 7.2, 0.16, k * 22.0 + side * 5.0)
			Kit.lamp(batch, at, -side * PI / 2)
			var light := OmniLight3D.new()
			light.omni_range = 24.0
			light.omni_attenuation = 1.0
			light.light_color = Color("#ffc980")
			light.light_specular = 0.3
			light.shadow_enabled = false
			light.position = at + Vector3(-side, 5.0, 0)
			stage.add_child(light)
			lamps.append(light)
	batch.build(stage)
	sky = DaySky.new()
	sky.running = false
	stage.add_child(sky)
	cam = Camera3D.new()
	cam.far = 3000
	cam.near = 0.15
	stage.add_child(cam)
	cam.make_current()


func _look(pivot: Node3D, view: String, scale: float, tram := false) -> void:
	var v: Array = TRAM[view] if tram else VIEWS[view]
	var eye: Vector3 = v[0]
	var look: Vector3 = v[1]
	for w in walls:
		w.visible = not (tram and view == "side")
	if tram:
		pass
	elif view == "rear":
		eye = Vector3(0, 2.0, 0) + (eye - Vector3(0, 2.0, 0)) * (1.0 + (scale - 1.0) * 0.6)
	else:
		eye = Vector3(eye.x * scale, eye.y * lerpf(1.0, scale, 0.6), eye.z * scale)
		look.y *= lerpf(1.0, scale, 0.6)
	cam.fov = v[2]
	cam.position = pivot.transform * eye
	cam.look_at(pivot.transform * look)


func _run() -> void:
	_street()
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 31
	for kind in KINDS:
		if not only.is_empty() and not kind in only:
			continue
		# turned so the afternoon sun falls on its front and its left side
		var pivot := Node3D.new()
		pivot.rotation.y = PI + (0.0 if kind == "tram" else 0.55)
		stage.add_child(pivot)
		var model: Node3D = Models.tram() if kind == "tram" else Models.car(kind, Color(PAINT[kind]), Models.plate("31", rnd), rnd)
		pivot.add_child(model)
		var total := [0, 0]
		_count(model, total)
		var size := AABB()
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = (model.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).mesh.get_aabb()
			size = box if size.size == Vector3.ZERO else size.merge(box)
		print("%s: %d triangles, %d draw calls; %.2f m long, %.2f m wide, %.2f m high" % [kind, total[0], total[1], size.size.z, size.size.x, size.end.y])
		if kind != "tram" and model.get_meta("wheels", []).size() != 4:
			print("PROBLEM: %s has no four wheels" % kind)
		var scale := 1.55 if kind == "minibus" else 1.0
		var tram: bool = kind == "tram"
		if "day" in shots:
			await _time(15.0)
			for view in ["front", "side", "back"] if tram else ["front", "side", "back", "rear"]:
				_look(pivot, view, scale, tram)
				await _shot("%s_day_%s" % [kind, view])
		if "night" in shots:
			await _time(21.5)
			for view in ["front", "side", "back"] if tram else ["front", "back", "rear"]:
				_look(pivot, view, scale, tram)
				await _shot("%s_night_%s" % [kind, view])
		for w in walls:
			w.visible = true
		pivot.queue_free()
		await process_frame
	if "parked" in shots:
		await _parked()
	quit()


# A row of parked cars along each kerb, as the city draws them: one
# MultiMesh for each kind, a colour for each copy.
func _parked() -> void:
	var paints := [Color("#f4f2ec"), Color("#f4f2ec"), Color("#d9d9d4"), Color("#c8c8c4"), Color("#2f3438"), Color("#8a1f2a"), Color("#3d5a7a"), Color("#e8e2d0"),
			Color("#9aa0a4"), Color("#1f2428"), Color("#b8442a"), Color("#4a6a52")]
	var kinds := ["petite", "berline", "petite", "suv", "berline", "petite"]
	var batch := Batch.new()
	var n := 0
	for side in [-1.0, 1.0]:
		for k in range(-9, 10):
			var kind: String = kinds[n % kinds.size()]
			var basis := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
			batch.add("parked_" + kind, Models.parked(kind), null, Transform3D(basis, Vector3(side * 5.2, 0, k * 5.6 + side)), paints[(n * 5 + 3) % paints.size()])
			n += 1
	batch.build(stage)
	for kind in ["petite", "berline", "suv"]:
		var mesh := Models.parked(kind)
		print("parked %s: %d triangles, %d surfaces, first surface %s" % [kind, _triangles(mesh), mesh.get_surface_count(),
			"takes each copy's colour" if (mesh.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo else "is NOT the paint: PROBLEM"])
	await _time(15.0)
	cam.fov = 68.0
	cam.position = Vector3(1.6, 1.7, 16.0)
	cam.look_at(Vector3(4.6, 0.9, 4.0))
	await _shot("parked_day_street")
	cam.fov = 50.0
	cam.position = Vector3(0.6, 1.6, 9.5)
	cam.look_at(Vector3(5.2, 0.7, 4.5))
	await _shot("parked_day_close")
	cam.position = Vector3(-0.4, 1.6, -2.0)
	cam.look_at(Vector3(-5.2, 0.7, 3.0))
	await _shot("parked_day_close2")
	cam.fov = 68.0
	cam.position = Vector3(0.0, 9.0, 40.0)
	cam.look_at(Vector3(0.0, 0.0, 0.0))
	await _shot("parked_day_far")
	await _time(21.5)
	cam.position = Vector3(1.6, 1.7, 16.0)
	cam.look_at(Vector3(4.6, 0.9, 4.0))
	await _shot("parked_night_street")
