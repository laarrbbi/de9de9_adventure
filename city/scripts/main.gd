# The game in 3D: builds the city Nemla is in, puts Nemla, Nemla's car, the
# traffic and the markers in it, and runs what happens each frame: moving,
# driving, the job's places, the buttons, and the train to another city.
extends Node3D

var city: CityBuilder
var sky: DaySky
var player: Player
var car: Car
var rig: CameraRig
var traffic: Node3D  # Traffic, or StreetLife in a real city
var hud: Hud
var phone: Phone
var markers := []        # station and home markers
var job_marker: Marker
var story: StoryRunner   # the story: its marker, dialogues and title cards
var _context := ""       # what the action button does now
var _context_id := ""
var _street_wait := 0.0


func _ready() -> void:
	sky = DaySky.new()
	sky.hour = Game.state.get("hour", 17.5)
	add_child(sky)
	player = Player.new()
	add_child(player)
	rig = CameraRig.new()
	rig.target = player
	add_child(rig)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	hud.controls.on_drag = rig.drag
	hud.controls.pressed.connect(_on_button)
	phone = Phone.new()
	phone.visible = false
	phone.closed.connect(_close_phone)
	layer.add_child(phone)
	story = StoryRunner.new()
	add_child(story)
	story.setup(self, layer)
	Game.toasted.connect(hud.toast)
	Game.travelled.connect(func(id): _load_city(id))
	Game.car_changed.connect(_spawn_car)
	_load_city(Game.state.city)
	if Game.fresh:
		Game.toast(W.t("toast.hello"))


func _load_city(id: String) -> void:
	for n in [city, traffic]:
		if n:
			n.queue_free()
	for m in markers:
		m.queue_free()
	markers.clear()
	if player.car:
		player.leave()
	# a city with a real map (assets/maps) is built from it; else by hand
	var real := RealCity.has_map(id)
	city = RealCity.new() if real else CityBuilder.new()
	add_child(city)
	city.build({"id": id} if real else Cities.get_city(id))
	Game.places = city.places
	Game.place_names = city.place_names
	player.global_position = city.spawn
	player.model.rotation.y = city.spawn_yaw
	player.velocity = Vector3.ZERO
	_spawn_car()
	traffic = StreetLife.new() if real else Traffic.new()
	add_child(traffic)
	traffic.setup(city, player)
	for m in city.markers:
		if m.kind == "dealer":
			continue
		var mk := Marker.new(m.kind, m.id, 3.5)
		add_child(mk)
		mk.global_position = m.pos
		markers.append(mk)
	hud.minimap.roads = city.roads
	hud.minimap.show_map((city as RealCity).paint if real else null, Vector2((city as RealCity).width, (city as RealCity).depth) if real else Vector2.ZERO)
	hud.minimap.points = markers.map(func(mk): return {"pos": mk.global_position, "color": Marker.COLORS[mk.kind]})
	rig.snap()
	Game.refresh_offers()


func _spawn_car() -> void:
	var at: Array = city.city.car
	var pos := Vector3(at[0], city.height_at(at[0], at[1]) + 0.4, at[1])
	var yaw: float = at[2]
	if car:
		if player.car == car:
			pos = car.global_position + Vector3(0, 0.5, 0)
			yaw = car.rotation.y
			player.leave()
		car.queue_free()
	elif player.car:
		player.leave()
	car = Car.new()
	add_child(car)
	var spec := CityShop.car(Game.state.car)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 99
	car.setup(spec.id, Color(spec.color), "%05d 1%02d %s" % [16999, 19, CityEconomy.PLATES[city.city.id]], spec)
	car.global_position = pos
	car.rotation.y = yaw


func _on_button(name: String) -> void:
	if phone.visible:
		return
	match name:
		"phone":
			Sfx.tap()
			phone.at_station = _context == "train"
			phone.nemla_at = player.global_position
			phone.visible = true
			hud.controls.enabled = false
			phone.open("travel" if _context == "train" else phone.tab)
		"car":
			if player.car:
				player.leave()
				Sfx.tap()
			elif car and player.global_position.distance_to(car.global_position) < 5.0:
				player.enter(car)
				Sfx.wake()
			rig.snap()
		"jump":
			player.jump()
		"action":
			match _context:
				"train":
					_on_button("phone")
				"buy":
					Game.buy_house(_context_id)
				"sleep":
					sky.hour = 8.0
					Game.state.hour = 8.0
					Game.sleep_at_home()
				"wait":
					story.wait_for_night()


func _close_phone() -> void:
	phone.visible = false
	hud.controls.enabled = true


func _process(delta: float) -> void:
	if city == null:
		return
	var move := hud.controls.move() if hud.controls.enabled else Vector2.ZERO
	if player.car:
		player.car.input = move
	else:
		player.input = move
		player.running = hud.controls.running()
	var at: Vector3 = player.car.global_position if player.car else player.global_position
	if at.y < city.fall_y:
		player.leave()
		player.global_position = city.spawn
		player.velocity = Vector3.ZERO
		Game.toast(W.t("toast.fell"))
	Game.state.hour = sky.hour

	# The job: show where to go, and notice when Nemla gets there.
	var target := Missions.target(Game.state)
	var target_pos: Vector3 = city.places.get(target, Vector3.INF)
	if target != "" and Game.state.mission.stage != "work":
		if job_marker == null:
			job_marker = Marker.new("job", target, 5.0)
			add_child(job_marker)
		job_marker.global_position = target_pos
		if job_marker.reached(at):
			Game.reach(target)
	elif job_marker:
		job_marker.queue_free()
		job_marker = null

	# What the action button does here.
	_context = ""
	_context_id = ""
	if not Game.state.mission.is_empty() and Game.state.mission.stage == "work":
		_context = "fix"
		if hud.controls.held("action"):
			Game.work(delta)
	for m in markers:
		if m.reached(at):
			if m.kind == "station":
				_context = "train"
			elif m.kind == "house":
				_context_id = m.id
				_context = "sleep" if Game.state.houses.has(m.id) else "buy"
	var story_context := story.tick(delta, at)  # the story's marker, objective and dialogues
	if _context == "":
		_context = story_context
	hud.set_button("action", W.t("act." + _context) if _context != "" else "")
	var near_car := car != null and not player.car and player.global_position.distance_to(car.global_position) < 5.0
	hud.set_button("car", W.t("act.exit") if player.car else (W.t("act.enter") if near_car else ""))
	hud.set_button("jump", "" if player.car else W.t("act.jump"))
	hud.set_button("phone", W.t("act.phone"))
	var dist := Vector2(at.x - target_pos.x, at.z - target_pos.z).length() if target != "" else 0.0
	_street_wait -= delta
	if _street_wait <= 0.0:
		_street_wait = 0.6
		hud.street = (city as RealCity).street_at(at) if city is RealCity else ""
	hud.update(Game.state, sky.hour, city.city.id, Game.place_name(target), dist)
	var mm := hud.minimap
	mm.center = at
	mm.yaw = rig.yaw
	mm.target = target_pos if target != "" else Vector3.INF
	mm.refresh()
