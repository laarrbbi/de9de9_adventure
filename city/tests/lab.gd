# A quick look at single pieces (Nemla, a palm, a facade) for checking how
# they look. Run with xvfb: godot --path city -s res://tests/lab.gd -- /tmp/lab
extends SceneTree

var out := "/tmp/city-lab"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sky := DaySky.new()
	sky.running = false
	sky.hour = 16.5
	world.add_child(sky)
	Kit.box(world, Vector3(200, 0.2, 200), Vector3(0, -0.1, 0), Kit.ground("plaza", 6))
	var batch := Batch.new()
	for i in 3:
		Kit.palm(batch, Vector3(-6 + i * 6, 0, 8), 8.0 + i, i)
		Kit.lamp(batch, Vector3(-3 + i * 6, 0, 6), 0.0)
	Kit.railing(batch, Vector3(-12, 0, 4), Vector3(12, 0, 4))
	batch.build(world)
	Kit.box(world, Vector3(18, 3.2, 10), Vector3(-4, 1.6, 22), Kit.wall("shops_light", Vector3(12, 3.2, 12)))
	Kit.box(world, Vector3(18, 16, 10), Vector3(-4, 3.2 + 8, 22), Kit.facade("alger"))
	Kit.box(world, Vector3(14, 19.2, 10), Vector3(14, 9.6, 22), Kit.facade("oran"))
	var nemla := NemlaModel.new()
	world.add_child(nemla)
	nemla.rotation.y = PI
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0.9, 1.9, 2.4)
	cam.look_at(Vector3(0, 1.5, 0))
	await _shot("nemla_front")
	cam.position = Vector3(0, 6, -16)
	cam.look_at(Vector3(0, 4, 14))
	await _shot("street")
	sky.hour = 21.5
	sky.apply()
	await _shot("street_night")
	nemla.rotation.y = 0
	cam.position = Vector3(0, 3, 5.5)
	cam.look_at(Vector3(0, 1.6, 0))
	for i in 20:
		nemla.animate(5.0, 0.05)
	await _shot("nemla_back_walk")
	quit()
