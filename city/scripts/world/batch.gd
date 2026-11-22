# Collects many copies of the same mesh (palms, lamps, building parts) and
# draws each kind as MultiMeshes: a few draw calls however many there are.
# Copies can carry a colour (COLOR in shaders) and custom data
# (INSTANCE_CUSTOM).
#
# To stay light on phones, a batch can be cut into square cells (`cell`
# metres), so what is off screen is skipped, and each kind can be given a
# distance range (set_range) in which it is seen: a palm's full mesh close
# by, its light one far away, lamps only within a few hundred metres. A
# batch built with `near` shows only within that distance of its centre:
# the city's fine details come in this way, a block at a time.
class_name Batch
extends RefCounted

var _groups := {}
var _ranges := {}
var _flat := {}


func add(key: String, mesh: Mesh, material: Material, xform: Transform3D, color := Color.WHITE, custom := Color(0, 0, 0, 0)) -> void:
	if not _groups.has(key):
		_groups[key] = {"mesh": mesh, "material": material, "xforms": [], "colors": [], "customs": [], "use_colors": false, "use_custom": false}
	var g: Dictionary = _groups[key]
	g.xforms.append(xform)
	g.colors.append(color)
	g.customs.append(custom)
	if color != Color.WHITE:
		g.use_colors = true
	if custom != Color(0, 0, 0, 0):
		g.use_custom = true


# Copies of `key` are seen only from `begin` to `end` metres away (0: no limit).
func set_range(key: String, begin: float, end: float) -> void:
	_ranges[key] = [begin, end]


# Copies of `key` cast no shadow (small or far things: it halves their cost).
func no_shadow(key: String) -> void:
	_flat[key] = true


func is_empty() -> bool:
	return _groups.is_empty()


func build(parent: Node3D, near := 0.0, shadows := true, cell := 0.0) -> void:
	for key in _groups:
		var g: Dictionary = _groups[key]
		var parts := {}
		for i in g.xforms.size():
			var o: Vector3 = (g.xforms[i] as Transform3D).origin
			var id := Vector2i(floori(o.x / cell), floori(o.z / cell)) if cell > 0.0 else Vector2i.ZERO
			if not parts.has(id):
				parts[id] = []
			parts[id].append(i)
		for id in parts:
			_make(parent, key, g, parts[id], near, shadows)
	_groups.clear()


func _make(parent: Node3D, key: String, g: Dictionary, items: Array, near: float, shadows: bool) -> void:
	var origin := Vector3.ZERO
	for i in items:
		origin += (g.xforms[i] as Transform3D).origin
	origin /= items.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = g.use_colors
	mm.use_custom_data = g.use_custom
	mm.mesh = g.mesh
	mm.instance_count = items.size()
	for k in items.size():
		var i: int = items[k]
		var x: Transform3D = g.xforms[i]
		x.origin -= origin
		mm.set_instance_transform(k, x)
		if g.use_colors:
			mm.set_instance_color(k, g.colors[i])
		if g.use_custom:
			mm.set_instance_custom_data(k, g.customs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = key.validate_node_name()
	mmi.set_meta("key", key)
	mmi.multimesh = mm
	mmi.material_override = g.material
	mmi.position = origin
	if not shadows or _flat.has(key):
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if near > 0.0:
		mmi.visibility_range_end = near
		mmi.visibility_range_end_margin = 10.0
	if _ranges.has(key):
		var r: Array = _ranges[key]
		mmi.visibility_range_begin = r[0]
		mmi.visibility_range_end = r[1]
		mmi.visibility_range_begin_margin = 5.0 if r[0] > 0.0 else 0.0
		mmi.visibility_range_end_margin = 5.0 if r[1] > 0.0 else 0.0
	parent.add_child(mmi)
