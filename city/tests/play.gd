# Plays through De9De9 City and screenshots it: the start, walking, the car,
# the phone, a whole delivery job (checking it pays), night, and the other
# cities, in free play (tests/story_play.gd plays the story). Never touches
# the player's save. Needs a display (xvfb-run):
#   godot --path city --resolution 1266x585 -s res://tests/play.gd -- /tmp/play
extends SceneTree

var out := "/tmp/city-play"
var problems := []
var main


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _check(ok: bool, what: String) -> void:
	if not ok:
		problems.append(what)


func _run() -> void:
	var game = root.get_node("Game")
	for t in game.get_children():
		if t is Timer:
			t.stop()
	game.state = CitySave.new_game()
	game.state.story.done = true  # free play here: the story has its own test, story_play.gd
	game.save_path = "user://test_play.json"  # never the player's save
	game.fresh = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.sky.running = false
	main.sky.hour = 17.2
	await _frames(30)
	await _shot("01_start")
	var start: Vector3 = main.player.global_position
	main.hud.controls.stick = Vector2(0.2, 1)
	await _frames(80)
	main.hud.controls.stick = Vector2.ZERO
	await _frames(10)
	_check(main.player.global_position.distance_to(start) > 3.0, "Nemla to walk")
	await _shot("02_walk")

	main.player.global_position = main.car.global_position + main.car.global_basis.x * 2.5 + Vector3(0, 0.5, 0)
	await _frames(5)
	main._on_button("car")
	_check(main.player.car != null, "Nemla to get in the car")
	var car_start: Vector3 = main.car.global_position
	main.hud.controls.stick = Vector2(0, 1)
	await _frames(150)
	main.hud.controls.stick = Vector2.ZERO
	_check(main.car.global_position.distance_to(car_start) > 15.0, "the car to drive")
	await _shot("03_drive")

	main._on_button("phone")
	await _frames(10)
	await _shot("04_phone_jobs")
	main.phone.open("cars")
	await _shot("05_phone_cars")
	main._close_phone()

	game.accept(0, main.car.global_position)
	_check(not game.state.mission.is_empty(), "a job to start")
	var target := Missions.target(game.state)
	main.car.global_position = game.places[target] + Vector3(0, 1.0, 0)
	await _frames(20)
	_check(game.state.mission.get("stage", "") == "dropoff", "the pickup to be reached")
	await _shot("06_pickup")
	var coins: int = game.state.coins
	target = Missions.target(game.state)
	main.car.global_position = game.places[target] + Vector3(0, 1.0, 0)
	await _frames(20)
	_check(game.state.mission.is_empty() and game.state.coins > coins, "the delivery to pay")
	await _shot("07_delivered")

	main.player.leave()
	main.rig.snap()
	main.sky.hour = 21.5
	main.sky.apply()
	await _frames(10)
	await _shot("08_night")

	for id in ["oran", "constantine", "bejaia"]:
		main.sky.hour = 17.0
		main.sky.apply()
		main._load_city(id)
		await _frames(30)
		await _shot("09_%s" % id)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	for p in problems:
		print("PROBLEM: expected ", p)
	print("checks done, %d problems" % problems.size())
	quit(1 if problems else 0)
