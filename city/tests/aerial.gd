# Builds each city and takes a few views of it, for checking how it looks.
#   xvfb-run godot --path city --resolution 1266x585 -s res://tests/aerial.gd -- /tmp/aerial [city] [hour]
extends SceneTree

var out := "/tmp/city-aerial"
var day_hour := 17.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	if args.size() > 2:
		day_hour = float(args[2])
	_run.call_deferred(args[1] if args.size() > 1 else "")


func _shot(name: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot %s: %d draw calls, %dk triangles, %d objects" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])


func _run(only: String) -> void:
	var views := {
		"alger": [["street", Vector3(-131, 1.8, -70), Vector3(-131, 6, 40)], ["corner", Vector3(-116, 2.2, -108), Vector3(-150, 9, -70)], ["bay", Vector3(-60, 90, -420), Vector3(40, 10, -60)], ["poste", Vector3(31, 8, -150), Vector3(31, 14, -70)], ["maqam", Vector3(150, 30, 180), Vector3(230, 70, 340)], ["front", Vector3(-70, 4, -200), Vector3(60, 6, -200)], ["djamaa", Vector3(280, 40, -330), Vector3(360, 80, -120)]],
		"oran": [["bay", Vector3(0, 70, -400), Vector3(0, 0, -60)], ["hotel", Vector3(-56, 6, -150), Vector3(-56, 14, -38)], ["front", Vector3(-20, 4, -197), Vector3(80, 3, -197)]],
		"constantine": [["gorge", Vector3(-60, 30, -160), Vector3(0, -20, 0)], ["bridge", Vector3(-40, 6, -90), Vector3(0, 10, -57)]],
		"bejaia": [["bay", Vector3(150, 70, -450), Vector3(-60, 30, -60)], ["street", Vector3(-40, 3, -186), Vector3(120, 8, -186)]],
	}
	for id in views:
		if only != "" and id != only:
			continue
		var city := CityBuilder.new()
		root.add_child(city)
		var t := Time.get_ticks_msec()
		city.build(Cities.get_city(id))
		print("%s built in %d ms" % [id, Time.get_ticks_msec() - t])
		var sky := DaySky.new()
		sky.running = false
		sky.hour = day_hour
		city.add_child(sky)
		var cam := Camera3D.new()
		cam.far = 3000
		city.add_child(cam)
		for v in views[id]:
			cam.position = v[1]
			cam.look_at(v[2])
			sky.hour = day_hour
			sky.apply()
			await _shot("%s_%s" % [id, v[0]])
		sky.hour = 21.5
		sky.apply()
		cam.position = views[id][0][1]
		cam.look_at(views[id][0][2])
		await _shot("%s_night" % id)
		city.queue_free()
		await process_frame
	quit()
