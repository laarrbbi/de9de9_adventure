# Nemla alone on a plaza under the day's sky: the model from every side, then
# each of its animations, saved as pictures; and a few checks (the skeleton,
# the animations, the feet that must not slide on the ground).
#   xvfb-run -a -s "-screen 0 1800x900x24" godot --path city --resolution 1266x585 \
#       -s res://tests/nemla_view.gd -- /tmp/nemla_view [shot name, ...]
# Ends with "nemla_view done, N problems".
extends SceneTree

const CLIPS := ["idle", "walk", "jog", "run", "jump_up", "fall", "land", "wave", "cheer", "sit"]

var out := "/tmp/nemla_view"
var only := []
var nemla: NemlaModel
var tree: AnimationTree
var skeleton: Skeleton3D
var cam: Camera3D
var problems := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	only = Array(args.slice(1))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		problems.append(what)


func _shot(name: String) -> void:
	if not only.is_empty() and not only.has(name):
		return
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


# Lets `seconds` pass in small steps, Nemla moving ahead at `speed`.
func _play(seconds: float, speed := 0.0, on_floor := true, rise := 0.0) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		var dt := minf(1.0 / 60.0, seconds - t)
		nemla.ground(on_floor, rise)
		nemla.animate(speed, dt)
		tree.advance(dt)
		nemla.position -= nemla.global_basis.z.normalized() * speed * dt
		t += dt


# The camera `dist` metres from Nemla, turned `turn` degrees round it from
# straight ahead of it (0: the face, 180: the back), looking at `aim` up.
func _look(turn: float, dist := 4.2, height := 1.5, aim := 1.35, fov := 45.0) -> void:
	var a := nemla.rotation.y + deg_to_rad(turn)
	var front := Vector3(-sin(a), 0, -cos(a))
	cam.fov = fov
	cam.position = nemla.position + front * dist + Vector3(0, height, 0)
	cam.look_at(nemla.position + Vector3(0, aim, 0))


# The game's own camera (camera_rig.gd): behind Nemla, a little above.
func _game_camera(turn := 0.0) -> void:
	cam.fov = 68
	var focus := nemla.position + Vector3(0, 1.9, 0)
	cam.position = focus + Basis.from_euler(Vector3(-0.18, nemla.rotation.y + deg_to_rad(turn), 0)) * Vector3(0, 0, 4.6)
	cam.basis = Basis.from_euler(Vector3(-0.18, nemla.rotation.y + deg_to_rad(turn), 0))


func _bone(name: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin


# Where a point of the left sole is now: `along` metres ahead of the ankle
# in the model as it stands (the ball of the foot 0.2, the heel -0.125).
func _sole(along: float) -> Vector3:
	var foot := skeleton.find_bone("foot_L")
	var rest := skeleton.get_bone_global_rest(foot)
	var point := Vector3(rest.origin.x, 0.0, along)  # the model looks along +Z in its own file
	return skeleton.global_transform * skeleton.get_bone_global_pose(foot) * rest.affine_inverse() * point


# How far (m) the left foot moves over the ground while it stands on it, when
# Nemla goes at `speed`: nothing, if the steps keep pace with the speed. The
# foot stands on its heel as it lands, on its ball as it leaves.
func _slide(speed: float) -> float:
	_play(1.2, speed)
	var worst := 0.0
	var planted := [false, false]
	var from := [Vector3.ZERO, Vector3.ZERO]
	for i in 240:
		_play(1.0 / 120.0, speed)
		for k in 2:
			var at := _sole([0.2, -0.125][k])
			var down := at.y < 0.012 * NemlaModel.SIZE
			if down and not planted[k]:
				from[k] = at
			elif down:
				worst = maxf(worst, Vector2(at.x - from[k].x, at.z - from[k].z).length())
			planted[k] = down
	return worst


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sky := DaySky.new()
	sky.running = false
	sky.hour = 16.0
	world.add_child(sky)
	Kit.box(world, Vector3(200, 0.2, 200), Vector3(0, -0.1, 0), Kit.ground("plaza", 6))
	# Nemla stands with the afternoon sun 60 degrees to its right, out of every picture
	sky.apply()
	var to_sun := sky.sun.global_basis.z
	var facing := atan2(-to_sun.x, -to_sun.z) + deg_to_rad(60.0)
	# things to measure Nemla against: a shop front, a lamp, palms, a car
	var stage := Node3D.new()
	stage.rotation.y = facing + 2.2
	world.add_child(stage)
	Kit.box(stage, Vector3(18, 3.2, 10), Vector3(-2, 1.6, -16), Kit.wall("shops_light", Vector3(12, 3.2, 12)))
	Kit.box(stage, Vector3(18, 12.8, 10), Vector3(-2, 3.2 + 6.4, -16), Kit.facade("alger"))
	var batch := Batch.new()
	Kit.palm(batch, Vector3(-7, 0, -8), 8.0, 1)
	Kit.palm(batch, Vector3(9, 0, -9), 9.0, 2)
	Kit.lamp(batch, Vector3(4.5, 0, -9), 0.0)
	batch.build(stage)
	# (the car's script needs the Game autoload: loaded here, not named above)
	var car: Node3D = load("res://scripts/actors/car.gd").new()
	stage.add_child(car)
	car.callv("setup", ["petite", Color("#d9483b"), "16999 119 16", {}])
	car.position = Vector3(-3.4, 0.3, -1.5)
	car.rotation.y = 0.5

	nemla = NemlaModel.new()
	world.add_child(nemla)
	nemla.rotation.y = facing
	tree = nemla.find_children("*", "AnimationTree", true, false)[0]
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	skeleton = nemla.find_children("*", "Skeleton3D", true, false)[0]
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true

	# what the model is made of
	var player: AnimationPlayer = nemla.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in CLIPS:
		_check(player.has_animation(clip), "the animation %s" % clip)
	_check(skeleton.get_bone_count() >= 18 and skeleton.get_bone_count() <= 24, "18 to 24 bones (%d)" % skeleton.get_bone_count())
	var triangles := 0
	var surfaces := 0
	for mi: MeshInstance3D in nemla.find_children("*", "MeshInstance3D", true, false):
		triangles += mi.mesh.get_faces().size() / 3
		surfaces += mi.mesh.get_surface_count()
	_check(triangles >= 6000 and triangles <= 9000, "6,000 to 9,000 triangles (%d)" % triangles)
	_check(surfaces <= 4, "at most 4 materials (%d)" % surfaces)
	print("Nemla: %d triangles, %d materials, %d bones, %d animations" % [triangles, surfaces, skeleton.get_bone_count(), player.get_animation_list().size()])

	# standing: every side, the face, the game's view
	_play(1.0)
	var top := _bone("head").y + 0.675 * NemlaModel.SIZE
	print("the top of the head is %.2f m up" % top)
	_look(0.0)
	await _shot("01_front")
	_look(35.0)
	await _shot("02_three_quarter")
	_look(-90.0)
	await _shot("03_side")
	_look(180.0)
	await _shot("04_back")
	_look(12.0, 1.9, 1.95, 1.88)
	await _shot("05_face")
	_play(0.26)  # idle shuts the eyes at 1.24 s
	await _shot("06_blink")
	_game_camera()
	await _shot("07_game_view")
	_game_camera(140.0)
	await _shot("08_with_car")

	# moving: a walk, a jog (the stick pushed most of the way), the game's run
	for gait in [["walk", NemlaModel.WALK_PACE], ["jog", 3.6], ["run", 8.0]]:
		var pace: float = gait[1]
		nemla.position = Vector3.ZERO
		_play(1.5, pace)
		for i in 3:
			_play(0.13 if pace > 2.0 else 0.27, pace)
			_look(-75.0, 4.4, 1.3, 1.25)
			await _shot("%s_%d" % [gait[0], i + 1])
		_game_camera()
		await _shot("%s_game_view" % gait[0])
	nemla.position = Vector3.ZERO
	# The clips are keyed 30 times a second and a foot lands between two
	# keys: half a frame of the speed is the least a fast foot can slip.
	for v: float in [NemlaModel.WALK_PACE, NemlaModel.JOG_PACE, NemlaModel.RUN_PACE, 2.0, 3.6, 8.0]:
		var slide := _slide(v)
		var own := [NemlaModel.WALK_PACE, NemlaModel.JOG_PACE, NemlaModel.RUN_PACE].has(v)
		var how := "" if own else (" (the run, played faster)" if v > NemlaModel.RUN_PACE else " (two gaits mixed)")
		print("at %.1f m/s a standing foot slides %.1f cm%s" % [v, slide * 100.0, how])
		if own or v > NemlaModel.RUN_PACE:
			_check(slide < 0.03 + v / 60.0, "the feet not to slide at %.1f m/s (%.1f cm)" % [v, slide * 100.0])
	nemla.position = Vector3.ZERO
	_play(0.6)

	# a jump as player.gd makes it: up at 8.5 m/s, gravity 24
	var rise := 8.5
	var height := 0.0
	var t := 0.0
	var shots := {0.14: "jump_1_up", 0.34: "jump_2_top", 0.6: "jump_3_fall"}
	var hand_up := 0.0
	while height >= 0.0:
		_play(0.02, 0.0, false, rise)
		t += 0.02
		rise -= 24.0 * 0.02
		height += rise * 0.02
		nemla.position.y = maxf(height, 0.0)
		hand_up = maxf(hand_up, _bone("hand_L").y - nemla.position.y)
		for at: float in shots:
			if absf(t - at) < 0.009:
				_look(-25.0, 4.6, 1.6, 1.7)
				await _shot(shots[at])
	_check(hand_up > 1.3 * NemlaModel.SIZE, "the arms to go up in a jump (hand at %.2f m)" % hand_up)
	nemla.position.y = 0.0
	var hips := _bone("hips").y
	_play(0.1)
	_check(_bone("hips").y < hips - 0.05 or _bone("hips").y < 0.62 * NemlaModel.SIZE, "a squash on landing (hips at %.2f m)" % _bone("hips").y)
	_look(-25.0, 4.6, 1.6, 1.7)
	await _shot("jump_4_land")
	_play(1.0)

	# a wave (while walking too), a cheer, the driving pose
	for i in 40:
		nemla.wave(0.02)
		_play(0.02)
	_check(_bone("hand_R").y > 1.5 * NemlaModel.SIZE, "the right hand up in a wave (%.2f m)" % _bone("hand_R").y)
	_look(8.0)
	await _shot("wave")
	for i in 60:
		nemla.wave(0.02)
		_play(0.02, 4.2)
	_look(-30.0)
	await _shot("wave_walking")
	nemla.position = Vector3.ZERO
	_play(1.0)
	nemla.cheer()
	_play(0.5)
	_check(_bone("hand_L").y > 1.5 * NemlaModel.SIZE and _bone("hand_R").y > 1.5 * NemlaModel.SIZE, "both hands up in a cheer")
	_look(15.0)
	await _shot("cheer_1")
	_play(0.55)
	await _shot("cheer_2")
	_play(1.5)
	_check(_bone("hand_L").y < 1.2 * NemlaModel.SIZE, "the arms down again after the cheer")
	nemla.sit(true)
	_play(0.8)
	_look(-55.0, 4.2, 1.4, 1.1)
	await _shot("sit")
	nemla.sit(false)
	_play(0.5)

	for p in problems:
		print("PROBLEM: expected ", p)
	print("nemla_view done, %d problems" % problems.size())
	quit(1 if problems else 0)
