# Plays the story in the 3D game. The rules are in rules/story.gd and the
# story itself in rules/story_data.gd; this node shows it: the pink marker
# at the place to reach, the objective in the HUD and on the minimap, the
# dialogue box, the chapter title cards, and the rewards.
#
# main.gd creates it (setup) and calls tick() once a frame with where Nemla
# is; tick() says what the action button does for the story ("fix" while a
# story repair is under way, "wait" to let the night come), and main.gd
# calls wait_for_night() when "Wait" is pressed. Nothing else in the game
# knows about the story: a story step is not a job (Game.state.mission).
class_name StoryRunner
extends Node

const REACH := 5.0      # radius of the story marker
const FLAG := [Color("#1f9d55"), Color("#ffffff"), Color("#d21f34")]
const FIREWORKS := 40   # bursts over the city when the story ends
const NEAR_STEPS := 12  # how far a marker may move off a blocked place...
const NEAR_STEP := 2.5  # ...in rings this many metres apart
const CLEAR := 2.0      # open ground wanted on each side of a marker

var main                # the 3D game (main.gd)
var dialogue: Dialogue
var card: TitleCard
var marker: Marker
var _curtain: ColorRect
var _queue := []        # what is left to show: { card } | { lines } | { reward }
var _showing := false   # a title card or a dialogue is on screen
var _waiting := false   # the night is coming (wait_for_night)
var _why := ""          # the last "not yet" said at this marker
var _spots := {}        # place id → where its marker stands, in _spots_city
var _spots_city = null
var _spots_from := 0
var _sparks := []       # the fireworks' materials: green, white, red


func setup(game_3d, layer: CanvasLayer) -> void:
	main = game_3d
	_curtain = ColorRect.new()
	_curtain.color = Color(0.03, 0.05, 0.09, 0.0)
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_curtain)
	card = TitleCard.new()
	layer.add_child(card)
	card.finished.connect(_next)
	dialogue = Dialogue.new()
	layer.add_child(dialogue)
	dialogue.finished.connect(_next)
	main.phone.lina_called.connect(call_lina)


# The objective to show now, e.g. "Bring the pastries to Ammi Saïd", or ""
# once the story is finished.
static func objective_text(state: Dictionary) -> String:
	var goal := Story.objective(state)
	if goal.is_empty():
		return ""
	return goal.text if goal.text != "" else W.t("story.train", {"city": W.t("city." + goal.city)})


func busy() -> bool:
	return _showing


# Once a frame, from main.gd: `at` is where Nemla (or her car) is. Returns
# what the action button does for the story here: "", "fix" or "wait".
func tick(delta: float, at: Vector3) -> String:
	var state: Dictionary = Game.state
	var hud = main.hud
	hud.story_text = ""
	hud.story_info = ""
	hud.minimap.story = Vector3.INF
	if _showing or not state.has("story"):
		if _showing:
			hud.controls.enabled = false  # whatever else switched them back on
		_place_marker(Vector3.INF)
		return ""
	if not main.phone.visible:
		var arrived := Story.arrive(state)
		if not arrived.is_empty():
			_done(arrived)
			return ""
		var intro := Story.intro(state)
		if not intro.is_empty():
			_start_chapter(intro)
			return ""
	var goal := Story.objective(state)
	if goal.is_empty():
		_place_marker(Vector3.INF)
		return ""
	var place: String = goal.place
	var pos := _spot(place)
	_place_marker(pos)
	hud.story_text = objective_text(state)
	if pos == Vector3.INF:
		return ""
	hud.minimap.story = pos
	var metres := roundi(Vector2(at.x - pos.x, at.z - pos.z).length())
	hud.story_info = "%s · %s" % [Game.place_name(place), W.t("hud.dist", {"m": metres})]
	if not marker.reached(at):
		_why = ""
		return ""
	if goal.away or main.phone.visible or _waiting:
		return ""

	# Nemla is at the story's place.
	var result := Story.reach(state, place, main.player.car != null, main.sky.hour)
	if result.get("done", false):
		_done(result)
		return ""
	if result.get("ok", false):
		Sfx.tap()
		_show([{"lines": result.lines}])
		_saved()
		return ""
	if result.has("why") and result.why != _why:
		_why = result.why
		Sfx.no()
		Game.toast(W.t("story.why." + result.why))
	match Story.stage(state):
		"work":
			if hud.controls.held("action"):
				var worked := Story.work(state, delta)
				if worked.get("done", false):
					_done(worked)
					return ""
			hud.story_info = W.t("story.fixing", {"pct": roundi(Story.work_done(state) * 100.0)})
			return "fix"
		"wait":
			return "wait"
	return ""


# The player pressed "Wait" at a night step's place: the evening passes
# behind a curtain, and the night is there.
func wait_for_night() -> void:
	if _waiting or _showing or Story.is_night(main.sky.hour):
		return
	_waiting = true
	Sfx.sleep()
	var tween := create_tween()
	tween.tween_property(_curtain, "color:a", 1.0, 0.5)
	tween.tween_callback(func():
		main.sky.hour = Story.NIGHT_FROM + 0.15
		main.sky.apply())
	tween.tween_interval(0.35)
	tween.tween_property(_curtain, "color:a", 0.0, 0.7)
	tween.tween_callback(func(): _waiting = false)


# "Call Lina" in the phone: she says the hint of the step under way.
func call_lina() -> void:
	if _showing:
		return
	var hint := Story.hint(Game.state)
	_show([{"lines": [[hint.speaker, hint.text.replace("{city}", W.t("city." + hint.city))]]}])


# --- What is shown, one thing after the other ---------------------------------
func _show(items: Array) -> void:
	_queue.append_array(items)
	if not _showing:
		_next()


func _next() -> void:
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		if item.has("reward"):
			_reward(item.reward)
		elif item.has("card"):
			var c: Dictionary = item.card
			_cutscene(true)
			Sfx.radio()
			card.show_card(W.t("story.chapter", {"n": c.chapter + 1, "city": W.t("city." + c.city)}), c.title)
			return
		elif not item.get("lines", []).is_empty():
			_cutscene(true)
			dialogue.open(item.lines)
			return
	_cutscene(false)


# While a card or a dialogue is shown the controls are off and hidden; the
# city keeps living.
func _cutscene(on: bool) -> void:
	if on == _showing:
		return
	_showing = on
	var controls = main.hud.controls
	main.hud.quiet = on
	controls.visible = not on
	controls.enabled = not on and not main.phone.visible
	if on:
		controls.release()


func _start_chapter(intro: Dictionary) -> void:
	if intro.hour >= 0.0:
		main.sky.hour = intro.hour
		main.sky.apply()
	_show([{"card": intro}, {"lines": intro.lines}])
	_saved()


# A step is done: its last lines, then its reward.
func _done(result: Dictionary) -> void:
	_why = ""
	if result.finished:
		_celebrate()
	_show([{"lines": result.lines}, {"reward": result}])
	_saved()


# The Night of Lights: fireworks in green, white and red over the city,
# in front of the camera, for the length of the last dialogue.
func _celebrate() -> void:
	for i in FIREWORKS:
		get_tree().create_timer(1.5 + i * 0.55).timeout.connect(_firework.bind(i))


func _firework(i: int) -> void:
	if _sparks.is_empty():
		for color in FLAG:
			var glow := StandardMaterial3D.new()
			glow.albedo_color = color
			glow.emission_enabled = true
			glow.emission = color
			glow.emission_energy_multiplier = 5.0
			_sparks.append(glow)
	var spark := SphereMesh.new()
	spark.radius = 0.6
	spark.height = 1.2
	spark.radial_segments = 6
	spark.rings = 3
	spark.material = _sparks[i % _sparks.size()]
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var burst := CPUParticles3D.new()
	burst.mesh = spark
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 56
	burst.lifetime = 1.9
	burst.spread = 180.0
	burst.initial_velocity_min = 9.0
	burst.initial_velocity_max = 16.0
	burst.damping_min = 3.0
	burst.damping_max = 5.0
	burst.gravity = Vector3(0, -4.0, 0)
	burst.scale_amount_curve = fade
	burst.emitting = false  # not before it is in its place: the burst leaves from where it starts
	main.add_child(burst)
	var side: float = main.rig.yaw + randf_range(-0.9, 0.9)
	var from: Vector3 = main.rig.global_position
	burst.global_position = from + Vector3(-sin(side), 0, -cos(side)) * randf_range(70.0, 140.0) + Vector3(0, randf_range(8.0, 32.0), 0)
	burst.emitting = true
	Sfx.beep([110.0, 131.0, 165.0][i % 3], 0.25, "sine", 0.04)
	get_tree().create_timer(burst.lifetime + 0.6).timeout.connect(burst.queue_free)


func _reward(result: Dictionary) -> void:
	if result.coins > 0 or result.unlock != "":
		Sfx.level_up()
	if result.finished:
		Sfx.coins()
		Game.toast(W.t("story.finished", {"coins": W.num(result.coins)}), "gold")
	elif result.coins > 0:
		Sfx.coins()
		Game.toast(W.t("story.done", {"coins": W.num(result.coins)}), "gold")
	if result.unlock != "":
		Game.toast(W.t("story.unlocked", {"city": W.t("city." + result.unlock)}), "gold")


func _saved() -> void:
	Game.changed.emit()
	Game.persist()


# --- The marker -------------------------------------------------------------
func _place_marker(pos: Vector3) -> void:
	if pos == Vector3.INF:
		if marker:
			marker.visible = false
		return
	if marker == null:
		marker = Marker.new("story", "", REACH)
		main.add_child(marker)
	marker.visible = true
	marker.global_position = pos


# Where the marker of a place stands: at the place, or at the nearest open
# spot beside it when the city has built something on it. (The cities
# change; the story only knows places by their names.)
func _spot(place: String) -> Vector3:
	var city = main.city
	if not city.places.has(place):
		return Vector3.INF
	if _spots_city != city:
		_spots_city = city
		_spots.clear()
		_spots_from = Engine.get_physics_frames() + 3
	if _spots.has(place):
		return _spots[place]
	var at: Vector3 = city.places[place]
	if Engine.get_physics_frames() < _spots_from:
		return at  # the new city's walls are not in the physics world yet
	var best := _open(at)
	for ring in range(1, NEAR_STEPS + 1):
		if best != Vector3.INF:
			break
		for k in 16:
			var a := TAU * k / 16.0
			best = _open(at + Vector3(cos(a), 0, sin(a)) * ring * NEAR_STEP)
			if best != Vector3.INF:
				break
	_spots[place] = best if best != Vector3.INF else at
	return _spots[place]


# The ground at `p` if it is an open spot: Nemla can stand there and a few
# steps to each side, so that a car can stop next to her. Else Vector3.INF.
func _open(p: Vector3) -> Vector3:
	var ground := _standing(p)
	for side in [Vector3(CLEAR, 0, 0), Vector3(-CLEAR, 0, 0), Vector3(0, 0, CLEAR), Vector3(0, 0, -CLEAR)]:
		if ground == Vector3.INF or _standing(p + side) == Vector3.INF:
			return Vector3.INF
	return ground


# The ground at `p` if Nemla can stand there (open sky above, nothing
# built on it), or Vector3.INF.
func _standing(p: Vector3) -> Vector3:
	p.y = main.city.height_at(p.x, p.z)
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3(0, 40, 0), p + Vector3(0, -8, 0), 1 | 8)
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or absf(hit.position.y - p.y) > 2.0:
		return Vector3.INF  # a roof, a bridge above, or no ground at all
	var query := PhysicsShapeQueryParameters3D.new()
	var room := SphereShape3D.new()
	room.radius = 0.5
	query.shape = room
	query.collision_mask = 1
	query.transform = Transform3D(Basis(), Vector3(p.x, hit.position.y + 1.5, p.z))
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return Vector3(p.x, hit.position.y, p.z)
