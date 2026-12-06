# The people of the streets. Their bodies, their clothes and the way they
# move are made in Blender: tools/blender/people.py writes
# assets/models/people.glb, twelve dressed bodies and five things to wear or
# carry, all on one skeleton of 17 bones, with the animations walk,
# walk_fast, idle, talk and phone. Here each person gets a body, an outfit,
# colours and a size.
#
# A person is one skinned mesh (and at most two small ones: a cap, a bag)
# drawn with one material shared by everybody: each face says in its UV which
# part it is (skin, top, trousers, shoes, ...) and a person brings their own
# colours as per-instance shader values.
class_name People
extends RefCounted

const FILE := "res://assets/models/people.glb"
# How far one loop (two steps) of each walk carries the model, in metres:
# WALK and WALK_FAST in people.py.
const STRIDE := {&"walk": 1.16, &"walk_fast": 1.42}
const FAR := 180.0   # nobody is drawn beyond this

# Who is in the street, and what they wear (said more often = seen more often).
const WEAR := {
	"man": ["tracksuit", "tracksuit", "tracksuit", "polo", "polo", "polo", "jacket", "jacket", "shirt", "djellaba"],
	"woman": ["dress", "dress", "coat", "coat", "tunic"],
	"elder": ["djellaba", "djellaba", "jacket", "shirt", "polo"],
}

const SKINS := [Color("#d6a57c"), Color("#cd9a72"), Color("#cd9a72"), Color("#c28e66"), Color("#c28e66"), Color("#b5825b"), Color("#a17250"), Color("#8a5f42"), Color("#6f4a33")]
const HAIRS := [Color("#16120f"), Color("#16120f"), Color("#211812"), Color("#2e2017"), Color("#3d2a1c")]
const GREYS := [Color("#8d8c88"), Color("#b5b4af"), Color("#d6d5cf"), Color("#5e5c58")]
const SUITS := [Color("#f1f0ec"), Color("#f1f0ec"), Color("#f1f0ec"), Color("#8fbfe0"), Color("#a9cde6"), Color("#d6d8db"), Color("#232a3d"), Color("#1c1d20"), Color("#8c1f2c"), Color("#2f5d46")]
const TEES := [Color("#f2f1ec"), Color("#7e2a3a"), Color("#1f2f52"), Color("#2e6b4a"), Color("#c9a227"), Color("#3a7ca5"), Color("#8a8f98"), Color("#1d1e21"), Color("#c0563c"), Color("#e8dcc4")]
const JEANS := [Color("#33465e"), Color("#4a6283"), Color("#27344a"), Color("#6f87a6"), Color("#1f2126")]
const TROUSERS := [Color("#d9cdb4"), Color("#bfb49c"), Color("#8b8474"), Color("#5a5d63"), Color("#2c2e33"), Color("#ecebe6")]
const JACKETS := [Color("#1f2023"), Color("#2b3140"), Color("#4a3628"), Color("#3c4037"), Color("#5a5d63"), Color("#6b4a32"), Color("#2f3438")]
const SHIRTS := [Color("#f4f4f1"), Color("#f4f4f1"), Color("#c9dcee"), Color("#e9d9dc"), Color("#dfe3e6"), Color("#b7c9b8"), Color("#e8e0cc")]
const SUIT_LEGS := [Color("#2a2c31"), Color("#1c2233"), Color("#3d3f45"), Color("#57534b"), Color("#6f6a5e")]
const ROBES := [Color("#f3efe4"), Color("#f3efe4"), Color("#f3efe4"), Color("#e9e1cd"), Color("#d9cbb0"), Color("#c9c5bc"), Color("#a08a6d"), Color("#7b6f63")]
const DRESSES := [Color("#d76a8f"), Color("#7a3d5a"), Color("#3d5a7a"), Color("#4f6b4f"), Color("#2f3438"), Color("#1b1c1f"), Color("#8a5a8c"), Color("#b4553f"), Color("#1f6f73"), Color("#c9b48f"), Color("#6b7fa8")]
const COATS := [Color("#c2a77e"), Color("#8a8f98"), Color("#2b3140"), Color("#1f2023"), Color("#5c6b4e"), Color("#7a2e3b"), Color("#b9b2a3"), Color("#4a3f5c")]
const SCARVES := [Color("#f1ece2"), Color("#e8d8c8"), Color("#f0c9d3"), Color("#c8a0a8"), Color("#a8c0d8"), Color("#1d1e21"), Color("#d9c08f"), Color("#7d8f7a"), Color("#b8b0c8"), Color("#8c3b4a")]
const TRAINERS := [Color("#f2f2f0"), Color("#f2f2f0"), Color("#d9d9d6"), Color("#202124"), Color("#3a4a6a")]
const LEATHER := [Color("#1c1b1a"), Color("#3b2a1e"), Color("#5a3f2a")]
const SANDALS := [Color("#6b4a32"), Color("#d8b24a"), Color("#e9e3d2"), Color("#2a2826")]
const CAPS := [Color("#f1f0ec"), Color("#f1f0ec"), Color("#1c1d20"), Color("#232a3d"), Color("#8c1f2c"), Color("#b9b2a3")]
const CARRIER := [Color("#f4f4f2"), Color("#f4f4f2"), Color("#2d5fa8"), Color("#1f2023"), Color("#d9b23c")]

# One material for everybody. UV.x: which part a face is (in sixteenths);
# UV.y: a soft shade baked in Blender (dark under the arms, inside a hem).
const SHADER := "
shader_type spatial;
render_mode cull_back, diffuse_lambert;
instance uniform vec3 skin : source_color = vec3(0.78, 0.58, 0.44);
instance uniform vec3 top : source_color = vec3(0.9, 0.9, 0.88);
instance uniform vec3 bottom : source_color = vec3(0.2, 0.27, 0.37);
instance uniform vec3 shoes : source_color = vec3(0.9, 0.9, 0.9);
instance uniform vec3 cover : source_color = vec3(0.9, 0.9, 0.88);
instance uniform vec3 hair : source_color = vec3(0.09, 0.07, 0.06);
instance uniform vec3 trim : source_color = vec3(0.14, 0.16, 0.24);
instance uniform vec3 detail : source_color = vec3(0.9, 0.9, 0.9);
instance uniform vec3 beard : source_color = vec3(0.78, 0.58, 0.44);
instance uniform vec3 crown : source_color = vec3(0.09, 0.07, 0.06);
varying vec3 tint;
varying float rough;

void vertex() {
	int part = int(UV.x * 16.0);
	vec3 c = skin;
	rough = 0.95;
	if (part == 0) { rough = 0.7; }
	else if (part == 1) { c = top; }
	else if (part == 2) { c = bottom; }
	else if (part == 3) { c = shoes; rough = 0.6; }
	else if (part == 4) { c = cover; }
	else if (part == 5) { c = hair; }
	else if (part == 6) { c = trim; }
	else if (part == 7) { c = detail; }
	else if (part == 8) { c = beard; }
	else if (part == 9) { c = crown; }
	else if (part == 10) { c = vec3(0.012, 0.012, 0.014); rough = 0.4; }
	else if (part == 11) { c = vec3(0.82, 0.82, 0.8); }
	else { c = vec3(0.03, 0.02, 0.016); rough = 0.3; }
	tint = c * 0.88 * mix(0.3, 1.0, 1.0 - UV.y);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
"

static var _meshes := {}       # name: [Mesh, Skin]
static var _bones := []        # [name, parent, rest]
static var _library: AnimationLibrary
static var _lengths := {}
static var _stand := []        # how each bone is turned when standing
static var _stand_at := Vector3.ZERO
static var _right_arm := []    # the bones of the arm that carries
static var _failed := false


# One person. Standing, its AnimationPlayer runs by itself, and stops while
# nobody can see the person. Walking, the street says how far the person has
# gone and the walk is set to match, so the feet do not slide.
class Body extends Node3D:
	var player: AnimationPlayer
	var skeleton: Skeleton3D
	var seen: VisibleOnScreenNotifier3D
	var reach := 1.0        # this person's step against the model's
	var cycle := 0.0        # where in the two steps of a walk, 0..1
	var act := &"idle"      # what the person does when standing
	var pace := 0.5
	var begin := 0.0
	var walking := false
	var carries := false    # something in the right hand
	var _gait := &"walk"
	var _span := 1.16
	var _length := 1.0
	var _last := 0.0
	var _drawn := -1
	var _posed := 0
	var _every := 1

	func _ready() -> void:
		if not walking:
			stand()

	# Stands as it does: idles, chats or looks at a phone, from its own moment.
	func stand() -> void:
		walking = false
		if not is_inside_tree():
			return
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		player.speed_scale = pace
		player.play(act)
		player.seek(begin * float(People._lengths.get(act, 1.0)), true)

	func _set_gait(g: StringName) -> void:
		_gait = g
		_span = float(People.STRIDE[g]) * reach
		_length = float(People._lengths.get(g, 1.0))

	func stride(phase: float, amount: float) -> void:
		var step := phase - _last
		_last = phase
		if step < 0.0 or step > 1.5:
			step = 0.0
		if amount < 0.02:
			if walking:
				stand()
			return
		if not walking:
			walking = true
			_set_gait(_gait)
			if is_inside_tree():
				player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var metres := step * 0.25
		# a stroll, or the walk of someone with somewhere to be
		var speed := metres * Engine.physics_ticks_per_second
		if _gait == &"walk" and speed > 1.36 * reach:
			_set_gait(&"walk_fast")
		elif _gait == &"walk_fast" and speed < 1.22 * reach:
			_set_gait(&"walk")
		cycle = fposmod(cycle + metres / _span, 1.0)
		if not is_inside_tree() or not seen.is_on_screen():
			return
		# posed once for each picture drawn, less often far away
		var frame := Engine.get_frames_drawn()
		if frame - _drawn < _every:
			return
		_drawn = frame
		_posed += 1
		if (_posed & 15) == 1:
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				var d := cam.global_position.distance_squared_to(global_position)
				_every = 1 if d < 2500.0 else (2 if d < 8100.0 else 3)
		if player.assigned_animation != _gait:
			player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			player.play(_gait, 0.0)
		player.seek(cycle * _length, true)
		if carries:
			People._hang(skeleton)
		if amount < 0.98:
			People._settle(skeleton, amount)


static func _load() -> bool:
	if _library != null:
		return true
	if _failed:
		return false
	var scene := load(FILE) as PackedScene
	if scene == null:
		_failed = true
		push_error("People: %s is missing (import the project once)" % FILE)
		return false
	var root := scene.instantiate()
	var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
	var ap := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if sk == null or ap == null:
		_failed = true
		root.free()
		push_error("People: %s has no skeleton or no animations" % FILE)
		return false
	var shader := Shader.new()
	shader.code = SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				mi.mesh.surface_set_material(s, material)
			_meshes[String(mi.name)] = [mi.mesh, mi.skin]
	for i in sk.get_bone_count():
		_bones.append([sk.get_bone_name(i), sk.get_bone_parent(i), sk.get_bone_rest(i)])
		_stand.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
	_stand_at = sk.get_bone_rest(0).origin
	_right_arm = [sk.find_bone("upper_R"), sk.find_bone("fore_R")]
	var source := ap.get_animation_library(&"")
	var library := AnimationLibrary.new()
	for n in source.get_animation_list():
		var a: Animation = source.get_animation(n)
		a.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(n, a)
		_lengths[n] = a.length
	# talking and listening by turns: each played once, then the other
	for n in [&"talk", &"idle"]:
		if library.has_animation(n):
			var once: Animation = library.get_animation(n).duplicate()
			once.loop_mode = Animation.LOOP_NONE
			library.add_animation(String(n) + "_once", once)
			_lengths[StringName(String(n) + "_once")] = once.length
	# how people stand: the first moment of idle
	if library.has_animation(&"idle"):
		var idle: Animation = library.get_animation(&"idle")
		for t in idle.get_track_count():
			var bone := sk.find_bone(idle.track_get_path(t).get_subname(0))
			if bone < 0:
				continue
			if idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				_stand[bone] = idle.rotation_track_interpolate(t, 0.0)
			elif idle.track_get_type(t) == Animation.TYPE_POSITION_3D and bone == 0:
				_stand_at = idle.position_track_interpolate(t, 0.0)
	root.free()
	_library = library
	return true


# Between standing (0) and the walk as it has just been posed (1).
static func _settle(sk: Skeleton3D, amount: float) -> void:
	for i in _stand.size():
		var q: Quaternion = _stand[i]
		sk.set_bone_pose_rotation(i, q.slerp(sk.get_bone_pose_rotation(i), amount))
	sk.set_bone_pose_position(0, _stand_at.lerp(sk.get_bone_pose_position(0), amount))


# A full bag does not swing with the arm: the arm that carries stays down.
static func _hang(sk: Skeleton3D) -> void:
	for i in _right_arm:
		var q: Quaternion = _stand[i]
		sk.set_bone_pose_rotation(i, q.slerp(sk.get_bone_pose_rotation(i), 0.22))


static func _pick(rnd: RandomNumberGenerator, from: Array) -> Color:
	return from[rnd.randi() % from.size()]


static func _light(c: Color) -> bool:
	return c.get_luminance() > 0.35


# The colours of a person in an outfit.
static func _look(rnd: RandomNumberGenerator, kind: String, outfit: String) -> Dictionary:
	var skin := _pick(rnd, SKINS)
	var old := kind == "elder"
	var hair := _pick(rnd, GREYS if old else HAIRS)
	var look := {&"skin": skin, &"hair": hair, &"crown": hair, &"beard": skin, &"cover": Color("#f1f0ec"),
		&"trim": Color("#232a3d"), &"detail": Color("#f4f4f1"), &"shoes": _pick(rnd, TRAINERS)}
	if kind != "woman":
		if rnd.randf() < (0.4 if old else 0.07):
			look[&"crown"] = skin   # bald on top
			if not old:
				look[&"hair"] = skin.lerp(hair, 0.35)   # and shaved round it
		var chin := rnd.randf()
		if chin < (0.55 if old else 0.28):
			look[&"beard"] = skin.lerp(hair, 0.85)
		elif chin < (0.7 if old else 0.6):
			look[&"beard"] = skin.lerp(hair, 0.28)   # a shadow of one
	var top: Color
	var bottom: Color
	match outfit:
		"tracksuit":
			top = _pick(rnd, SUITS)
			bottom = top if rnd.randf() < 0.75 else _pick(rnd, [Color("#232a3d"), Color("#1c1d20"), Color("#5a5d63")])
			look[&"trim"] = _pick(rnd, [Color("#232a3d"), Color("#1c1d20"), Color("#2b4a7a")]) if _light(top) else Color("#f1f0ec")
		"polo":
			top = _pick(rnd, TEES)
			bottom = _pick(rnd, JEANS) if rnd.randf() < 0.6 else _pick(rnd, TROUSERS)
			look[&"trim"] = Color("#f1f0ec") if (rnd.randf() < 0.3 and not _light(top)) else top.darkened(0.22)
			if rnd.randf() < 0.3:
				look[&"shoes"] = _pick(rnd, LEATHER)
		"jacket":
			top = _pick(rnd, JACKETS)
			look[&"detail"] = _pick(rnd, SHIRTS) if rnd.randf() < 0.6 else _pick(rnd, TEES)
			bottom = _pick(rnd, JEANS) if rnd.randf() < 0.55 else _pick(rnd, SUIT_LEGS)
			if rnd.randf() < 0.65:
				look[&"shoes"] = _pick(rnd, LEATHER)
		"shirt":
			top = _pick(rnd, SHIRTS)
			bottom = _pick(rnd, SUIT_LEGS)
			look[&"detail"] = _pick(rnd, LEATHER)   # the belt
			look[&"shoes"] = _pick(rnd, LEATHER)
		"djellaba":
			top = _pick(rnd, ROBES)
			bottom = top.darkened(0.06)
			look[&"trim"] = top.darkened(0.14)
			look[&"shoes"] = _pick(rnd, SANDALS)
		"dress":
			top = _pick(rnd, DRESSES)
			bottom = Color("#2a2c31")
			look[&"shoes"] = _pick(rnd, [Color("#f2f2f0"), Color("#1c1b1a"), Color("#d9cdb4"), Color("#5a3f2a")])
		"coat":
			top = _pick(rnd, COATS)
			look[&"detail"] = _pick(rnd, TEES) if rnd.randf() < 0.5 else _pick(rnd, SHIRTS)
			bottom = _pick(rnd, JEANS) if rnd.randf() < 0.5 else _pick(rnd, SUIT_LEGS)
			if rnd.randf() < 0.5:
				look[&"shoes"] = _pick(rnd, LEATHER)
		_:   # a tunic over trousers
			top = _pick(rnd, DRESSES) if rnd.randf() < 0.6 else _pick(rnd, TEES)
			bottom = _pick(rnd, JEANS) if rnd.randf() < 0.6 else _pick(rnd, SUIT_LEGS)
	look[&"top"] = top
	look[&"bottom"] = bottom
	if kind == "woman":
		var scarf := _pick(rnd, SCARVES)
		if scarf.is_equal_approx(top):
			scarf = top.lightened(0.35)
		look[&"cover"] = scarf
	return look


static func _wear(sk: Skeleton3D, what: String, look: Dictionary, shadow := true) -> MeshInstance3D:
	if not _meshes.has(what):
		return null
	var parts: Array = _meshes[what]
	var mi := MeshInstance3D.new()
	mi.name = what
	mi.mesh = parts[0]
	mi.skin = parts[1]
	mi.visibility_range_end = FAR
	mi.extra_cull_margin = 0.4
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	for key in look:
		mi.set_instance_shader_parameter(key, look[key])
	return mi


# Somebody of the street: who, wearing what, in which colours, how tall.
# Feet at y = 0, facing -z.
static func person(rnd: RandomNumberGenerator) -> Node3D:
	var who := rnd.randf()
	var kind := "man" if who < 0.46 else ("woman" if who < 0.78 else "elder")
	var outfits: Array = WEAR[kind]
	return dressed(rnd, kind, outfits[rnd.randi() % outfits.size()])


# A person of a kind (man, woman, elder) in an outfit that kind wears.
static func dressed(rnd: RandomNumberGenerator, kind: String, outfit: String) -> Node3D:
	if not _load() or not _meshes.has(kind + "_" + outfit):
		return Node3D.new()
	var body := Body.new()
	body.name = "Person"
	var tall := rnd.randf_range(0.955, 1.035)
	if kind == "woman":
		tall = rnd.randf_range(0.9, 0.965)
	elif kind == "elder":
		tall = rnd.randf_range(0.93, 1.0)
	var build := rnd.randf_range(0.94, 1.07)
	var frame := Node3D.new()
	frame.name = "Armature"
	frame.rotation.y = PI   # the model looks along +z
	frame.scale = Vector3(tall * build, tall, tall * lerpf(1.0, build, 0.6))
	body.add_child(frame)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	for b in _bones:
		sk.add_bone(b[0])
	for i in _bones.size():
		sk.set_bone_parent(i, _bones[i][1])
		sk.set_bone_rest(i, _bones[i][2])
	sk.reset_bone_poses()
	frame.add_child(sk)
	var look := _look(rnd, kind, outfit)
	_wear(sk, kind + "_" + outfit, look)
	# on the head, across the body, in the hand: two things at most
	var things := 0
	if kind != "woman":
		var head := rnd.randf()
		var robe := outfit == "djellaba"
		if head < (0.55 if robe else (0.2 if kind == "elder" else 0.0)):
			_wear(sk, "kufi", {&"cover": _pick(rnd, [Color("#f3efe4"), Color("#f3efe4"), Color("#e9e1cd"), Color("#8c1f2c")])}, false)
			things += 1
		elif kind == "man" and not robe and head < {"tracksuit": 0.45, "polo": 0.22}.get(outfit, 0.08):
			var cap := _pick(rnd, CAPS)
			_wear(sk, "cap", {&"cover": look[&"top"] if (outfit == "tracksuit" and rnd.randf() < 0.5) else cap}, false)
			things += 1
		if kind == "man" and outfit in ["tracksuit", "polo"] and rnd.randf() < 0.3:
			_wear(sk, "bag", {&"detail": _pick(rnd, [Color("#1c1d20"), Color("#1c1d20"), Color("#232a3d"), Color("#4a3628")])}, false)
			things += 1
	if things < 2 and rnd.randf() < (0.2 if kind == "woman" else 0.1):
		_wear(sk, "shopping", {&"trim": _pick(rnd, CARRIER)})
		body.carries = true
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body.add_child(player)
	player.add_animation_library(&"", _library)
	player.playback_default_blend_time = 0.45
	# the player rests while nobody can see the person
	var seen := VisibleOnScreenEnabler3D.new()
	seen.name = "Seen"
	seen.aabb = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.95, 1.2))
	body.add_child(seen)
	seen.enable_node_path = NodePath("../AnimationPlayer")
	body.player = player
	body.skeleton = sk
	body.seen = seen
	body.reach = frame.scale.z
	body.cycle = rnd.randf()
	body.begin = rnd.randf()
	body.pace = rnd.randf_range(0.42, 0.6)
	return body


# Walking: `phase` grows by four for each metre walked; `amount` is 0
# standing, 1 walking.
static func walk(model: Node3D, phase: float, amount: float) -> void:
	var body := model as Body
	if body != null:
		body.stride(phase, amount)


# Standing with others: talks and listens by turns, each from their own
# moment; now and then one of them looks at a phone instead.
static func chat(model: Node3D, rnd: RandomNumberGenerator) -> void:
	var body := model as Body
	if body == null:
		return
	if body.carries:
		pass   # a hand that holds a bag does not speak: listens
	elif rnd.randf() < 0.16:
		on_phone(model)
	else:
		body.player.animation_set_next(&"talk_once", &"idle_once")
		body.player.animation_set_next(&"idle_once", &"talk_once")
		body.act = &"talk_once" if rnd.randf() < 0.5 else &"idle_once"
	body.begin = rnd.randf()
	if body.is_inside_tree() and not body.walking:
		body.stand()


# Standing and looking at a phone, now and then up from it.
static func on_phone(model: Node3D) -> void:
	var body := model as Body
	if body == null or body.carries:
		return
	_wear(body.skeleton, "phone", {}, false)
	body.carries = true
	body.act = &"phone"
	if body.is_inside_tree() and not body.walking:
		body.stand()
