# Looks at the people of the streets (scripts/actors/people.gd, modelled in
# tools/blender/people.py): a line-up of twelve from the front and from three
# quarters, every outfit from close, faces, a walk in four moments from the
# side, a group chatting; by day and at dusk. Prints what a person is made of
# and how far planted feet slide. With "street" it also builds a real city,
# lets its street life run and looks at the people in a street.
#   xvfb-run -a -s "-screen 0 1800x900x24" godot --path city --resolution 1266x585 \
#       -s res://tests/people_view.gd -- /tmp/people_view [lineup,outfits,faces,walk,chat,street] [city] [place]
extends SceneTree

const OUTFITS := [["man", "tracksuit"], ["man", "polo"], ["man", "jacket"], ["man", "shirt"], ["man", "djellaba"], ["elder", "djellaba"],
	["woman", "dress"], ["woman", "coat"], ["woman", "tunic"], ["elder", "jacket"], ["elder", "shirt"], ["elder", "polo"]]
const HOURS := {"day": 15.0, "dusk": 18.5}

var out := "/tmp/people_view"
var only := ["lineup", "outfits", "faces", "walk", "chat"]
var stage: Node3D
var folk: Node3D
var cam: Camera3D
var sky: DaySky
var rnd := RandomNumberGenerator.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	if args.size() > 1 and args[1] != "":
		only = Array(args[1].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred(args[2] if args.size() > 2 else "alger", args[3] if args.size() > 3 else "didouche")


func _shot(name: String, wait := 6) -> void:
	for i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot %s: %d draw calls, %dk triangles in the frame" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


# The pictures are set out with the people facing -z and the camera in front
# of them; all of it is then turned half round, so the afternoon sun (in the
# south, +z) is behind the camera and lights their faces.
func _look(eye: Vector3, at: Vector3, fov: float) -> void:
	cam.position = Vector3(-eye.x, eye.y, -eye.z)
	cam.fov = fov
	cam.look_at(Vector3(-at.x, at.y, -at.z))


func _put(p: Node3D, pos: Vector3, yaw := 0.0) -> Node3D:
	p.position = Vector3(-pos.x, pos.y, -pos.z)
	p.rotation.y = yaw + PI
	folk.add_child(p)
	return p


func _clear() -> void:
	for c in folk.get_children():
		folk.remove_child(c)
		c.queue_free()


# What a person is made of: [triangles, meshes, bones].
func _made_of(p: Node) -> Array:
	var tris := 0
	var meshes := p.find_children("*", "MeshInstance3D", true, false)
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			tris += mi.mesh.surface_get_array_index_len(s) / 3
	var sk := p.find_children("*", "Skeleton3D", true, false)
	return [tris, meshes.size(), (sk[0] as Skeleton3D).get_bone_count() if not sk.is_empty() else 0]


func _run(city_id: String, place: String) -> void:
	stage = Node3D.new()
	root.add_child(stage)
	Kit.box(stage, Vector3(300, 0.2, 300), Vector3(0, -0.1, 0), Kit.ground("plaza", 6), false)
	folk = Node3D.new()
	stage.add_child(folk)
	sky = DaySky.new()
	sky.running = false
	stage.add_child(sky)
	cam = Camera3D.new()
	cam.far = 3000
	stage.add_child(cam)
	cam.make_current()
	for when in HOURS:
		sky.hour = HOURS[when]
		sky.apply()
		if "lineup" in only:
			await _lineup(when)
		if "outfits" in only:
			await _outfits(when)
		if "faces" in only:
			await _faces(when)
		if "walk" in only:
			await _walk(when)
		if "chat" in only:
			await _chat(when)
	if "street" in only:
		stage.queue_free()
		await process_frame
		await _street(city_id, place)
	quit()


# Twelve people as the street makes them.
func _lineup(when: String) -> void:
	rnd.seed = 11
	var total := [0, 0]
	for i in 12:
		var p := _put(Models.person(rnd), Vector3((i - 5.5) * 0.9, 0, 0))
		var made := _made_of(p)
		total[0] += made[0]
		total[1] += made[1]
	if when == "day":
		print("line-up: 12 people, %d triangles and %d meshes together" % total)
	_look(Vector3(0, 1.45, -8.8), Vector3(0, 0.93, 0), 38)
	await _shot("lineup_front_" + when)
	_look(Vector3(-6.0, 1.6, -6.4), Vector3(-0.9, 0.93, 0), 50)
	await _shot("lineup_side_" + when)
	_clear()


# Every body in every outfit, six at a time, a little turned.
func _outfits(when: String) -> void:
	rnd.seed = 5
	for row in 2:
		for i in 6:
			var o: Array = OUTFITS[row * 6 + i]
			var p := _put(People.dressed(rnd, o[0], o[1]), Vector3((i - 2.5) * 0.92, 0, 0), 0.5 if i % 2 == 0 else -0.5)
			if when == "day":
				var made := _made_of(p)
				print("%s in a %s: %d triangles, %d mesh(es), %d bones" % [o[0], o[1], made[0], made[1], made[2]])
		_look(Vector3(0, 1.25, -4.3), Vector3(0, 0.96, 0), 36)
		await _shot("outfits_%d_%s" % [row + 1, when])
		_clear()


func _faces(when: String) -> void:
	rnd.seed = 23
	var who := [["man", "polo"], ["elder", "shirt"], ["woman", "dress"], ["man", "tracksuit"], ["woman", "coat"], ["elder", "djellaba"]]
	for i in who.size():
		_put(People.dressed(rnd, who[i][0], who[i][1]), Vector3((i - 2.5) * 0.56, 0, 0), (i - 2.5) * 0.22)
	_look(Vector3(0, 1.6, -2.7), Vector3(0, 1.52, 0), 32)
	await _shot("faces_" + when)
	_clear()


# A walk in four moments, from the side; and how far a planted foot slides.
func _walk(when: String) -> void:
	var rows := [["man", "tracksuit", 0.0], ["woman", "dress", 1.7]]
	var bodies := []
	for r in rows:
		for k in 4:
			rnd.seed = 3   # the same person four times
			var p := _put(People.dressed(rnd, r[0], r[1]), Vector3(2.4 - k * 1.6, 0, r[2]), -PI / 2)
			bodies.append([p, k / 4.0 + 0.06])
	_look(Vector3(0, 1.3, -6.2), Vector3(0, 0.95, 0.6), 40)
	for i in 3:
		for f in 5:
			await process_frame
		for b in bodies:
			var body := b[0] as People.Body
			if body != null:
				body.cycle = b[1]
			People.walk(b[0], 0.0, 1.0)
	await _shot("walk_" + when)
	_clear()
	if when != "day":
		return
	# somebody walks 3 m towards the camera: where is the left foot while it is down?
	rnd.seed = 3
	var walker := _put(People.dressed(rnd, "man", "polo"), Vector3(0, 0, 2.0))
	var sk: Skeleton3D = walker.find_children("*", "Skeleton3D", true, false)[0]
	var foot := sk.find_bone("foot_L")
	for i in 4:
		await process_frame
	var phase := 0.0
	var track := []
	for i in 150:
		phase += 0.02 * 4.0
		walker.position.z += 0.02
		People.walk(walker, phase, 1.0)
		await process_frame
		track.append(sk.global_transform * sk.get_bone_global_pose(foot).origin)
	var low := 1e9
	for q in track:
		low = minf(low, q.y)
	var slide := 0.0
	var steps := 0
	var down := false
	var where := Vector3.ZERO
	for q in track:
		if q.y < low + 0.004:
			if not down:
				down = true
				steps += 1
				where = q
			slide = maxf(slide, absf(q.z - where.z))
		else:
			down = false
	print("walking 3 m: the left foot came down %d times and slid %.1f mm at most while flat on the ground" % [steps, slide * 1000.0])
	_clear()


# Four people standing together, as street life puts them; twice, a moment apart.
func _chat(when: String) -> void:
	rnd.seed = 9
	for k in 4:
		var model := Models.person(rnd)
		People.chat(model, rnd)
		var a := TAU * k / 4.0 + rnd.randf() * 0.4
		_put(model, Vector3(cos(a), 0, sin(a)) * 1.1, atan2(cos(a), sin(a)))
	# and one a step away, on the phone
	var alone := People.dressed(rnd, "man", "tracksuit")
	while (alone as People.Body).carries:
		alone.free()
		alone = People.dressed(rnd, "man", "tracksuit")
	People.on_phone(alone)
	_put(alone, Vector3(-1.7, 0, 0.9), 0.6)
	_look(Vector3(-2.9, 1.6, -3.6), Vector3(0, 1.02, 0), 44)
	await _shot("chat_a_" + when, 30)
	await _shot("chat_b_" + when, 45)
	_clear()


# People in a real street: the city, its street life around a hidden Nemla.
func _street(id: String, place: String) -> void:
	var t := Time.get_ticks_msec()
	var city := RealCity.new()
	root.add_child(city)
	city.build({"id": id})
	print("%s built in %d ms" % [id, Time.get_ticks_msec() - t])
	city.details.budget_usec = 3000000
	sky = DaySky.new()
	sky.running = false
	sky.hour = 17.0
	city.add_child(sky)
	sky.apply()
	cam = Camera3D.new()
	cam.far = 6000
	cam.fov = 68
	city.add_child(cam)
	cam.make_current()
	# the street nearest the place, and which way it runs
	var at: Vector3 = city.places.get(place, city.spawn)
	var best := at
	var dir := Vector3.FORWARD
	var best_d := 1e9
	for e in city.graph.edges:
		if e.walk or e.br:
			continue
		var pts: PackedVector3Array = e.pts
		if absf(pts[0].x - at.x) + absf(pts[0].z - at.z) > 400.0:
			continue
		for i in pts.size() - 1:
			var q := Geometry3D.get_closest_point_to_segment(at, pts[i], pts[i + 1])
			var d := Vector2(q.x - at.x, q.z - at.z).length()
			if d < best_d:
				best_d = d
				best = q
				dir = (pts[i + 1] - pts[i]).normalized()
	dir.y = 0
	dir = dir.normalized()
	best.y = city.height_at(best.x, best.z)
	# (loaded here, not named: Player and StreetLife lean on the game's
	# autoloads, which a script run with -s cannot be compiled against)
	var player: Node3D = load("res://scripts/actors/player.gd").new()
	root.add_child(player)
	player.set_physics_process(false)
	player.visible = false
	player.global_position = best
	var life: Node3D = load("res://scripts/world/street_life.gd").new()
	root.add_child(life)
	life.call("setup", city, player, 0, 40)
	cam.position = best + Vector3(0, 1.7, 0)
	cam.look_at(cam.position + dir * 10.0 + Vector3(0, 0.3, 0))
	var tries := 0
	while not city.details.idle and tries < 200:
		await process_frame
		tries += 1
	for i in 40:
		await physics_frame
	await _shot("street_%s_%s" % [id, place], 10)
	# what the people of the street are made of
	var tris := 0
	var meshes := 0
	var count := 0
	var near: Node3D = null
	for p in life.get_children():
		if not (p is People.Body):
			continue
		var made := _made_of(p)
		tris += made[0]
		meshes += made[1]
		count += 1
		if p.visible and (near == null or p.global_position.distance_to(best) < near.global_position.distance_to(best)):
			near = p
	print("people in the street: %d, %d triangles and %d meshes together (%d triangles each on average)" % [count, tris, meshes, tris / maxi(1, count)])
	if near != null:
		# towards the nearest of them from where Nemla stands, then the same
		# person coming up to the camera
		var to := near.global_position
		cam.look_at(Vector3(to.x, cam.position.y - 0.4, to.z))
		await _shot("street_%s_%s_people" % [id, place], 3)
		var ahead := -near.global_transform.basis.z
		cam.position = near.global_position + ahead * 9.0 + Vector3(-ahead.z, 0, ahead.x) * 1.3 + Vector3(0, 1.55, 0)
		cam.fov = 40
		for i in 3:
			cam.look_at(near.global_position + Vector3(0, 1.0, 0))
			await _shot("street_%s_%s_near%d" % [id, place, i + 1], 2)
