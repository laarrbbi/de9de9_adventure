# Low-poly models built in code: cars (with Algerian plates), the minibus,
# the tram, and the people of the city. Each faces -Z.
class_name Models

const GLASS := Color("#24384a")
const TYRE := Color("#1c1f22")

# Car shapes: [width, body height, length, cabin height, cabin length, cabin offset]
const SHAPES := {
	"petite": [1.7, 0.75, 3.9, 0.65, 2.2, 0.15],
	"berline": [1.8, 0.75, 4.5, 0.62, 2.4, 0.1],
	"taxi": [1.8, 0.75, 4.5, 0.62, 2.4, 0.1],
	"suv": [1.95, 0.95, 4.6, 0.75, 2.8, 0.2],
	"sport": [1.9, 0.6, 4.4, 0.5, 1.9, 0.35],
	"minibus": [2.2, 1.2, 7.0, 1.2, 6.2, -0.1],
}


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return Kit.piece(parent, "box", Kit.at(pos, size), mat)


# A car: body, cabin with dark windows, four wheels (returned so they can
# spin), lights that come on at night, and a plate "12345 116 16".
static func car(kind: String, paint: Color, plate: String, rnd: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var s: Array = SHAPES.get(kind, SHAPES.berline)
	var w: float = s[0]
	var h: float = s[1]
	var l: float = s[2]
	var body := Kit.color(paint, 0.35, 0.3)
	var lift := 0.35
	_box(root, Vector3(w, h, l), Vector3(0, lift + h / 2, 0), body)
	if kind == "taxi":
		_box(root, Vector3(w + 0.02, 0.18, l * 0.9), Vector3(0, lift + h * 0.55, 0), Kit.color(Color("#2f3f47")))
		_box(root, Vector3(0.7, 0.22, 0.35), Vector3(0, lift + h + s[3] + 0.11, s[5]), Kit.glow(Color("#ffe9a0"), 2.0, Color("#fff4cc")))
	if kind == "minibus":
		_box(root, Vector3(w + 0.02, 0.3, l * 0.98), Vector3(0, lift + h * 0.5, 0), Kit.color(Color("#2bb3b0")))
	var cabin := _box(root, Vector3(w * 0.9, s[3], s[4]), Vector3(0, lift + h + s[3] / 2, s[5]), Kit.color(GLASS, 0.15, 0.4))
	cabin.name = "Cabin"
	_box(root, Vector3(w * 0.92, 0.08, s[4] * 0.92), Vector3(0, lift + h + s[3], s[5]), body)
	var wheels := []
	for x in [-1, 1]:
		for z in [-1, 1]:
			var wheel := Node3D.new()
			wheel.position = Vector3(x * (w / 2 - 0.05), 0.36, z * (l / 2 - 0.75))
			root.add_child(wheel)
			Kit.piece(wheel, "cyl", Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(0.72, 0.28, 0.72)), Vector3.ZERO), Kit.color(TYRE, 0.9))
			Kit.piece(wheel, "cyl", Transform3D(Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(0.36, 0.3, 0.36)), Vector3.ZERO), Kit.color(Color("#b8bcc0"), 0.3, 0.8))
			wheels.append(wheel)
	root.set_meta("wheels", wheels)
	for x in [-1, 1]:
		_box(root, Vector3(0.4, 0.16, 0.06), Vector3(x * (w / 2 - 0.3), lift + h * 0.65, -l / 2 - 0.02), Kit.glow(Color("#fff6d8"), 3.0, Color("#eef2f4")))
		_box(root, Vector3(0.36, 0.16, 0.06), Vector3(x * (w / 2 - 0.28), lift + h * 0.65, l / 2 + 0.02), Kit.glow(Color("#ff2030"), 2.0, Color("#a8202a")))
	_plate(root, plate, Vector3(0, lift + 0.28, l / 2 + 0.05), 0.0)
	_plate(root, plate, Vector3(0, lift + 0.28, -l / 2 - 0.05), PI)
	return root


static func _plate(root: Node3D, text: String, pos: Vector3, yaw: float) -> void:
	_box(root, Vector3(0.62, 0.15, 0.02), pos, Kit.color(Color("#f4f4f2"), 0.5))
	var l := Label3D.new()
	l.text = text
	l.font_size = 28
	l.pixel_size = 0.0045
	l.modulate = Color("#1c1f22")
	l.outline_size = 0
	l.position = pos + Vector3(0, 0, 0.012 if yaw == 0.0 else -0.012)
	l.rotation.y = yaw
	root.add_child(l)


# An Algerian plate: serial, type and year, wilaya.
static func plate(city_code: String, rnd: RandomNumberGenerator) -> String:
	return "%05d %d%02d %s" % [rnd.randi_range(10000, 99999), rnd.randi_range(1, 2), rnd.randi_range(5, 24), city_code]


# The tram: three white cars with a red band, as in Algiers and Oran.
static func tram() -> Node3D:
	var root := Node3D.new()
	var white := Kit.color(Color("#f2f2ee"), 0.4)
	for k in 3:
		var z := (k - 1) * 10.5
		_box(root, Vector3(2.6, 3.0, 10), Vector3(0, 1.9, z), white)
		_box(root, Vector3(2.62, 1.2, 9.4), Vector3(0, 2.3, z), Kit.glow(Color("#ffe8c0"), 1.0, GLASS))
		_box(root, Vector3(2.64, 0.35, 10.02), Vector3(0, 0.8, z), Kit.color(Color("#d21f34")))
	_box(root, Vector3(1.8, 0.1, 6), Vector3(0, 3.7, 0), Kit.color(Color("#7a7e82"), 0.3, 0.8))
	return root


# --- People ---------------------------------------------------------------
const SKIN := [Color("#e9c3a0"), Color("#d8a77f"), Color("#b98560"), Color("#8f5f40")]


# A person: legs and arms that swing (returned in meta "limbs"), dressed in
# one of the outfits seen on the streets.
static func person(rnd: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	var skin := Kit.color(SKIN[rnd.randi() % SKIN.size()], 0.8)
	var outfit := rnd.randi() % 6
	var top: Color
	var legs: Color
	var long_robe := false
	var head_cover := Color(0, 0, 0, 0)
	var cap := false
	match outfit:
		0:  # white tracksuit with dark stripes and a cap
			top = Color("#f2f2f0")
			legs = Color("#f2f2f0")
			cap = true
		1:  # maroon polo and white trousers
			top = Color("#7e2a3a")
			legs = Color("#f0efea")
		2:  # light blue tracksuit
			top = Color("#7fb6d8")
			legs = Color("#7fb6d8")
			cap = rnd.randf() < 0.5
		3:  # white djellaba
			top = Color("#f1ece0")
			legs = Color("#f1ece0")
			long_robe = true
		4:  # long dress and hijab
			top = [Color("#3d5a7a"), Color("#7a3d5a"), Color("#4f6b4f"), Color("#2f3438")][rnd.randi() % 4]
			legs = top
			long_robe = true
			head_cover = [Color("#e8d8c8"), Color("#c8a0a8"), Color("#a8c0d8"), Color("#f0f0ee")][rnd.randi() % 4]
		_:  # jacket and jeans
			top = [Color("#2f3438"), Color("#5a4a3a"), Color("#3a4f6a")][rnd.randi() % 3]
			legs = Color("#33465e")
	var limbs := []
	for s in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(s * 0.11, 0.9, 0)
		root.add_child(hip)
		Kit.piece(hip, "box", Kit.at(Vector3(0, -0.45, 0), Vector3(0.16, 0.9, 0.18)), Kit.color(legs, 0.9))
		Kit.piece(hip, "box", Kit.at(Vector3(0, -0.86, -0.05), Vector3(0.14, 0.1, 0.28)), Kit.color(Color("#f4f4f4") if outfit < 3 else Color("#2a2a2a"), 0.7))
		limbs.append(hip)
	if long_robe:
		Kit.piece(root, "cone", Kit.at(Vector3(0, 0.85, 0), Vector3(0.62, 1.4, 0.5)), Kit.color(top, 0.9))
	Kit.piece(root, "box", Kit.at(Vector3(0, 1.22, 0), Vector3(0.44, 0.62, 0.26)), Kit.color(top, 0.9))
	if outfit == 0:
		for s in [-1, 1]:
			Kit.piece(root, "box", Kit.at(Vector3(s * 0.23, 1.22, 0), Vector3(0.02, 0.62, 0.27)), Kit.color(Color("#2f3438")))
	for s in [-1, 1]:
		var shoulder := Node3D.new()
		shoulder.position = Vector3(s * 0.28, 1.48, 0)
		root.add_child(shoulder)
		Kit.piece(shoulder, "box", Kit.at(Vector3(0, -0.3, 0), Vector3(0.12, 0.6, 0.14)), Kit.color(top, 0.9))
		Kit.piece(shoulder, "sphere", Kit.at(Vector3(0, -0.62, 0), Vector3(0.11, 0.11, 0.11)), skin)
		limbs.append(shoulder)
	Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.72, 0), Vector3(0.28, 0.32, 0.28)), skin)
	if head_cover.a > 0:
		Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.74, 0.02), Vector3(0.33, 0.37, 0.33)), Kit.color(head_cover, 0.9))
		Kit.piece(root, "sphere", Kit.at(Vector3(0, 1.71, -0.06), Vector3(0.24, 0.27, 0.2)), skin)
	elif cap:
		Kit.piece(root, "dome", Kit.at(Vector3(0, 1.8, 0), Vector3(0.3, 0.26, 0.3)), Kit.color(Color("#f2f2f0"), 0.8))
		Kit.piece(root, "box", Kit.at(Vector3(0, 1.82, -0.17), Vector3(0.22, 0.03, 0.14)), Kit.color(Color("#f2f2f0"), 0.8))
	else:
		Kit.piece(root, "dome", Kit.at(Vector3(0, 1.78, 0.01), Vector3(0.29, 0.22, 0.29)), Kit.color(Color("#1f1a16"), 0.9))
	root.set_meta("limbs", limbs)
	return root


static func walk(model: Node3D, phase: float, amount: float) -> void:
	var limbs: Array = model.get_meta("limbs")
	var swing := sin(phase) * 0.6 * amount
	limbs[0].rotation.x = swing
	limbs[1].rotation.x = -swing
	limbs[2].rotation.x = -swing * 0.8
	limbs[3].rotation.x = swing * 0.8
