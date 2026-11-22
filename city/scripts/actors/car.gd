# A car Nemla can drive: arcade handling that is easy on a phone (forward
# and back on the stick, left and right to steer), bumps that slow it down,
# wheels that spin, and lights that come on at night.
class_name Car
extends CharacterBody3D

var kind := "petite"
var top_speed := 22.0
var accel := 9.0
var speed := 0.0
var input := Vector2.ZERO   # x: steer, y: throttle (+ forward)
var driven := false
var model: Node3D
var _wheels := []
var _bumped := 0.0

const GRAVITY := 24.0


func setup(car_kind: String, paint: Color, plate: String, stats: Dictionary) -> void:
	kind = car_kind
	top_speed = stats.get("speed", 22.0)
	accel = stats.get("accel", 9.0)
	if model:
		model.queue_free()
	var rnd := RandomNumberGenerator.new()
	model = Models.car(kind, paint, plate, rnd)
	add_child(model)
	_wheels = model.get_meta("wheels")


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 2 | 4
	# a capsule lying along the car: it rides over slopes and kerbs smoothly
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.92
	capsule.height = 4.3
	shape.shape = capsule
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 0.96, 0)
	add_child(shape)
	floor_constant_speed = true
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(48)


# Where the driver sits, and where Nemla gets out.
func exit_point() -> Vector3:
	return global_position + global_basis.x * -2.2 + Vector3(0, 0.3, 0)


func _physics_process(delta: float) -> void:
	var throttle := input.y if driven else 0.0
	var turn := input.x if driven else 0.0
	if throttle != 0.0:
		var braking := signf(throttle) != signf(speed) and absf(speed) > 0.5
		speed += throttle * (accel * 2.2 if braking else accel) * delta
	else:
		speed = move_toward(speed, 0.0, 6.0 * delta)
	speed = clampf(speed, -top_speed * 0.35, top_speed)
	var grip := clampf(absf(speed) / 6.0, 0.0, 1.0)
	rotation.y -= turn * 1.9 * grip * delta * signf(speed)
	var fall := velocity.y - GRAVITY * delta if not is_on_floor() else -1.0
	velocity = -global_basis.z * speed + Vector3(0, fall, 0)
	move_and_slide()
	_bumped -= delta
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.5 and _bumped <= 0.0 and absf(speed) > 4.0:
			speed *= 0.35
			_bumped = 0.4
			if driven:
				Game.bump(absf(speed))
	# the body leans with the ground it stands on
	if model:
		var up := (global_basis.inverse() * get_floor_normal()) if is_on_floor() else Vector3.UP
		var lean := Basis(Quaternion(Vector3.UP, up.normalized())) if up.distance_to(Vector3.UP) > 0.001 else Basis.IDENTITY
		model.basis = model.basis.slerp(lean, minf(1.0, delta * 7.0)).orthonormalized()
	for w in _wheels:
		w.rotation.x -= speed * delta / 0.36
	if _wheels.size() == 4:
		_wheels[0].rotation.y = -turn * 0.35
		_wheels[2].rotation.y = -turn * 0.35
