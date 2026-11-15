# Nemla in 3D, full body, like the De9De9 mascot costume: a big mint head
# with brown eyes, brows and a red smile, two antennae, the De9De9 logo on
# the chest, a big round lower body, thick legs and big feet. Built from
# simple shapes, so it stays light on phones. Faces -Z. animate() swings
# the arms and legs as Nemla walks.
class_name NemlaModel
extends Node3D

const MINT := Color("#7fd4b6")
const MINT_DARK := Color("#69c3a4")
const INK := Color("#2f3f47")
const SIZE := 0.88  # the whole costume, scaled to about 2.4 m

var _body: Node3D
var _head: Node3D
var _legs := []
var _arms := []
var _antennae := []
var _phase := 0.0
var _time := 0.0


func _ready() -> void:
	scale = Vector3.ONE * SIZE
	var fabric := Kit.color(MINT, 0.95)
	var fabric_dark := Kit.color(MINT_DARK, 0.95)
	_body = _node(self, Vector3.ZERO)

	for s in [-1, 1]:
		var hip := _node(_body, Vector3(s * 0.19, 0.66, 0))
		_part(hip, "cyl", Vector3(0.24, 0.6, 0.24), Vector3(0, -0.3, 0), fabric_dark)
		_part(hip, "sphere", Vector3(0.3, 0.2, 0.42), Vector3(0, -0.6, -0.08), fabric)
		_legs.append(hip)

	_part(_body, "sphere", Vector3(1.0, 0.9, 0.9), Vector3(0, 0.98, 0.04), fabric)  # the big round lower body
	_part(_body, "sphere", Vector3(0.66, 0.74, 0.56), Vector3(0, 1.5, 0), fabric)   # chest
	_part(_body, "cyl", Vector3(0.3, 0.22, 0.3), Vector3(0, 1.83, 0), fabric_dark)  # neck
	var logo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.36)
	logo.mesh = quad
	logo.material_override = Kit.picture("logo", false, true)
	logo.position = Vector3(0, 1.55, -0.285)
	logo.rotation = Vector3(-0.12, PI, 0)
	_body.add_child(logo)

	for s in [-1, 1]:
		var shoulder := _node(_body, Vector3(s * 0.33, 1.7, 0))
		var arm := _part(shoulder, "cyl", Vector3(0.18, 0.66, 0.18), Vector3(s * 0.08, -0.31, 0), fabric_dark)
		arm.rotation.z = s * 0.25
		_part(shoulder, "sphere", Vector3(0.22, 0.24, 0.22), Vector3(s * 0.17, -0.66, 0), fabric)
		_arms.append(shoulder)

	_head = _node(_body, Vector3(0, 1.9, 0))
	_part(_head, "sphere", Vector3(1.08, 0.88, 0.86), Vector3(0, 0.38, 0), fabric)
	for s in [-1, 1]:
		_part(_head, "sphere", Vector3(0.22, 0.28, 0.12), Vector3(s * 0.18, 0.46, -0.37), Kit.color(Color.WHITE, 0.4))
		_part(_head, "sphere", Vector3(0.13, 0.16, 0.06), Vector3(s * 0.175, 0.44, -0.425), Kit.color(Color("#6b3a2a"), 0.4))
		_part(_head, "sphere", Vector3(0.07, 0.09, 0.04), Vector3(s * 0.175, 0.44, -0.448), Kit.color(Color("#1b1f22"), 0.3))
		_part(_head, "sphere", Vector3(0.035, 0.035, 0.02), Vector3(s * 0.175 + 0.025, 0.47, -0.462), Kit.color(Color.WHITE, 0.2))
		var brow := _part(_head, "box", Vector3(0.17, 0.03, 0.03), Vector3(s * 0.19, 0.63, -0.37), Kit.color(INK))
		brow.rotation.z = s * -0.3
		var lid := _part(_head, "box", Vector3(0.2, 0.025, 0.02), Vector3(s * 0.18, 0.58, -0.425), Kit.color(INK))
		lid.rotation.z = s * -0.15
	var mouth := _part(_head, "dome", Vector3(0.38, 0.34, 0.12), Vector3(0, 0.25, -0.375), Kit.color(Color("#d23a40"), 0.5))
	mouth.rotation.z = PI
	_part(_head, "sphere", Vector3(0.12, 0.05, 0.04), Vector3(0, 0.2, -0.43), Kit.color(Color("#a8262d"), 0.5))
	for s in [-1, 1]:
		var root := _node(_head, Vector3(s * 0.2, 0.76, 0.02))
		var low := _part(root, "cyl", Vector3(0.07, 0.34, 0.07), Vector3(s * 0.06, 0.15, 0.03), fabric_dark)
		low.rotation = Vector3(0.2, 0, -s * 0.4)
		var high := _part(root, "cyl", Vector3(0.06, 0.3, 0.06), Vector3(s * 0.16, 0.38, -0.02), fabric_dark)
		high.rotation = Vector3(-0.35, 0, -s * 0.15)
		_part(root, "sphere", Vector3(0.13, 0.13, 0.13), Vector3(s * 0.2, 0.53, -0.07), fabric)
		_antennae.append(root)

	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _node(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _part(parent: Node3D, kind: String, scale_: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Kit.mesh(kind)
	mi.scale = scale_
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# speed: how fast Nemla moves now (m/s). Arms and legs swing in step; when
# standing, Nemla breathes and the antennae wobble.
func animate(speed: float, delta: float) -> void:
	_time += delta
	var amount := clampf(speed / 6.0, 0.0, 1.0)
	_phase += delta * (3.0 + speed * 1.5)
	var swing := sin(_phase) * 0.75 * amount
	_legs[0].rotation.x = swing
	_legs[1].rotation.x = -swing
	_arms[0].rotation.x = -swing * 0.9
	_arms[1].rotation.x = swing * 0.9
	_body.position.y = absf(sin(_phase)) * 0.08 * amount + sin(_time * 2.0) * 0.01 * (1.0 - amount)
	_body.rotation.z = sin(_phase) * 0.04 * amount
	_head.rotation.x = sin(_time * 1.6) * 0.03 + amount * 0.06
	for i in _antennae.size():
		_antennae[i].rotation.x = sin(_time * 3.0 + i) * 0.12 + amount * 0.3
		_antennae[i].rotation.z = sin(_time * 2.3 + i * 2.0) * 0.08


# A wave, for the phone and happy moments.
func wave(delta: float) -> void:
	_time += delta
	_arms[1].rotation.x = -2.6
	_arms[1].rotation.z = sin(_time * 8.0) * 0.4
