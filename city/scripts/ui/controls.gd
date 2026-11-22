# Touch controls for a phone held sideways: a stick on the left, drag on
# the right to look around, and round buttons (each finger tracked on its
# own, so you can steer and press at once). Arrow keys / WASD, Shift, Space,
# E, F and P do the same on a computer.
class_name Controls
extends Control

signal pressed(button: String)

const STICK_RADIUS := 56.0

var stick := Vector2.ZERO       # x right, y forward
var holding := {}               # button name → true while held
var buttons := {}               # button name → Control (drawn by the HUD)
var enabled := true
var on_drag: Callable

var _stick_finger := -1
var _stick_center := Vector2.ZERO
var _stick_now := Vector2.ZERO
var _look_finger := -1
var _look_last := Vector2.ZERO
var _button_fingers := {}       # finger → button name


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var pos := _local(event.position)
		if event.pressed:
			for name in buttons:
				var b: Control = buttons[name]
				if b.is_visible_in_tree() and b.get_global_rect().grow(6).has_point(pos):
					_button_fingers[event.index] = name
					holding[name] = true
					pressed.emit(name)
					get_viewport().set_input_as_handled()
					return
			if pos.x < size.x * 0.42 and pos.y > size.y * 0.3:
				_stick_finger = event.index
				_stick_center = pos
				_stick_now = pos
			else:
				_look_finger = event.index
				_look_last = pos
		else:
			if _button_fingers.has(event.index):
				holding.erase(_button_fingers[event.index])
				_button_fingers.erase(event.index)
			if event.index == _stick_finger:
				_stick_finger = -1
				stick = Vector2.ZERO
			if event.index == _look_finger:
				_look_finger = -1
		queue_redraw()
	elif event is InputEventScreenDrag:
		var pos := _local(event.position)
		if event.index == _stick_finger:
			_stick_now = pos
			var d := (pos - _stick_center) / STICK_RADIUS
			stick = Vector2(d.x, -d.y).limit_length(1.0)
			queue_redraw()
		elif event.index == _look_finger and on_drag.is_valid():
			on_drag.call(pos - _look_last)
			_look_last = pos


# Lets go of everything held (the stick, the look drag, the buttons): used
# when the controls are switched off while fingers are still down.
func release() -> void:
	stick = Vector2.ZERO
	holding.clear()
	_button_fingers.clear()
	_stick_finger = -1
	_look_finger = -1
	queue_redraw()


func _local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


# The stick and keys together.
func move() -> Vector2:
	var keys := Vector2(
		float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) - float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)))
	return stick if keys == Vector2.ZERO else keys.limit_length(1.0)


func running() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or stick.length() > 0.95


func held(name: String) -> bool:
	return holding.has(name) or (name == "action" and Input.is_key_pressed(KEY_F))


func _unhandled_key_input(event: InputEvent) -> void:
	if not enabled or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_E:
			pressed.emit("car")
		KEY_F:
			pressed.emit("action")
		KEY_SPACE:
			pressed.emit("jump")
		KEY_P, KEY_TAB:
			pressed.emit("phone")


func _draw() -> void:
	var base := Vector2(110, size.y - 105)
	var center := _stick_center if _stick_finger >= 0 else base
	draw_circle(center, STICK_RADIUS + 8, Color(1, 1, 1, 0.18))
	draw_arc(center, STICK_RADIUS + 8, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0, true)
	var knob := center + Vector2(stick.x, -stick.y) * STICK_RADIUS
	draw_circle(knob, 26, Color(1, 1, 1, 0.7))
