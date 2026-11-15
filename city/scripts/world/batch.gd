# Collects many copies of the same mesh (palms, lamps, buildings) and draws
# each kind as one MultiMesh: one draw call however many there are.
class_name Batch
extends RefCounted

var _groups := {}


func add(key: String, mesh: Mesh, material: Material, xform: Transform3D) -> void:
	if not _groups.has(key):
		_groups[key] = {"mesh": mesh, "material": material, "xforms": []}
	_groups[key].xforms.append(xform)


func build(parent: Node3D) -> void:
	for key in _groups:
		var g: Dictionary = _groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g.mesh
		mm.instance_count = g.xforms.size()
		for i in g.xforms.size():
			mm.set_instance_transform(i, g.xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = key.validate_node_name()
		mmi.multimesh = mm
		mmi.material_override = g.material
		parent.add_child(mmi)
	_groups.clear()
