# Builds each landmark alone on a flat plaza and looks at it by day, at
# sunset and at night from a person's height, with one closer view; prints
# how many triangles and draw calls it is made of.
#   xvfb-run -a -s "-screen 0 1800x900x24" godot --path city --resolution 1266x585 \
#       -s res://tests/monuments.gd -- /tmp/monuments [kind[,kind...]] [day,sunset,night,detail,detailnight]
extends SceneTree


# A stand-in for the city: what a landmark may use of its builder (batch,
# rnd, groups, height_at, add_child), on flat ground, or on one hill.
class Stage extends CityBuilder:
	func height_at(x: float, z: float) -> float:
		return super.height_at(x, z) if not hills.is_empty() else 0.0


# For each kind: lm (its parameters), yaw (how it is turned; PI / 2 turns its
# front to the west, into the afternoon and evening sun), eye and look (the
# view, in the landmark's own space: its front is towards -z), detail (a
# closer view), ground (plaza, sea, coast, hill, gorge, none).
const VIEWS := {
	"grande_poste": {"eye": Vector3(-17, 1.7, -47), "look": Vector3(0, 13, -8), "detail": [Vector3(9, 1.7, -27), Vector3(-2, 11, -12)]},
	"maqam": {"eye": Vector3(-42, 1.7, -104), "look": Vector3(0, 46, 0), "detail": [Vector3(-16, 7.7, -42), Vector3(0, 30, 0)]},
	"djamaa": {"eye": Vector3(-95, 1.7, -235), "look": Vector3(0, 112, -40), "fov": 75.0, "detail": [Vector3(-34, 1.7, 6), Vector3(4, 16, -70)], "yaw": -PI / 2, "hours": [10.0, 18.0, 21.5]},
	"aurassi": {"eye": Vector3(-3.5, 1.7, -112), "look": Vector3(0, 15, 0), "detail": [Vector3(30, 1.7, -50), Vector3(0, 12, -12)], "yaw": -PI / 2, "hours": [10.0, 18.0, 21.5]},
	"notre_dame": {"eye": Vector3(-25, 1.7, -50), "look": Vector3(0, 16, 2), "detail": [Vector3(16, 1.7, -34), Vector3(0, 10, -14)]},
	"station": {"eye": Vector3(-13, 1.7, -36), "look": Vector3(0, 7, 0), "detail": [Vector3(8, 1.7, -17), Vector3(-2, 6, -6)]},
	"port": {"eye": Vector3(-62, 1.7, 36), "look": Vector3(0, 16, -34), "detail": [Vector3(-14, 1.7, -16), Vector3(4, 22, -44)], "ground": "coast", "shore": -66.0, "yaw": 0.0, "hours": [16.0, 18.0, 21.5]},
	"minaret": {"eye": Vector3(-13, 1.7, -34), "look": Vector3(2, 12, -2), "detail": [Vector3(4, 1.7, -22), Vector3(9, 14, -9)]},
	"casbah_alley": {"eye": Vector3(0.4, 1.7, 3.0), "look": Vector3(0, -6.5, -30), "detail": [Vector3(-0.6, -5.9, -30), Vector3(0.4, -11.6, -52)], "ground": "coast", "shore": -84.0, "yaw": 0.0, "y": 18.0, "hours": [11.0, 18.0, 21.5]},
	"hotel_de_ville": {"eye": Vector3(-19, 1.7, -46), "look": Vector3(0, 11, -6), "detail": [Vector3(13, 1.7, -27), Vector3(8, 3, -19)]},
	"opera": {"eye": Vector3(-13, 1.7, -39), "look": Vector3(0, 15, -8), "detail": [Vector3(8, 1.7, -24), Vector3(-2, 12, -12)]},
	"santa_cruz": {"eye": Vector3(40, 2, -70), "look": Vector3(-6, 16, 10), "detail": [Vector3(13, 1.7, -30), Vector3(-1, 12, -2)], "ground": "hill", "yaw": 0.0, "focus": "chapel", "hours": [11.0, 18.0, 21.5]},
	"towers": {"eye": Vector3(-46, 1.7, -104), "look": Vector3(0, 40, 0), "detail": [Vector3(-10, 1.7, -40), Vector3(0, 30, 0)]},
	"column": {"eye": Vector3(-10, 1.7, -30), "look": Vector3(0, 9, 0), "detail": [Vector3(4, 1.7, -11), Vector3(0, 12, 0)]},
	"record_shop": {"eye": Vector3(-2.0, 1.7, -12.5), "look": Vector3(0, 3.6, 0), "detail": [Vector3(5.5, 1.7, -6.5), Vector3(1.5, 2.6, 2.0)], "yaw": PI * 0.75, "y": 0.15},
	"sidi_mcid": {"eye": Vector3(-68, 1.7, -46), "look": Vector3(0, 8, 0), "detail": [Vector3(-52, 1.7, -1.5), Vector3(0, 9, 0)], "ground": "gorge", "yaw": 0.0, "hours": [16.0, 18.0, 21.5]},
	"sidi_rached": {"eye": Vector3(-13, -84.0, -104), "look": Vector3(2, -34, 0), "fov": 80.0, "detail": [Vector3(-27, 1.7, -42), Vector3(4, -14, 0)], "ground": "gorge", "yaw": 0.0, "hours": [16.0, 18.0, 21.5]},
	"emir_mosque": {"eye": Vector3(-44, 1.7, -108), "look": Vector3(0, 44, 0), "detail": [Vector3(20, 1.7, -50), Vector3(0, 14, -14)]},
	"monument": {"eye": Vector3(-10, 1.7, -31), "look": Vector3(0, 13, 0), "detail": [Vector3(6, 1.7, -17), Vector3(0, 16, 0)]},
	"lighthouse": {"eye": Vector3(-90, 3, -150), "look": Vector3(0, 28, 0), "detail": [Vector3(-22, 34, -36), Vector3(0, 42, 0)], "ground": "sea", "yaw": 0.0, "hours": [16.0, 18.0, 21.5]},
	"gate": {"eye": Vector3(-9, 1.7, -27), "look": Vector3(0, 6.5, 0), "detail": [Vector3(3, 1.7, -11), Vector3(0, 7, 0)]},
	"beach": {"eye": Vector3(-24, -0.6, -26), "look": Vector3(8, 0.5, -4), "detail": [Vector3(-36, 1.7, 8), Vector3(10, -1, -16)], "ground": "coast", "yaw": 0.0, "hours": [16.0, 18.0, 21.5]},
	"flags": {"eye": Vector3(-5, 1.7, -16), "look": Vector3(0, 4.5, 0), "detail": [Vector3(3, 1.7, -7), Vector3(-3, 5, 2)]},
}

var out := "/tmp/monuments"
var only := []
var shots := ["day", "sunset", "night", "detail"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out = args[0]
	if args.size() > 1 and args[1] != "":
		only = Array(args[1].split(","))
	if args.size() > 2:
		shots = Array(args[2].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot %s: %d draw calls, %dk triangles in the frame" % [name,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


# Triangles and draw calls of everything under `node`.
func _count(node: Node, total: Array) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		total[0] += mesh.get_faces().size() / 3
		total[1] += mesh.get_surface_count()
	elif node is MultiMeshInstance3D:
		var mm: MultiMesh = (node as MultiMeshInstance3D).multimesh
		total[0] += mm.mesh.get_faces().size() / 3 * mm.instance_count
		total[1] += mm.mesh.get_surface_count()
	elif node is Label3D:
		total[1] += 1
	elif node is Light3D:
		total[2] += 1
	for c in node.get_children():
		_count(c, total)


func _ground(stage: Stage, kind: String, shore := 0.0) -> void:
	match kind:
		"sea", "coast":
			var sea := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(5000, 5000)
			sea.mesh = plane
			sea.material_override = Kit.water()
			sea.position = Vector3(0, -2.6, 0)
			stage.add_child(sea)
			if kind == "coast":
				Kit.box(stage, Vector3(900, 4, 600), Vector3(0, -2.02, 300 + shore), Kit.ground("plaza", 6))
		"hill":
			var hill := {"at": [0.0, 0.0], "radius": 330.0, "height": 190.0, "ground": "rock", "trees": 40, "rough": 14.0}
			stage.hills = [hill]
			stage._hill(hill)
			var sea := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(5000, 5000)
			sea.mesh = plane
			sea.material_override = Kit.water()
			sea.position = Vector3(0, -2.6, 0)
			stage.add_child(sea)
		"gorge":
			var rock := Kit.ground("rock", 10)
			for s in [-1, 1]:
				Kit.box(stage, Vector3(300, 90, 600), Vector3(s * 173, -45, 0), rock)
				Kit.box(stage, Vector3(300, 0.2, 600), Vector3(s * 173, -0.02, 0), Kit.ground("concrete", 6), false)
			var river := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(46, 600)
			river.mesh = plane
			river.material_override = Kit.water(true)
			river.position = Vector3(0, -86, 0)
			stage.add_child(river)
		"none":
			pass
		_:
			Kit.box(stage, Vector3(900, 0.2, 900), Vector3(0, -0.1, 0), Kit.ground("plaza", 6))


func _run() -> void:
	for kind in VIEWS:
		if not only.is_empty() and not kind in only:
			continue
		var v: Dictionary = VIEWS[kind]
		var stage := Stage.new()
		root.add_child(stage)
		stage.rnd.seed = 7
		_ground(stage, v.get("ground", "plaza"), v.get("shore", 0.0))
		var before := stage.get_child_count()
		var lm := {"kind": kind, "at": [0.0, 0.0], "yaw": v.get("yaw", PI / 2), "y": v.get("y", 0.0)}
		if v.get("ground", "plaza") == "hill":
			lm.erase("y")
		lm.merge(v.get("lm", {}))
		var t := Time.get_ticks_msec()
		if kind == "flags":
			_flags(stage, lm)
		else:
			if kind == "record_shop":
				# the corner of a building for the shop to stand on
				var near := Batch.new()
				var c := Vector2(0, 0)
				var dir := Vector2(sin(lm.yaw), cos(lm.yaw))
				Facades.building(stage.batch, near, stage, Rect2(c + dir * 12.0 * sqrt(2.0) - Vector2(12, 12), Vector2(24, 24)), 5, "oran", 3, [true, true, true, true], 0.15)
				near.build(stage)
			Landmarks.build(stage, lm)
		var node: Node3D = stage.get_node(NodePath(String(kind).capitalize().replace(" ", ""))) if kind != "flags" else stage.get_child(stage.get_child_count() - 1)
		stage.batch.build(stage)
		var total := [0, 0, 0]
		for i in range(before, stage.get_child_count()):
			_count(stage.get_child(i), total)
		print("%s: built in %d ms; %d triangles, %d draw calls, %d lights" % [kind, Time.get_ticks_msec() - t, total[0], total[1], total[2]])
		var sky := DaySky.new()
		sky.running = false
		stage.add_child(sky)
		var cam := Camera3D.new()
		cam.far = 4000
		cam.fov = v.get("fov", 70.0)
		stage.add_child(cam)
		var hours: Array = v.get("hours", [15.0, 18.0, 21.5])
		var x := node.transform
		if v.has("focus"):
			x = x * Transform3D(Basis.IDENTITY, node.get_meta(v.focus))
		var names := ["day", "sunset", "night"]
		for i in 3:
			if names[i] in shots:
				sky.hour = hours[i]
				sky.apply()
				cam.position = _above(stage, x * (v.eye as Vector3))
				cam.look_at(x * (v.look as Vector3))
				await _shot("%s_%s" % [kind, names[i]])
		var detail: Array = v.detail
		for part in [["detail", hours[0]], ["detailnight", hours[2]]]:
			if part[0] in shots:
				sky.hour = part[1]
				sky.apply()
				cam.position = _above(stage, x * (detail[0] as Vector3))
				cam.look_at(x * (detail[1] as Vector3))
				await _shot("%s_%s" % [kind, part[0]])
		stage.queue_free()
		await process_frame
		await process_frame
	quit()


# On a hill, keeps the eye above the ground.
func _above(stage: Stage, p: Vector3) -> Vector3:
	if not stage.hills.is_empty():
		p.y = maxf(p.y, stage.height_at(p.x, p.z) + 1.7)
	return p


# The flag on its pole, hanging from a facade, and the garlands.
func _flags(stage: Stage, lm: Dictionary) -> void:
	var n := Node3D.new()
	n.rotation.y = lm.yaw
	stage.add_child(n)
	Kit.box(n, Vector3(16, 9, 6), Vector3(0, 4.5, 6), Kit.stone(Color("#f0e2c4")))
	Landmarks.flag(n, Vector3(-5, 0, -1), 8.0)
	Landmarks.flag(n, Vector3(3, 5.5, 3), 2.6, 0.0, true)
	Landmarks.flag(stage.batch, n.transform * Vector3(6.5, 0, -2), 6.0, lm.yaw)
	Landmarks.garland(stage.batch, n.transform * Vector3(-8, 6.5, 3), n.transform * Vector3(8, 6.5, 3))
	Landmarks.garland(stage.batch, n.transform * Vector3(-5, 7.6, -1), n.transform * Vector3(6.5, 5.8, -2))
	Kit.palm(stage.batch, n.transform * Vector3(0, 0, -3), 9.0, 3)
	Mason.trunk_lights(stage.batch, n.transform * Vector3(0, 0, -3), 5.5)
