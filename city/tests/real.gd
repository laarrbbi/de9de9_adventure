# Builds a real city and takes views of it, for checking how it looks.
#   xvfb-run godot --path city --resolution 1266x585 -s res://tests/real.gd -- /tmp/real alger [hour] [view ...]
# Views are named below per city; with none given, all are taken. A view can
# also be "at:x,z,heading[,pitch[,height]]" (metres, degrees: 0 looks north).
extends SceneTree

var out := "/tmp/real"
var hour := 16.5
var city: RealCity
var cam: Camera3D
var sky: DaySky

# name: [place id, metres along the street from it, +1/-1 which way to look, eye height, pitch (deg)]
# or [x, y above ground, z, look-at x, y, z] for a view from the air.
const VIEWS := {
	"alger": {
		"gare": ["gare", 0.0, 1, 1.7, 2.0], "poste": ["grande_poste", -30.0, 1, 1.7, 6.0], "front": ["front_de_mer", 0.0, 1, 1.7, 3.0],
		"front2": ["front_de_mer", 60.0, -1, 1.7, 3.0], "didouche": ["didouche", 0.0, 1, 1.7, 5.0], "casbah": ["casbah", 0.0, 1, 1.7, 0.0],
		"martyrs": ["place_martyrs", 0.0, -1, 1.7, 4.0], "babeloued": ["bab_el_oued", 0.0, 1, 1.7, 4.0], "maqam": ["maqam", 0.0, 1, 1.7, 8.0],
		"bay": [900.0, 260.0, -600.0, -200.0, 20.0, -300.0], "port": [700.0, 120.0, -900.0, 200.0, 10.0, -700.0],
		"hills": [1300.0, 180.0, 1400.0, 200.0, 60.0, 900.0], "top": [0.0, 900.0, -300.0, 0.0, 0.0, -310.0],
	},
	"oran": {
		"armes": ["place_armes", -25.0, 1, 1.7, 6.0], "front": ["front_de_mer", 0.0, 1, 1.7, 3.0], "ville": ["hotel_de_ville", -20.0, 1, 1.7, 8.0],
		"disquaire": ["disquaire", -18.0, 1, 1.7, 6.0], "gare": ["gare", 0.0, 1, 1.7, 3.0], "tram": ["tram", 0.0, 1, 1.7, 3.0],
		"houari": ["sidi_el_houari", 0.0, 1, 1.7, 3.0], "santa": ["murdjadjo", 0.0, 1, 1.7, 10.0],
		"bay": [600.0, 300.0, -1900.0, -300.0, 60.0, -200.0], "mount": [-600.0, 120.0, 300.0, -1700.0, 380.0, -600.0],
	},
	"constantine": {
		"mcid": ["sidi_mcid_w", -40.0, 1, 1.7, 4.0], "rached": ["sidi_rached_e", -30.0, 1, 1.7, 3.0], "martyrs": ["place_martyrs", 0.0, 1, 1.7, 5.0],
		"kasbah": ["kasbah", 0.0, 1, 1.7, 3.0], "emir": ["emir", -40.0, 1, 1.7, 8.0], "gare": ["gare", 0.0, 1, 1.7, 3.0],
		"gorge": [350.0, 120.0, -1250.0, -150.0, 560.0, -900.0], "air": [900.0, 500.0, 400.0, -100.0, 600.0, -800.0],
	},
	"bejaia": {
		"gueydon": ["gueydon", 0.0, 1, 1.7, 4.0], "bab": ["bab_el_bahr", -15.0, 1, 1.7, 6.0], "port": ["port", 0.0, 1, 1.7, 3.0],
		"brise": ["plage", 0.0, 1, 1.7, 3.0], "cap": ["cap_carbon", -20.0, 1, 1.7, 6.0], "hauts": ["hauts", 0.0, 1, 1.7, 2.0],
		"bay": [1500.0, 260.0, 1900.0, 0.0, 120.0, 400.0], "gouraya": [600.0, 200.0, 1500.0, -200.0, 500.0, -400.0],
	},
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var id: String = args[1] if args.size() > 1 else "alger"
	if args.size() > 2:
		hour = float(args[2])
	_run.call_deferred(id, args.slice(3))


func _shot(name: String) -> void:
	for i in 4:
		await process_frame
	var tries := 0
	while not city.details.idle and tries < 120:
		await process_frame
		tries += 1
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, city.city.id, name.validate_filename().replace(",", "_")])
	print("shot %s: %d draw calls, %dk triangles" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	if OS.get_environment("CITY_COUNT") != "":
		_count()


# What the triangles on screen are made of (set CITY_COUNT=1).
func _count() -> void:
	var totals := {}
	for mmi in city.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = mmi.multimesh
		var d: float = (mmi.global_position - cam.global_position).length()
		if (mmi.visibility_range_end > 0.0 and d > mmi.visibility_range_end) or d < mmi.visibility_range_begin:
			continue
		var tris := 0
		for si in mm.mesh.get_surface_count():
			var a := mm.mesh.surface_get_arrays(si)
			tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
		var key: String = mmi.get_meta("key", String(mmi.name))
		totals[key] = totals.get(key, 0) + tris * mm.instance_count
	var meshes := 0
	for mi in city.find_children("*", "MeshInstance3D", true, false):
		var d: float = (mi.global_position - cam.global_position).length()
		if (mi.visibility_range_end > 0.0 and d > mi.visibility_range_end) or d < mi.visibility_range_begin or mi.mesh == null:
			continue
		if mi.mesh is ArrayMesh:
			for si in mi.mesh.get_surface_count():
				meshes += mi.mesh.surface_get_array_index_len(si) / 3 if mi.mesh.surface_get_array_index_len(si) > 0 else mi.mesh.surface_get_array_len(si) / 3
	print("   single meshes in range: %dk" % (meshes / 1000))
	var keys := totals.keys()
	keys.sort_custom(func(a, b): return totals[a] > totals[b])
	for k in keys.slice(0, 14):
		print("   %-16s %dk" % [k, totals[k] / 1000])


# The nearest street to p that cars use: [point on it, its direction].
func _street(p: Vector3) -> Array:
	var best := [p, Vector3.FORWARD]
	var best_d := 1e9
	for e in city.graph.edges:
		if e.walk or e.br:
			continue
		var pts: PackedVector3Array = e.pts
		if absf(pts[0].x - p.x) + absf(pts[0].z - p.z) > 400.0:
			continue
		for i in pts.size() - 1:
			var q := Geometry3D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < best_d:
				best_d = d
				best = [q, (pts[i + 1] - pts[i]).normalized()]
	return best


func height_ok(x: float, z: float) -> float:
	return city.height_at(x, z)


func _run(id: String, only: Array) -> void:
	var t := Time.get_ticks_msec()
	city = RealCity.new()
	root.add_child(city)
	city.build({"id": id})
	print("%s built in %d ms" % [id, Time.get_ticks_msec() - t])
	city.details.budget_usec = 3000000
	sky = DaySky.new()
	sky.running = false
	sky.hour = hour
	city.add_child(sky)
	cam = Camera3D.new()
	cam.far = 6000
	cam.fov = 68
	city.add_child(cam)
	cam.make_current()
	var views: Dictionary = VIEWS.get(id, {}).duplicate()
	# and one of each landmark, seen from in front of it: "lm_<kind>"
	for lm in city.map.landmarks:
		var front := Vector3(0, 0, -1).rotated(Vector3.UP, lm.get("yaw", 0.0))
		var far: float = {"maqam": 150.0, "djamaa": 420.0, "aurassi": 150.0, "santa_cruz": 160.0, "emir_mosque": 150.0, "towers": 170.0, "sidi_mcid": 120.0, "sidi_rached": 160.0}.get(lm.kind, 60.0)
		var eye := Vector3(lm.x, 0, lm.z) + front * far
		if lm.kind in ["sidi_mcid", "sidi_rached"]:
			eye += Vector3(1, 0, 0).rotated(Vector3.UP, lm.get("yaw", 0.0)) * 60.0
		views["lm_" + lm.kind] = [eye.x, maxf(4.0, lm.y + 7.0 - height_ok(eye.x, eye.z)), eye.z, lm.x, lm.y + (60.0 if lm.kind == "djamaa" else 14.0), lm.z]
	# "at:x,z,heading[,pitch[,height]]": a view from anywhere, e.g. at:-420,310,90
	for name in only:
		if (name as String).begins_with("at:"):
			var n: PackedFloat64Array = (name as String).trim_prefix("at:").split_floats(",")
			var yaw := deg_to_rad(n[2])
			var eye_y: float = n[4] if n.size() > 4 else 1.7
			var to := Vector3(n[0] + sin(yaw) * 10.0, tan(deg_to_rad(n[3] if n.size() > 3 else 0.0)) * 10.0, n[1] - cos(yaw) * 10.0)
			views[name] = [n[0], eye_y, n[1], to.x, city.height_at(n[0], n[1]) + eye_y + to.y, to.z]
	for name in views:
		if not only.is_empty() and not only.has(name):
			continue
		var v: Array = views[name]
		if v[0] is String:
			var st := _street(city.places[v[0]])
			var dir: Vector3 = st[1] * float(v[2])
			dir.y = 0
			dir = dir.normalized()
			var p: Vector3 = st[0] + dir * float(v[1])
			p.y = city.height_at(p.x, p.z) + float(v[3])
			cam.position = p
			cam.look_at(p + dir * 10.0 + Vector3(0, tan(deg_to_rad(float(v[4]))) * 10.0, 0))
		else:
			cam.position = Vector3(v[0], city.height_at(v[0], v[2]) + float(v[1]), v[2])
			cam.look_at(Vector3(v[3], v[4], v[5]))
		sky.hour = hour
		sky.apply()
		await _shot(name)
	quit()
