# Nemla on foot: walks where the stick points (relative to the camera),
# runs when it is pushed all the way, jumps, and gets in and out of cars.
class_name Player
extends CharacterBody3D

const WALK := 4.2
const RUN := 8.0
const GRAVITY := 24.0
const JUMP := 8.5

var model: NemlaModel
var input := Vector2.ZERO   # x: right, y: forward
var running := false
var view_yaw := 0.0         # the camera's yaw, so "forward" is away from it
var car: Car = null
var _jump := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 8
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 2.0
	shape.shape = capsule
	shape.position = Vector3(0, 1.0, 0)
	add_child(shape)
	model = NemlaModel.new()
	add_child(model)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(55)  # steps up kerbs (15 cm)


func jump() -> void:
	_jump = true


func heading() -> float:
	return car.rotation.y if car else model.rotation.y


func _physics_process(delta: float) -> void:
	if car:
		global_position = car.global_position
		return
	var stick := input.limit_length(1.0)
	var dir := Vector3(stick.x, 0, -stick.y).rotated(Vector3.UP, view_yaw)
	var fast := running or stick.length() > 0.92
	var speed := (RUN if fast else WALK) * stick.length()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = -1.0
		if _jump:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	_jump = false
	move_and_slide()
	if stick.length() > 0.1:
		var target := atan2(-dir.x, -dir.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, minf(1.0, delta * 10.0))
	model.ground(is_on_floor(), velocity.y)  # in the air: the jump, the fall, then the landing
	model.animate(Vector2(velocity.x, velocity.z).length(), delta)


func enter(c: Car) -> void:
	car = c
	c.driven = true
	visible = false
	collision_layer = 0
	collision_mask = 0


func leave() -> void:
	if car == null:
		return
	car.driven = false
	car.input = Vector2.ZERO
	global_position = car.exit_point()
	model.rotation.y = car.rotation.y
	car = null
	visible = true
	collision_layer = 4
	collision_mask = 1 | 2 | 8
