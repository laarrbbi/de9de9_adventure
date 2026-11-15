# The minimap: the city's roads around Nemla, turned so the way the camera
# looks is up, with the job's place, the stations and homes.
class_name Minimap
extends Control

const SCALE := 0.32  # pixels per metre

var roads := []
var points := []   # { pos: Vector3, color }
var target := Vector3.INF
var center := Vector3.ZERO
var yaw := 0.0
var coast_z := INF


func _ready() -> void:
	custom_minimum_size = Vector2(124, 124)
	mouse_filter = MOUSE_FILTER_IGNORE


func _to_map(p: Vector3) -> Vector2:
	var d := Vector2(p.x - center.x, p.z - center.z).rotated(yaw)
	return size / 2 + d * SCALE


func _draw() -> void:
	var r := size.x / 2
	var c := size / 2
	draw_circle(c, r, Color("#dfe7e2"))
	for road in roads:
		var a := _to_map(Vector3(road.a.x, 0, road.a.y))
		var b := _to_map(Vector3(road.b.x, 0, road.b.y))
		var seg := _clip(a, b, c, r - 2)
		if not seg.is_empty():
			draw_line(seg[0], seg[1], Color("#8e9aa0"), maxf(2.0, road.w * SCALE))
	for p in points:
		var m := _to_map(p.pos)
		if m.distance_to(c) < r - 6:
			draw_circle(m, 5, p.color)
			draw_arc(m, 5, 0, TAU, 12, Color.WHITE, 1.5, true)
	if target != Vector3.INF:
		var m := _to_map(target)
		if m.distance_to(c) > r - 8:
			m = c + (m - c).normalized() * (r - 8)
		draw_circle(m, 7, Color("#ffc93c"))
		draw_arc(m, 7, 0, TAU, 16, Color("#2f3f47"), 2.0, true)
	# Nemla in the middle, pointing up
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(7, 7), c + Vector2(0, 3), c + Vector2(-7, 7)]), Color("#e7464e"))
	draw_arc(c, r - 1, 0, TAU, 64, Color("#2f3f47"), 3.0, true)


# The part of segment a-b inside the circle (c, r), or [].
func _clip(a: Vector2, b: Vector2, c: Vector2, r: float) -> Array:
	var d := b - a
	var f := a - c
	var qa := d.dot(d)
	var qb := 2.0 * f.dot(d)
	var qc := f.dot(f) - r * r
	var disc := qb * qb - 4.0 * qa * qc
	if qa == 0.0 or disc < 0.0:
		return []
	var root := sqrt(disc)
	var t0 := maxf(0.0, (-qb - root) / (2.0 * qa))
	var t1 := minf(1.0, (-qb + root) / (2.0 * qa))
	if t0 > t1:
		return []
	return [a + d * t0, a + d * t1]
