# Plays the story in the real game and checks it. Never touches the
# player's save (the game is told to save to a test file).
#
# The first three steps, with screenshots of the chapter's title card, a
# dialogue, the story marker and the HUD objective, the phone's Story tab,
# Lina's hint, a job next to the story, and the locked train. Needs a
# display (xvfb-run):
#   godot --path city --resolution 1266x585 -s res://tests/story_play.gd -- /tmp/story
#
# With "full" it goes on to the end of the story: every delivery, ride,
# repair, night and train, through the four cities. That part also runs
# without a display (it then takes no screenshots):
#   godot --headless --path city -s res://tests/story_play.gd -- /tmp/story full
#
# With "finale" it only plays the last step, the Night of Lights.
extends SceneTree

const SAVE := "user://test_story_play.json"

var out := "/tmp/city-story"
var full := false
var finale := false
var problems := []
var shots := true
var game
var main
var story


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	full = args.has("full")
	finale = args.has("finale")
	shots = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


# Waits until `condition` is true, for `seconds` at most. Returns whether it
# is. (The waits are long: drawn without a graphics card, the game runs
# slower than the clock.)
func _until(condition: Callable, seconds := 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if condition.call():
			return true
		await process_frame
	return condition.call()


func _shot(name: String, wait := 4) -> void:
	if not shots:
		return
	await _frames(wait)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _check(ok: bool, what: String) -> void:
	if not ok:
		problems.append(what)
		print("PROBLEM: expected ", what)


# A tap (or a click) at a point of the screen, in the HUD's coordinates.
func _tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		root.push_input(event)
		await _frames(2)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)
		await _frames(2)


func _step_id() -> String:
	return Story.current(game.state).get("id", "")


# Closes what the story is showing (title cards end on their own).
func _skip_talk() -> void:
	await _frames(2)
	var end := Time.get_ticks_msec() + 15000
	while story.busy() and Time.get_ticks_msec() < end:
		if story.dialogue.is_open():
			story.dialogue.skip_all()
		await process_frame
	await _frames(2)


# Reads a dialogue to its end the way a player does: a tap shows the whole
# line, the next tap the next line.
func _read_talk() -> void:
	var taps := 0
	while story.dialogue.is_open() and taps < 40:
		story.dialogue.advance()
		taps += 1
		await _frames(2)
	await _skip_talk()


# Puts Nemla (or the car she drives) in the story's marker, and waits for
# the story to notice. Returns whether it did.
func _reach(seconds := 8.0) -> bool:
	await _until(func(): return not story.busy() and story.marker != null and story.marker.visible)
	var before := [game.state.story.step, game.state.story.stage]
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		var pos: Vector3 = story.marker.global_position + Vector3(0, 0.6, 0)
		if main.player.car:
			main.car.global_position = pos
			main.car.speed = 0.0
			main.car.velocity = Vector3.ZERO
		else:
			main.player.global_position = pos
			main.player.velocity = Vector3.ZERO
		await _frames(2)
		if story.busy() or [game.state.story.step, game.state.story.stage] != before:
			return true
	return false


func _drive(on: bool) -> void:
	if on == (main.player.car != null):
		return
	if on:
		main.player.global_position = main.car.global_position + main.car.global_basis.x * 2.5 + Vector3(0, 0.5, 0)
		await _frames(2)
	main._on_button("car")
	await _frames(2)
	_check((main.player.car != null) == on, "Nemla to get %s the car" % ("in" if on else "out of"))


# Looks at the story's marker from a little way off.
func _look_at_marker(back := 24.0) -> void:
	var m: Vector3 = story.marker.global_position
	var from := m + Vector3(back, 0, back * 0.35)
	from.y = main.city.height_at(from.x, from.z) + 0.6
	main.player.global_position = from
	main.player.velocity = Vector3.ZERO
	main.player.model.rotation.y = atan2(-(m.x - from.x), -(m.z - from.z))
	await _frames(3)
	main.rig.snap()


func _run() -> void:
	game = root.get_node("Game")
	for t in game.get_children():
		if t is Timer:
			t.stop()
	game.save_path = SAVE
	game.state = CitySave.new_game()
	game.fresh = true
	var s: Dictionary = game.state
	if finale:
		s.story.step = StoryData.STEPS.size() - 1
		s.story.intro = StoryData.CHAPTERS.size() - 1
		s.unlocked = CityEconomy.CITIES.duplicate()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.sky.running = false
	main.sky.hour = 17.2
	story = main.story
	if finale:
		await _play_finale()
		_end()
		return
	story.card.hold = 30.0  # frames are slow here: the card stays until the screenshot is taken
	var start_coins: int = s.coins

	# The chapter's title card, then Lina's call.
	_check(await _until(func(): return story.card.visible and story.card.modulate.a > 0.97, 15.0), "the first chapter's title card")
	_check(not main.hud.controls.enabled, "the controls to be off during the title card")
	await _shot("s01_title_card", 1)
	story.card.close()
	story.card.hold = 0.3
	_check(await _until(func(): return story.dialogue.is_open(), 20.0), "the chapter's first dialogue")
	await _frames(12)
	await _shot("s02_dialogue_typing", 1)
	story.dialogue.advance()
	await _shot("s03_dialogue_nemla")
	story.dialogue.advance()
	story.dialogue.advance()
	await _shot("s04_dialogue_lina")
	main.hud.controls.stick = Vector2(0, 1)
	var stood: Vector3 = main.player.global_position
	await _frames(20)
	_check(main.player.global_position.distance_to(stood) < 0.5, "Nemla to stand still during a dialogue")
	main.hud.controls.stick = Vector2.ZERO
	await _read_talk()
	_check(not story.busy() and main.hud.controls.enabled, "the controls to come back after the dialogue")

	# The marker and the objective of the first step.
	await _frames(6)
	_check(story.marker != null and story.marker.visible, "the story's marker")
	_check(main.hud.story_text == StoryData.STEPS[0].objective, "the first objective in the HUD, not '%s'" % main.hud.story_text)
	_check(main.hud.minimap.story != Vector3.INF, "the story's place on the minimap")
	await _shot("s05_objective_at_start")
	await _look_at_marker()
	await _shot("s06_marker")

	# The train is locked.
	game.travel("oran")
	_check(s.city == "alger", "no train to Oran yet")
	await _shot("s07_locked_toast")
	main._on_button("phone")
	main.phone.at_station = true
	main.phone.open("travel")
	await _shot("s08_phone_travel_locked")
	main.phone.open("story")
	await _shot("s09_phone_story")
	main._close_phone()

	# Step 1 (talk): Khalti Zohra. Read with taps and keys, as a player does.
	_check(await _reach(), "the first step's place to be reached")
	_check(story.dialogue.is_open() and story.dialogue.line() == 0 and not story.dialogue.typed(), "Khalti Zohra's dialogue, typing its first line")
	await _tap(Vector2(300, 150))
	_check(story.dialogue.line() == 0 and story.dialogue.typed(), "a tap to show the whole line")
	await _tap(Vector2(300, 150))
	_check(story.dialogue.line() == 1, "the next tap to show the next line")
	await _key(KEY_SPACE)
	_check(story.dialogue.line() == 1 and story.dialogue.typed(), "Space to show the whole line")
	await _shot("s10_dialogue_zohra")
	await _key(KEY_ENTER)
	_check(story.dialogue.line() == 2, "Enter to show the next line")
	_check(main.player.velocity.y < 1.0, "Space not to make Nemla jump during a dialogue")
	await _tap(story.dialogue._skip.get_global_rect().get_center())
	_check(not story.dialogue.is_open(), "Skip to close the dialogue")
	await _skip_talk()
	_check(_step_id() == "pastries" and s.coins == start_coins + 50, "step 1 to be done and paid")
	await _shot("s11_step_done")

	# Lina's hint, from the phone.
	main._on_button("phone")
	main.phone.open("story")
	await _frames(4)
	main.phone.closed.emit()  # what the Call Lina button does
	main.phone.lina_called.emit()
	_check(story.dialogue.is_open() and not main.phone.visible, "Lina's hint")
	story.dialogue.advance()
	await _shot("s12_call_lina")
	await _read_talk()

	# Step 2 (deliver): the pastries, with a job taken on the way.
	_check(await _reach(), "the pickup to be reached")
	await _read_talk()
	_check(s.story.stage == "dropoff", "the pastries to be picked up")
	_check(main.hud.story_text == StoryData.STEPS[1].then, "the second objective in the HUD")
	game.accept(0, main.player.global_position)
	_check(not s.mission.is_empty(), "a job to start during a story step")
	await _look_at_marker(30.0)
	await _shot("s13_job_and_story")
	game.cancel()
	_check(await _reach(), "the drop-off to be reached")
	story.dialogue.advance()
	await _shot("s14_dialogue_said")
	await _read_talk()
	_check(_step_id() == "first_ride" and s.coins == start_coins + 200, "step 2 to be done and paid")

	# Step 3 (ride): on foot it does not count.
	var on_foot: bool = await _reach(2.0)
	_check(not on_foot, "a ride on foot to be refused")
	_check(s.story.stage == "pickup", "the client to wait for the car")
	await _shot("s15_ride_needs_car")
	await _drive(true)
	_check(await _reach(), "the client to be picked up by car")
	await _read_talk()
	_check(await _reach(), "the client to be driven there")
	await _read_talk()
	_check(_step_id() == "bulbs" and s.coins == start_coins + 350, "step 3 to be done and paid")
	await _shot("s16_three_steps_done")

	if full:
		await _play_to_the_end(start_coins + 350)
	_end()


func _end() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	for p in problems:
		print("PROBLEM: expected ", p)
	print("checks done, %d problems" % problems.size())
	quit(1 if problems else 0)


# The last step alone: up at Maqam Echahid by day, Wait, and the night.
func _play_finale() -> void:
	var s: Dictionary = game.state
	main.sky.hour = 19.5
	await _frames(10)
	_check(not story.busy() and _step_id() == "night_of_lights", "the last step to be under way")
	_check(await _reach(), "Maqam Echahid to be reached by day")
	main.player.model.rotation.y = 0.0  # look north, over the city and the bay
	await _frames(2)
	main.rig.snap()
	_check(await _until(func(): return main._context == "wait", 20.0), "the action button to say Wait")
	main._on_button("action")
	_check(await _until(func(): return Story.finished(s), 20.0), "the night to come and end the story")
	_check(await _until(func(): return story.dialogue.is_open(), 20.0), "the last dialogue")
	story.dialogue.advance()
	var fireworks := func(): return main.get_children().filter(func(n): return n is CPUParticles3D).size()
	_check(await _until(func(): return fireworks.call() >= 3, 30.0), "fireworks over the city")
	await _shot("s30_finale", 1)
	story.dialogue.advance()
	story.dialogue.advance()
	await _until(func(): return false, 2.0)
	await _shot("s31_finale", 1)
	await _read_talk()
	_check(s.coins == CityEconomy.START_COINS + 500 + StoryData.FINALE, "the last reward and the big one")
	await _shot("s32_finale_reward")


# Every step left, the quick way: straight to each place, dialogues closed.
func _play_to_the_end(coins: int) -> void:
	var s: Dictionary = game.state
	var guard := 0
	while not Story.finished(s) and guard < 60:
		guard += 1
		var step := Story.current(s)
		var index: int = s.story.step
		match step.kind:
			"talk":
				await _drive(false)
				_check(await _reach(), step.id + ": the place to be reached")
			"deliver":
				_check(await _reach(), step.id + ": the pickup to be reached")
				await _skip_talk()
				_check(await _reach(), step.id + ": the drop-off to be reached")
			"ride":
				await _drive(true)
				_check(await _reach(), step.id + ": the pickup to be reached by car")
				await _skip_talk()
				_check(await _reach(), step.id + ": the drop-off to be reached by car")
			"repair":
				await _drive(false)
				if Story.stage(s) != "work":
					_check(await _reach(), step.id + ": the place to be reached")
					await _skip_talk()
				await _frames(3)
				_check(main._context == "fix", step.id + ": the action button to say Fix")
				main.hud.controls.holding["action"] = true
				await _until(func(): return Story.work_done(s) > 0.15, 20.0)
				if step.id == "railing":
					await _shot("s20_fixing")
				s.story.work_left = minf(s.story.work_left, 0.3)  # no need to hold it for long here
				await _until(func(): return s.story.step != index, 20.0)
				main.hud.controls.holding.erase("action")
			"night":
				if not Story.is_night(main.sky.hour):
					await _frames(3)  # Nemla may already stand there, after the step before
					if Story.stage(s) != "wait":
						_check(await _reach(), step.id + ": the place to be reached by day")
						await _skip_talk()
					_check(Story.stage(s) == "wait", step.id + ": to wait for the night")
					await _until(func(): return main._context == "wait", 20.0)
					_check(main._context == "wait", step.id + ": the action button to say Wait")
					if step.id == "maqam_night":
						await _shot("s21_wait_for_night")
					main._on_button("action")
					_check(await _until(func(): return s.story.step != index, 20.0), step.id + ": the night to come")
					_check(Story.is_night(main.sky.hour), step.id + ": it to be night")
				else:
					_check(await _reach(), step.id + ": the place to be reached by night")
				if step.id == "maqam_night":
					await _until(func(): return story.dialogue.is_open(), 20.0)
					story.dialogue.advance()
					await _shot("s22_night_at_maqam")
			"travel":
				await _drive(false)
				_check(Story.target(s) == StoryData.STATION and story.marker.visible, step.id + ": the marker at the station")
				game.travel(step.city)
				_check(s.city == step.city, step.id + ": the train to " + step.city)
				_check(await _until(func(): return s.story.step != index, 20.0), step.id + ": to be done on arriving")
				if step.id == "to_oran":
					story.card.hold = 30.0
					_check(await _until(func(): return story.card.visible and story.card.modulate.a > 0.97, 15.0), "the second chapter's title card")
					await _shot("s23_oran_title", 1)
					story.card.close()
					story.card.hold = 0.3
					_check(absf(main.sky.hour - 11.0) < 0.01, "the morning train to Oran")
		await _skip_talk()
		_check(s.story.step == index + 1 or Story.finished(s), step.id + ": to be done")
		if s.story.step == index and not Story.finished(s):
			break
		coins += step.reward.coins - (CityEconomy.TRAVEL_COST if step.kind == "travel" else 0)
		print("step done: ", step.id)
	coins += StoryData.FINALE
	_check(Story.finished(s), "the story to be finished")
	_check(s.coins == coins, "the coins to add up: %d, not %d" % [coins, s.coins])
	_check(s.unlocked.size() == CityEconomy.CITIES.size(), "every city to be open")
	await _frames(10)
	_check(story.marker == null or not story.marker.visible, "no marker once the story is over")
	_check(main.hud.story_text == "", "no objective once the story is over")
	await _shot("s24_finished")
	main._on_button("phone")
	main.phone.open("story")
	await _shot("s25_phone_story_finished")
	main._close_phone()
