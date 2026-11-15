# The camera behind Nemla (or the car): it follows, turns to look ahead
# when moving, can be swung round by dragging, and pulls in rather than go
# through walls.
class_name CameraRig
extends Node3D

var target: Player
var yaw := 0.0
var pitch := -0.18
var camera: Camera3D
var _arm: SpringArm3D
var _since_drag := 10.0


func _ready() -> void:
	_arm = SpringArm3D.new()
	_arm.collision_mask = 1
	_arm.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	add_child(_arm)
	camera = Camera3D.new()
	camera.fov = 68
	camera.far = 3200
	camera.near = 0.15
	_arm.add_child(camera)


func drag(delta_px: Vector2) -> void:
	yaw -= delta_px.x * 0.006
	pitch = clampf(pitch - delta_px.y * 0.004, -1.2, 0.25)
	_since_drag = 0.0


func snap() -> void:
	yaw = target.heading()
	_place(1.0)


func _process(delta: float) -> void:
	if target == null:
		return
	_since_drag += delta
	var driving := target.car != null
	var moving: float = target.car.speed if driving else Vector2(target.velocity.x, target.velocity.z).length()
	# Look the way Nemla goes, unless the player just swung the camera.
	if absf(moving) > 1.0 and _since_drag > 1.6:
		var behind := target.heading()
		yaw = lerp_angle(yaw, behind, minf(1.0, delta * (2.6 if driving else 1.2)))
		if driving:
			pitch = lerpf(pitch, -0.22, delta)
	_place(delta)


func _place(delta: float) -> void:
	var driving := target.car != null
	var focus: Vector3 = (target.car.global_position if driving else target.global_position) + Vector3(0, 2.0 if driving else 1.9, 0)
	global_position = global_position.lerp(focus, minf(1.0, delta * 12.0)) if delta < 1.0 else focus
	_arm.rotation = Vector3(pitch, yaw, 0)
	var length := 8.5 if driving else 4.6
	_arm.spring_length = lerpf(_arm.spring_length, length, minf(1.0, delta * 3.0))
	target.view_yaw = yaw
