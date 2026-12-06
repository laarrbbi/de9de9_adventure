# Nemla in 3D, full body, like the De9De9 mascot costume: a big mint head
# with brown eyes, brows and a red smile, two antennae, the De9De9 logo on
# the chest, a big round lower body, thick legs and big feet, in soft fleece.
#
# The model, its skeleton and its animations are made in Blender by
# tools/blender/nemla.py (assets/models/nemla.glb): idle, walk, jog, run,
# jump_up, fall, land, wave, cheer, sit. Here they are blended as the game
# needs them:
#   animate(speed, delta)   idle, walk, jog and run mixed by how fast Nemla
#                           moves, played at the pace that keeps the feet
#                           from sliding
#   ground(on_floor, rise)  tells whether Nemla is in the air: jump, fall, land
#   wave(delta)             a wave, for as long as it is called
#   cheer()                 two happy hops, arms up (a job is paid)
#   sit(on)                 the driving pose
# The model faces -Z.
class_name NemlaModel
extends Node3D

const SCENE := "res://assets/models/nemla.glb"
const SIZE := 1.0   # the costume as modelled: 2.3 m to the top of the head, 2.8 m with the antennae
# The speeds (m/s) at which the feet of "walk", "jog" and "run" do not slide
# when played at their own pace; nemla.py prints them.
const WALK_PACE := 1.29
const JOG_PACE := 2.92
const RUN_PACE := 5.94
const LOOPS := ["idle", "walk", "jog", "run", "fall", "wave", "sit"]
const WAVING := ["upperarm_R", "forearm_R", "hand_R", "neck", "head"]  # the bones a wave takes over

var _tree: AnimationTree
var _speed := 0.0
var _on_floor := true
var _rise := 0.0
var _off_floor := 0.0   # seconds since the ground was last felt
var _in_air := false
var _falling := false
var _air := 0.0         # how much of the pose is the jump or the fall
var _wave := 0.0        # seconds of waving left
var _wave_mix := 0.0
var _act := ""          # "cheer" or "sit" while it plays
var _act_left := 0.0
var _act_mix := 0.0
var _cheer_asked := -1.0  # when (s) a cheer was asked for while Nemla was out of sight (in the car)


func _ready() -> void:
	scale = Vector3.ONE * SIZE
	add_to_group("nemla")
	var model: Node3D = (load(SCENE) as PackedScene).instantiate()
	model.rotation.y = PI  # modelled looking at +Z, the game looks along -Z
	add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_dress(mi.mesh)
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in LOOPS:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_tree = AnimationTree.new()
	_tree.tree_root = _blend_tree(player.get_animation("wave"))
	model.add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true
	_tree.set("parameters/air_state/transition_request", "fall")
	_tree.set("parameters/act/transition_request", "cheer")


# The materials as the game wants them: glTF knows colour, roughness and
# normal; the fleece's sheen and the mint in the vertices are set here.
static func _dress(mesh: Mesh) -> void:
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if mat == null:
			continue
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		match mat.resource_name:
			"fleece":
				mat.vertex_color_use_as_albedo = true  # mint, darker limbs, shade in the folds, the red mouth
				mat.roughness = 1.0
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP  # soft, the light creeps round it
				mat.rim_enabled = true
				mat.rim = 0.2
				mat.rim_tint = 0.8
			"eyes":
				mat.vertex_color_use_as_albedo = false
				mat.roughness = 0.08
				mat.metallic_specular = 0.7
			"logo":
				mat.vertex_color_use_as_albedo = false
				mat.roughness = 0.85


# idle / walk / jog / run by speed, at their pace; over them the jump and the fall,
# the landing, the wave (arm and head only, so Nemla can wave while walking)
# and the whole-body acts (cheer, sit).
func _blend_tree(wave_clip: Animation) -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var move := AnimationNodeBlendSpace1D.new()
	move.min_space = 0.0
	move.max_space = RUN_PACE
	move.sync = true  # walk, jog and run are as long as each other and stay in step
	move.add_blend_point(_clip("idle"), 0.0, -1, &"idle")
	move.add_blend_point(_clip("walk"), WALK_PACE, -1, &"walk")
	move.add_blend_point(_clip("jog"), JOG_PACE, -1, &"jog")
	move.add_blend_point(_clip("run"), RUN_PACE, -1, &"run")
	tree.add_node("move", move)
	tree.add_node("pace", AnimationNodeTimeScale.new())
	tree.connect_node("pace", 0, "move")

	var air_state := AnimationNodeTransition.new()
	air_state.xfade_time = 0.18
	air_state.add_input("up")
	air_state.add_input("fall")
	tree.add_node("air_state", air_state)
	tree.add_node("jump_up", _clip("jump_up"))
	tree.add_node("fall", _clip("fall"))
	tree.connect_node("air_state", 0, "jump_up")
	tree.connect_node("air_state", 1, "fall")
	tree.add_node("air", AnimationNodeBlend2.new())
	tree.connect_node("air", 0, "pace")
	tree.connect_node("air", 1, "air_state")

	var land := AnimationNodeOneShot.new()
	land.fadein_time = 0.05
	land.fadeout_time = 0.22
	tree.add_node("land", land)
	tree.add_node("land_clip", _clip("land"))
	tree.connect_node("land", 0, "air")
	tree.connect_node("land", 1, "land_clip")

	var wave_mix := AnimationNodeBlend2.new()
	wave_mix.filter_enabled = true
	for t in wave_clip.get_track_count():
		var path := wave_clip.track_get_path(t)
		if path.get_subname_count() > 0 and WAVING.has(String(path.get_subname(0))):
			wave_mix.set_filter_path(path, true)
	tree.add_node("wave", wave_mix)
	tree.add_node("wave_clip", _clip("wave"))
	tree.connect_node("wave", 0, "land")
	tree.connect_node("wave", 1, "wave_clip")

	var act := AnimationNodeTransition.new()
	act.xfade_time = 0.2
	act.add_input("cheer")
	act.add_input("sit")
	tree.add_node("act", act)
	tree.add_node("cheer", _clip("cheer"))
	tree.add_node("sit", _clip("sit"))
	tree.connect_node("act", 0, "cheer")
	tree.connect_node("act", 1, "sit")
	tree.add_node("act_mix", AnimationNodeBlend2.new())
	tree.connect_node("act_mix", 0, "wave")
	tree.connect_node("act_mix", 1, "act")
	tree.connect_node("output", 0, "act_mix")
	return tree


func _clip(clip: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


# speed: how fast Nemla moves now (m/s). Standing, Nemla breathes, sways and
# blinks; moving, the steps follow the speed: a walk when slow, then a jog,
# the run's long bouncing strides when fast, mixed in between.
func animate(speed: float, delta: float) -> void:
	_speed = lerpf(_speed, speed, minf(1.0, delta * 9.0))
	var v := _speed / SIZE
	var pace := 1.0
	if v > RUN_PACE:
		pace = v / RUN_PACE          # faster than the run was drawn for: quicker steps
	elif v < WALK_PACE and v > 0.05:
		pace = lerpf(0.8, 1.0, v / WALK_PACE)  # creeping: slower, smaller steps
	_tree.set("parameters/move/blend_position", clampf(v / pace, 0.0, RUN_PACE))
	_tree.set("parameters/pace/scale", pace)

	# In the air? Not for the instant a kerb or a step takes the ground away.
	_off_floor = 0.0 if _on_floor else _off_floor + delta
	var flying := not _on_floor and (_rise > 3.0 or _off_floor > 0.2)
	if flying and not _in_air:
		_in_air = true
		_falling = _rise < 0.5
		_tree.set("parameters/air_state/transition_request", "fall" if _falling else "up")
	elif _in_air and _on_floor:
		_in_air = false
		_tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if _in_air and not _falling and _rise < 0.5:
		_falling = true
		_tree.set("parameters/air_state/transition_request", "fall")
	_air = move_toward(_air, 1.0 if _in_air else 0.0, delta / (0.08 if _in_air else 0.12))
	_tree.set("parameters/air/blend_amount", _air)

	_wave = maxf(0.0, _wave - delta)
	_wave_mix = move_toward(_wave_mix, 1.0 if _wave > 0.0 else 0.0, delta / 0.25)
	_tree.set("parameters/wave/blend_amount", _wave_mix)

	if _act == "cheer":
		_act_left -= delta
		if _act_left <= 0.0:
			_act = ""
	_act_mix = move_toward(_act_mix, 1.0 if _act != "" else 0.0, delta / 0.2)
	_tree.set("parameters/act_mix/blend_amount", _act_mix)
	if _cheer_asked >= 0.0 and is_visible_in_tree():
		var waited := Time.get_ticks_msec() / 1000.0 - _cheer_asked
		_cheer_asked = -1.0
		if waited < 30.0:
			cheer()


# Whether Nemla stands on the ground, and how fast Nemla rises (m/s, falling
# is negative). Called before animate(): a jump throws the arms up, a fall
# lets the legs hang, the landing is a soft squash.
func ground(on_floor: bool, rise: float) -> void:
	_on_floor = on_floor
	_rise = rise


# A wave, for the phone and happy moments: call it each frame while it lasts.
func wave(_delta: float) -> void:
	_wave = 0.3


# Two happy hops with both arms up, when a job is paid. If Nemla is out of
# sight (driving), it is kept for when Nemla gets out, within half a minute.
func cheer() -> void:
	if not is_visible_in_tree():
		_cheer_asked = Time.get_ticks_msec() / 1000.0
		return
	_cheer_asked = -1.0
	if _act == "sit":
		return
	_act = "cheer"
	_act_left = 1.6
	_tree.set("parameters/act/transition_request", "cheer")


# The driving pose: sat 45 cm above the model's origin, hands on the wheel.
func sit(on := true) -> void:
	if on:
		_act = "sit"
		_tree.set("parameters/act/transition_request", "sit")
	elif _act == "sit":
		_act = ""
