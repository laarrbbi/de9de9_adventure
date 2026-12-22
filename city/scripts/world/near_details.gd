# The close-up details of a real city's buildings (balconies, railings,
# open shutters, air conditioners, awnings, the depth around each window).
# A whole city has far too many to keep: they are built for the streets
# around the camera, a few walls each frame so the game never stalls, and
# let go when the camera is far away again.
class_name NearDetails
extends Node3D

const RADIUS := 95.0       # cells this close get their details
const KEEP := 165.0        # and keep them until this far
var budget_usec := 2500   # time spent building per frame

var city: RealCity
var cell := 96.0
var stride := 14
var index := {}    # "ix,iz" -> where its walls are in the numbers
var walls := {}    # "ix,iz" -> PackedFloat32Array
var built := {}    # "ix,iz" -> Node3D (or null when the cell has no wall)
var job := {}      # the cell being built: { key, at, batch, seats }
var seats := {}    # "ix,iz" -> the café chairs put out there (Transform3D: -z the way a sitter looks)
var idle := false  # true when everything near the camera is built


func setup(c: RealCity) -> void:
	city = c
	Facades.ground_at = c.surface_at
	cell = c.map.walls.cell
	stride = int(c.map.walls.stride)
	for key in c.map.walls.cells:
		walls[key] = c._floats(c.map.walls.cells[key])


func _centre(ix: int, iz: int) -> Vector3:
	return Vector3((ix + 0.5) * cell - city.width / 2, 0, (iz + 0.5) * cell - city.depth / 2)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or city == null:
		return
	var p := cam.global_position
	var flat := Vector3(p.x, 0, p.z)
	for key in built.keys():
		var parts: PackedStringArray = key.split(",")
		if _centre(int(parts[0]), int(parts[1])).distance_to(flat) > KEEP:
			if built[key]:
				built[key].queue_free()
			built.erase(key)
			seats.erase(key)
	if job.is_empty():
		idle = false
		var cx := floori((p.x + city.width / 2) / cell)
		var cz := floori((p.z + city.depth / 2) / cell)
		var best := ""
		var best_d := RADIUS
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var key := "%d,%d" % [cx + dx, cz + dz]
				if built.has(key):
					continue
				var d := _centre(cx + dx, cz + dz).distance_to(flat)
				if d < best_d:
					best_d = d
					best = key
		if best == "":
			idle = true
			return
		if not walls.has(best):
			built[best] = null
			return
		job = {"key": best, "at": 0, "batch": Batch.new(), "seats": []}
	var w: PackedFloat32Array = walls[job.key]
	var until := Time.get_ticks_usec() + budget_usec
	while job.at < w.size() and Time.get_ticks_usec() < until:
		Facades.wall(job.batch, w, job.at, job.seats)
		job.at += stride
	if job.at >= w.size():
		var node := Node3D.new()
		node.name = "Near_" + job.key.replace(",", "_")
		add_child(node)
		for key in ["iron", "shutter", "ac", "ac_box", "dish", "awning", "cafe_chair"]:
			job.batch.no_shadow(key)
		job.batch.build(node)
		built[job.key] = node
		seats[job.key] = job.seats
		job = {}
