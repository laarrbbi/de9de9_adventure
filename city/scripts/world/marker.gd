# A place to go: a glowing ring on the ground and a tall beam of light
# that can be seen from far away, in the colour of what it is.
class_name Marker
extends Node3D

const COLORS := {"job": Color("#ffc93c"), "station": Color("#65cbc4"), "dealer": Color("#7fb6ff"), "house": Color("#7ee08a"), "work": Color("#ff8515"), "story": Color("#ff4fa8")}

var kind := "job"
var id := ""
var radius := 4.0


func _init(k := "job", identity := "", r := 4.0) -> void:
	kind = k
	id = identity
	radius = r


func _ready() -> void:
	var c: Color = COLORS.get(kind, Color.WHITE)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c, 0.55)
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 1.2
	cyl.cap_top = false
	cyl.cap_bottom = false
	ring.mesh = cyl
	ring.material_override = m
	ring.position.y = 0.6
	add_child(ring)
	var beam := MeshInstance3D.new()
	var tall := CylinderMesh.new()
	tall.top_radius = 0.6
	tall.bottom_radius = 0.9
	tall.height = 70
	tall.cap_top = false
	tall.cap_bottom = false
	beam.mesh = tall
	var bm := m.duplicate()
	bm.albedo_color = Color(c, 0.22)
	beam.material_override = bm
	beam.position.y = 35
	add_child(beam)
	var pulse := ring.create_tween().set_loops()
	pulse.tween_property(ring, "scale", Vector3(1.08, 1, 1.08), 0.7).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(ring, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_SINE)


func reached(pos: Vector3) -> bool:
	var d := Vector2(pos.x - global_position.x, pos.z - global_position.z)
	return d.length() < radius + 0.8 and absf(pos.y - global_position.y) < 6.0
