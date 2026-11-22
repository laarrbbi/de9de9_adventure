# The minimap: the city around Nemla, turned so the way the camera looks is
# up, with the job's place, the stations and homes. In a real city it shows
# the city's own map (streets, walkways, the sea); in a hand-built one, the
# roads as lines.
class_name Minimap
extends Control

const SCALE := 0.32  # pixels per metre

var roads := []
var points := []   # { pos: Vector3, color }
var target := Vector3.INF
var story := Vector3.INF   # the story's place, shown like the job's, in pink
var center := Vector3.ZERO
var yaw := 0.0
var coast_z := INF
var paint: Texture2D
var map_size := Vector2.ZERO
var _map: Control
var _top: Control

const MAP_SHADER := "shader_type canvas_item;
void fragment() {
	vec4 p = texture(TEXTURE, UV);
	vec3 c = vec3(0.875, 0.906, 0.886);
	c = mix(c, vec3(0.8, 0.78, 0.7), 1.0 - smoothstep(0.47, 0.52, p.b));
	c = mix(c, vec3(0.5, 0.54, 0.58), 1.0 - smoothstep(0.47, 0.53, p.r));
	c = mix(c, vec3(0.5, 0.72, 0.84), smoothstep(0.5, 0.52, p.a));
	COLOR = vec4(c, 1.0);
}"


func _ready() -> void:
	custom_minimum_size = Vector2(124, 124)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_map = Control.new()
	_top = Control.new()
	for layer in [_map, _top]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = MAP_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_map.material = mat
	_map.draw.connect(_draw_map)
	_top.draw.connect(_draw_top)


# Shows a real city's map (its paint texture, map_size metres across).
func show_map(texture: Texture2D, size_m: Vector2) -> void:
	paint = texture
	map_size = size_m


func refresh() -> void:
	queue_redraw()
	_map.queue_redraw()
	_top.queue_redraw()


func _to_map(p: Vector3) -> Vector2:
	var d := Vector2(p.x - center.x, p.z - center.z).rotated(yaw)
	return size / 2 + d * SCALE


func _draw() -> void:
	draw_circle(size / 2, size.x / 2, Color("#dfe7e2"))


func _draw_map() -> void:
	if paint == null:
		return
	var half := size.x * 0.72 / SCALE  # metres: enough to fill the circle at any turn
	var px := Vector2(paint.get_size()) / map_size
	var src := Rect2((Vector2(center.x, center.z) + map_size / 2 - Vector2(half, half)) * px, Vector2(half, half) * 2.0 * px)
	_map.draw_set_transform(size / 2, yaw, Vector2.ONE)
	_map.draw_texture_rect_region(paint, Rect2(-half * SCALE, -half * SCALE, half * 2 * SCALE, half * 2 * SCALE), src)


func _draw_top() -> void:
	var r := size.x / 2
	var c := size / 2
	if paint == null:
		for road in roads:
			var a := _to_map(Vector3(road.a.x, 0, road.a.y))
			var b := _to_map(Vector3(road.b.x, 0, road.b.y))
			var seg := _clip(a, b, c, r - 2)
			if not seg.is_empty():
				_top.draw_line(seg[0], seg[1], Color("#8e9aa0"), maxf(2.0, road.w * SCALE))
	for p in points:
		var m := _to_map(p.pos)
		if m.distance_to(c) < r - 6:
			_top.draw_circle(m, 5, p.color)
			_top.draw_arc(m, 5, 0, TAU, 12, Color.WHITE, 1.5, true)
	if story != Vector3.INF:
		var m := _to_map(story)
		if m.distance_to(c) > r - 8:
			m = c + (m - c).normalized() * (r - 8)
		_top.draw_circle(m, 7, UI.PINK)
		_top.draw_arc(m, 7, 0, TAU, 16, Color.WHITE, 2.0, true)
	if target != Vector3.INF:
		var m := _to_map(target)
		if m.distance_to(c) > r - 8:
			m = c + (m - c).normalized() * (r - 8)
		_top.draw_circle(m, 7, Color("#ffc93c"))
		_top.draw_arc(m, 7, 0, TAU, 16, Color("#2f3f47"), 2.0, true)
	# Nemla in the middle, pointing up
	_top.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(7, 7), c + Vector2(0, 3), c + Vector2(-7, 7)]), Color("#e7464e"))
	_top.draw_arc(c, r - 1, 0, TAU, 64, Color("#2f3f47"), 3.0, true)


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
