# The landmarks of Algiers, Oran, Constantine and Béjaïa, built from simple
# shapes so they keep their outline and run on phones. Each takes the
# builder and its line in cities.gd: { kind, at: [x, z], yaw, ... }. A
# landmark faces -Z before its yaw is applied. Monuments light up at night,
# several in green, white and red as Algiers does.
class_name Landmarks

const WHITE := Color("#f3efe6")
const IVORY := Color("#ece4d2")
const STONE := Color("#c9b08a")
const CONCRETE := Color("#ddd5c4")
const GREEN := Color("#1f9d55")
const RED := Color("#d21f34")


static func build(b: CityBuilder, lm: Dictionary) -> void:
	var n := Node3D.new()
	n.name = lm.kind.capitalize().replace(" ", "")
	var y: float = lm.get("y", b.height_at(lm.at[0], lm.at[1]))
	n.position = Vector3(lm.at[0], y, lm.at[1])
	n.rotation.y = lm.get("yaw", 0.0)
	b.add_child(n)
	var f := Callable(Landmarks, lm.kind)
	f.call(b, n, lm)


static func _piece(n: Node3D, kind: String, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := Kit.piece(n, kind, Transform3D(Basis.from_euler(rot).scaled(size), pos), mat)
	return mi


static func _dome(n: Node3D, pos: Vector3, d: float, h: float, mat: Material, lantern := true) -> void:
	_piece(n, "dome", pos, Vector3(d, h * 2.0, d), mat)
	if lantern:
		_piece(n, "cyl", pos + Vector3(0, h + 0.8, 0), Vector3(d * 0.18, 1.6, d * 0.18), mat)
		_piece(n, "sphere", pos + Vector3(0, h + 1.9, 0), Vector3(d * 0.12, d * 0.12, d * 0.12), Kit.color(Color("#d8b25a"), 0.4, 0.6))


static func _label(n: Node3D, text: String, pos: Vector3, size := 220, color := Color.WHITE) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UI.font("display")
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.rotation.y = PI
	n.add_child(l)


# --- Algiers ----------------------------------------------------------------
# The Grande Poste: a neo-Moorish front of three great arches, two domed
# corner towers and a central dome. At night: red along the top, green
# on the towers.
static func grande_poste(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var white := Kit.stone(WHITE)
	Kit.box(n, Vector3(44, 22, 28), Vector3(0, 11, 0), white)
	var front := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(44, 22)
	front.mesh = q
	front.material_override = Kit.picture("grande_poste", true)
	front.position = Vector3(0, 11, -14.05)
	front.rotation.y = PI
	n.add_child(front)
	for s in [-1, 1]:
		Kit.box(n, Vector3(8, 30, 8), Vector3(s * 23, 15, -10), white)
		Kit.box(n, Vector3(7.6, 25, 0.3), Vector3(s * 23, 14, -14.1), Kit.glow(GREEN, 2.5, WHITE), false)
		_dome(n, Vector3(s * 23, 30, -10), 8.4, 6.0, white)
	Kit.box(n, Vector3(36, 1.4, 1.0), Vector3(0, 22.6, -13.6), Kit.glow(RED, 3.0, WHITE), false)
	_piece(n, "cyl", Vector3(0, 23.5, 2), Vector3(12, 3, 12), white)
	_dome(n, Vector3(0, 25, 2), 12, 7.0, white)
	Kit.box(n, Vector3(32, 0.6, 5), Vector3(0, 0.3, -16.5), Kit.stone(Color("#e2dccf")))


# Maqam Echahid: three concrete palm leaves rising to 92 m, held by a
# ring, on the hill above the city. Lit green, with red tops, at night.
static func maqam(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var concrete := Kit.stone(CONCRETE)
	Kit.box(n, Vector3(60, 6, 60), Vector3(0, 3, 0), concrete)
	Kit.box(n, Vector3(24, 3, 10), Vector3(0, 1.5, -29), concrete)
	var low := Kit.glow(GREEN, 2.2, CONCRETE)
	var high := Kit.glow(RED, 3.0, CONCRETE)
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2
		for part in [[0.0, 0.8, low], [0.8, 1.0, high]]:
			var mi := MeshInstance3D.new()
			mi.mesh = _leaf(part[0], part[1])
			mi.material_override = part[2]
			mi.position = Vector3(0, 6, 0)
			mi.rotation.y = a
			n.add_child(mi)
		Kit.add_collision(n, Vector3(7, 24, 7), Vector3(cos(a) * 18, 18, -sin(a) * 18))
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 5.2
	t.outer_radius = 7.0
	ring.mesh = t
	ring.material_override = concrete
	ring.position = Vector3(0, 66, 0)
	n.add_child(ring)
	b.groups.append(n.position + Vector3(10, 6, -22))


# One leaf of the Maqam, between heights t0 and t1 (0 to 1 of 92 m): a
# slab that leans in towards the middle and thins as it rises.
static func _leaf(t0: float, t1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	var rings := []
	for i in steps + 1:
		var t := lerpf(t0, t1, float(i) / steps)
		var y := 92.0 * t
		var r := 22.0 * pow(1.0 - t, 1.15) + 4.5 * t
		var w := 8.0 * (1.0 - t) + 2.0
		var d := 3.6 * (1.0 - t) + 1.2
		rings.append([Vector3(r - d / 2, y, -w / 2), Vector3(r + d / 2, y, -w / 2), Vector3(r + d / 2, y, w / 2), Vector3(r - d / 2, y, w / 2)])
	for i in steps:
		var a: Array = rings[i]
		var c: Array = rings[i + 1]
		for k in 4:
			var k2 := (k + 1) % 4
			for v in [a[k], c[k], c[k2], a[k], c[k2], a[k2]]:
				st.add_vertex(v)
	var top: Array = rings[steps]
	for v in [top[0], top[1], top[2], top[0], top[2], top[3]]:
		st.add_vertex(v)
	st.generate_normals()
	return st.commit()


# Djamaa El Djazair: a courtyard of white arcades, the prayer hall with
# its dome, and the minaret, the tallest in the world.
static func djamaa(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var white := Kit.stone(WHITE)
	var ivory := Kit.stone(IVORY)
	Kit.box(n, Vector3(170, 0.1, 160), Vector3(0, -0.02, 0), Kit.ground("plaza", 8), false)
	var arcades := Kit.wall("arcades", Vector3(12, 10, 12))
	Kit.box(n, Vector3(110, 10, 5), Vector3(0, 5, -50), arcades)
	for s in [-1, 1]:
		Kit.box(n, Vector3(5, 10, 70), Vector3(s * 55, 5, -12), arcades)
	Kit.box(n, Vector3(110, 24, 50), Vector3(0, 12, 48), white)
	Kit.box(n, Vector3(100, 10, 1.0), Vector3(0, 5, 22.6), arcades, false)
	_piece(n, "cyl", Vector3(0, 27, 48), Vector3(38, 6, 38), white)
	_dome(n, Vector3(0, 30, 48), 38, 18.0, Kit.stone(Color("#e8ece9")))
	# the minaret
	var mx := 72.0
	var mz := -36.0
	Kit.box(n, Vector3(26, 150, 26), Vector3(mx, 75, mz), ivory)
	for s in [-1, 1]:
		for axis in [0, 1]:
			var off := Vector3(s * 13.1, 0, 0) if axis == 0 else Vector3(0, 0, s * 13.1)
			var size := Vector3(0.3, 130, 6) if axis == 0 else Vector3(6, 130, 0.3)
			Kit.box(n, size, Vector3(mx, 80, mz) + off, Kit.glow(Color("#ffe2a8"), 1.8, Color("#5f8f84")), false)
	Kit.box(n, Vector3(22, 60, 22), Vector3(mx, 180, mz), ivory, false)
	Kit.box(n, Vector3(17, 22, 17), Vector3(mx, 221, mz), Kit.glow(Color("#9fe0c8"), 2.0, Color("#cfe3dc")), false)
	_piece(n, "cyl", Vector3(mx, 238, mz), Vector3(3, 12, 3), ivory)
	_piece(n, "sphere", Vector3(mx, 245, mz), Vector3(3, 3, 3), Kit.color(Color("#d8b25a"), 0.3, 0.7))
	for k in 6:
		var a := TAU * k / 6.0
		Kit.palm(b.batch, n.position + Vector3(cos(a) * 30, 0, sin(a) * 18 - 20).rotated(Vector3.UP, n.rotation.y), 9, k)
	b.groups.append(n.position + Vector3(0, 0, -20).rotated(Vector3.UP, n.rotation.y))


# El Aurassi: the long white hotel on the hill.
static func aurassi(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	Kit.box(n, Vector3(150, 34, 24), Vector3(0, 17, 0), Kit.wall("facade_hotel", Vector3(6, 6.4, 6)))
	Kit.box(n, Vector3(154, 2, 28), Vector3(0, 35, 0), Kit.stone(WHITE))
	Kit.box(n, Vector3(40, 8, 20), Vector3(0, 4, -20), Kit.stone(WHITE))
	for k in 8:
		Kit.palm(b.batch, n.position + Vector3(-70 + k * 20, 0, -34).rotated(Vector3.UP, n.rotation.y), 10, k + 20)


# Notre-Dame d'Afrique, on the hill above Bab El Oued.
static func notre_dame(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var stone := Kit.stone(Color("#dcc8a6"))
	var dome := Kit.color(Color("#9aa7aa"), 0.6)
	Kit.box(n, Vector3(26, 18, 48), Vector3(0, 9, 0), stone)
	for k in 6:
		Kit.box(n, Vector3(26.2, 0.8, 48.2), Vector3(0, 3 + k * 2.6, 0), Kit.stone(Color("#b89a6e")), false)
	_piece(n, "cyl", Vector3(0, 21, 4), Vector3(16, 6, 16), stone)
	_dome(n, Vector3(0, 24, 4), 16, 10.0, dome)
	Kit.box(n, Vector3(10, 34, 10), Vector3(0, 17, -26), stone)
	_dome(n, Vector3(0, 34, -26), 10, 6.0, dome)


# The port: cranes and containers.
static func port(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var colors := [Color("#c8343c"), Color("#2f6fb0"), Color("#e0a030"), Color("#3a8a5a"), Color("#e8e4da")]
	var rnd := b.rnd
	for i in 6:
		for j in 3:
			var h := rnd.randi_range(1, 3)
			for k in h:
				var p := n.position + Vector3(-40 + i * 13, 1.3 + k * 2.6, -10 + j * 7).rotated(Vector3.UP, n.rotation.y)
				b.batch.add("container%d" % (int(rnd.randi()) % colors.size()), Kit.mesh("box"), Kit.color(colors[(i + j + k) % colors.size()], 0.7), Kit.at(p, Vector3(12, 2.6, 2.6), n.rotation.y))
		Kit.add_collision(n, Vector3(13, 8, 22), Vector3(-40 + i * 13, 4, 4))
	var steel := Kit.color(Color("#d6403a"), 0.5, 0.4)
	for c in 3:
		var x := -20.0 + c * 28
		for s in [-1, 1]:
			Kit.box(n, Vector3(1.2, 26, 1.2), Vector3(x + s * 5, 13, 28), steel, false)
			Kit.box(n, Vector3(1.2, 26, 1.2), Vector3(x + s * 5, 13, 38), steel, false)
		Kit.box(n, Vector3(12, 3, 12), Vector3(x, 27, 33), Kit.stone(Color("#f2f0ea")), false)
		Kit.box(n, Vector3(2, 2, 44), Vector3(x, 28, 18), steel, false)


# A station for the train between cities.
static func station(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var white := Kit.stone(WHITE)
	Kit.box(n, Vector3(44, 10, 16), Vector3(0, 5, 0), Kit.wall("arcades", Vector3(12, 10, 12)))
	Kit.box(n, Vector3(46, 1.2, 18), Vector3(0, 10.6, 0), white)
	Kit.box(n, Vector3(8, 22, 8), Vector3(-26, 11, 0), white)
	_piece(n, "cyl", Vector3(-26, 18, -4.1), Vector3(5, 0.3, 5), Kit.glow(Color("#fff1c8"), 1.5, Color("#fbf8ef")), Vector3(PI / 2, 0, 0))
	_label(n, lm.get("label", "GARE"), Vector3(0, 12.8, -9.2), 300, Color("#16736c"))


# Algiers's waterfront: a row of white buildings over tall arcades.
static func front_row(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	# built in the city's own frame (the row is not turned): arcaded
	# buildings side by side, each with its own height
	var length: float = lm.length
	var lot := 30.0
	var k := 0
	while k * lot < length:
		var near := Batch.new()
		var w := minf(lot, length - k * lot)
		var x0: float = lm.at[0] - length / 2 + k * lot
		var street := [false, true, k == int(ceil(length / lot)) - 1, k == 0]
		b._buildings += 2
		Facades.arcade_building(b.batch, near, b, Rect2(x0, lm.at[1] - 8.0, w, 16.0), b.rnd.randi_range(6, 8), lm.get("style", "alger"), b._buildings, street)
		near.build(b, CityBuilder.NEAR)
		k += 1


# A small mosque with a square minaret, in a neighbourhood.
static func minaret(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var white := Kit.stone(WHITE)
	Kit.box(n, Vector3(22, 9, 22), Vector3(0, 4.5, 0), white)
	_dome(n, Vector3(0, 9, 0), 12, 6, Kit.stone(Color("#3a8a6a")))
	Kit.box(n, Vector3(5, 30, 5), Vector3(9, 15, -9), white)
	Kit.box(n, Vector3(6, 1, 6), Vector3(9, 26, -9), Kit.glow(GREEN, 2.0, WHITE), false)
	_dome(n, Vector3(9, 30, -9), 5, 2.5, Kit.stone(Color("#3a8a6a")))


# --- Oran ---------------------------------------------------------------------
# The Hôtel de Ville: an ornate cream palace with two domed towers, wide
# stairs and two bronze lions.
static func hotel_de_ville(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var cream := Kit.wall("facade_oran", Vector3(6, 6.4, 6), Color("#fff6e6"))
	var trim := Kit.stone(Color("#efe2c4"))
	Kit.box(n, Vector3(52, 20, 26), Vector3(0, 10, 0), cream)
	Kit.box(n, Vector3(54, 1.6, 28), Vector3(0, 20.8, 0), trim)
	for s in [-1, 1]:
		Kit.box(n, Vector3(9, 28, 9), Vector3(s * 26, 14, -9), cream)
		Kit.box(n, Vector3(10, 1.5, 10), Vector3(s * 26, 28.5, -9), trim)
		_piece(n, "cyl", Vector3(s * 26, 30.5, -9), Vector3(8, 3, 8), trim)
		_dome(n, Vector3(s * 26, 32, -9), 8.4, 7.5, Kit.stone(Color("#d7c39a")))
		Kit.box(n, Vector3(2.4, 2.4, 4), Vector3(s * 9, 2.6, -21), Kit.color(Color("#7a5a32"), 0.4, 0.6))
		Kit.box(n, Vector3(3, 1.4, 5), Vector3(s * 9, 0.7, -21), trim)
	Kit.box(n, Vector3(18, 16, 3), Vector3(0, 8, -14), trim)
	Kit.box(n, Vector3(24, 0.6, 8), Vector3(0, 0.3, -18), trim)
	Kit.box(n, Vector3(20, 0.6, 6), Vector3(0, 0.9, -17), trim)
	Kit.box(n, Vector3(50, 1.2, 0.8), Vector3(0, 21.5, -13.6), Kit.glow(RED, 2.5, Color("#efe2c4")), false)


# Santa Cruz: the fort and the chapel with its statue, on Murdjadjo above
# the bay.
static func santa_cruz(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var stone := Kit.stone(STONE)
	for w in [[Vector3(60, 9, 3), Vector3(0, 4.5, -20)], [Vector3(60, 9, 3), Vector3(0, 4.5, 20)], [Vector3(3, 9, 40), Vector3(-30, 4.5, 0)], [Vector3(3, 9, 40), Vector3(30, 4.5, 0)]]:
		Kit.box(n, w[0], w[1], stone)
	Kit.box(n, Vector3(10, 12, 18), Vector3(-40, 6, 0), Kit.stone(Color("#e9dfc9")))
	Kit.box(n, Vector3(5, 22, 5), Vector3(-40, 11, -10), Kit.stone(Color("#e9dfc9")))
	_piece(n, "cyl", Vector3(-40, 24, -10), Vector3(1.4, 4, 1.4), Kit.glow(Color("#fff3d0"), 2.5, Color.WHITE))
	_piece(n, "sphere", Vector3(-40, 26.6, -10), Vector3(1.4, 1.4, 1.4), Kit.glow(Color("#fff3d0"), 2.5, Color.WHITE))


# Oran's glass towers by the sea.
static func towers(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var glass := Kit.wall("facade_glass", Vector3(6, 6.4, 6))
	var heights: Array = lm.get("heights", [86, 72, 64])
	for k in heights.size():
		var h: float = heights[k]
		var p := Vector3(k * 34 - (heights.size() - 1) * 17, h / 2, (k % 2) * 16)
		Kit.box(n, Vector3(20, h, 20), p, glass)
		Kit.box(n, Vector3(14, 6, 14), p + Vector3(0, h / 2 + 3, 0), Kit.color(Color("#e8eef2"), 0.4, 0.3))
		Kit.box(n, Vector3(1, 3, 1), p + Vector3(0, h / 2 + 7.5, 0), Kit.glow(RED, 3.0), false)


# Place du 1er Novembre: the column with its statue, and a fountain.
static func column(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var stone := Kit.stone(Color("#e7dcc4"))
	Kit.box(n, Vector3(6, 4, 6), Vector3(0, 2, 0), stone)
	_piece(n, "cyl", Vector3(0, 13, 0), Vector3(2.2, 18, 2.2), stone)
	_piece(n, "sphere", Vector3(0, 23.2, 0), Vector3(2.4, 3.4, 2.4), Kit.color(Color("#c9a24a"), 0.3, 0.8))
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		Kit.palm(b.batch, n.position + Vector3(cos(a) * 16, 0, sin(a) * 16), 10, k + 40)


# --- Constantine ------------------------------------------------------------
# The Sidi M'Cid suspension bridge over the gorge: a road deck hung from
# cables between two pairs of stone towers.
static func sidi_mcid(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var span: float = b.gorge.width + 24
	_deck(b, n, span)
	var stone := Kit.stone(STONE)
	var cable := Kit.color(Color("#3a3f44"), 0.4, 0.7)
	var ends := [-span / 2 - 2, span / 2 + 2]
	for x in ends:
		for s in [-1, 1]:
			Kit.box(n, Vector3(3, 26, 3), Vector3(x, 13, s * 6), stone)
		Kit.box(n, Vector3(3, 3, 15), Vector3(x, 26, 0), stone)
	for s in [-1, 1]:
		var segs := 16
		for k in segs:
			var t0 := float(k) / segs
			var t1 := float(k + 1) / segs
			var p0 := Vector3(lerpf(ends[0], ends[1], t0), 25 - 18 * sin(PI * t0), s * 6)
			var p1 := Vector3(lerpf(ends[0], ends[1], t1), 25 - 18 * sin(PI * t1), s * 6)
			var mid := (p0 + p1) / 2
			Kit.piece(n, "cyl", Transform3D(_along(p0, p1, 0.35), mid), cable)
			if k > 0:
				var hang := 25 - 18 * sin(PI * t0)
				Kit.piece(n, "cyl", Kit.at(Vector3(p0.x, (hang + 1.0) / 2, s * 6), Vector3(0.12, hang - 1.0, 0.12)), cable)
	b.groups.append(n.position + Vector3(-span / 2 - 10, 0, -8))


static func _along(p0: Vector3, p1: Vector3, thick: float) -> Basis:
	var dir := (p1 - p0)
	var up := dir.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up)
	return Basis(side * thick, up * dir.length(), fwd * thick)


# A road deck across the gorge, with railings, that cars and Nemla can use.
static func _deck(b: CityBuilder, n: Node3D, span: float) -> void:
	Kit.box(n, Vector3(span + 8, 1.4, 10), Vector3(0, -0.7, 0), Kit.ground("asphalt", 6))
	for s in [-1, 1]:
		Kit.box(n, Vector3(span + 8, 1.2, 0.4), Vector3(0, 0.6, s * 5), Kit.stone(Color("#e9e4d8")))
	b.roads.append({"a": Vector2(n.position.x - span / 2, n.position.z), "b": Vector2(n.position.x + span / 2, n.position.z), "w": 10})


# The Sidi Rached bridge: stone arches across the gorge, the big one in the
# middle.
static func sidi_rached(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var span: float = b.gorge.width + 24
	_deck(b, n, span)
	var stone := Kit.stone(Color("#bfa47f"))
	var depth: float = b.gorge.depth
	for x in [-span / 2 + 6, -span / 4, span / 4, span / 2 - 6]:
		Kit.box(n, Vector3(5, depth, 9), Vector3(x, -depth / 2 - 1, 0), stone, false)
	# the arch: stones along a half circle under the deck
	var r := span / 4
	for k in 13:
		var a := PI * k / 12.0
		var p := Vector3(cos(a) * r, -r * 0.9 + sin(a) * r * 0.8 - 2, 0)
		Kit.piece(n, "box", Transform3D(Basis(Vector3.FORWARD, -a + PI / 2).scaled(Vector3(2.2, 4.5, 9)), p), stone)


# The Emir Abdelkader Mosque: twin minarets over 100 m and a great dome.
static func emir_mosque(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var pink := Kit.stone(Color("#e8cfc0"))
	Kit.box(n, Vector3(70, 22, 50), Vector3(0, 11, 8), pink)
	_piece(n, "cyl", Vector3(0, 25, 8), Vector3(30, 6, 30), pink)
	_dome(n, Vector3(0, 28, 8), 30, 16, Kit.stone(Color("#a9c6bf")))
	for s in [-1, 1]:
		var x: float = s * 38.0
		var tower := CylinderMesh.new()
		tower.top_radius = 2.6
		tower.bottom_radius = 3.2
		tower.height = 100
		tower.radial_segments = 8
		var mi := MeshInstance3D.new()
		mi.mesh = tower
		mi.material_override = pink
		mi.position = Vector3(x, 50, -14)
		n.add_child(mi)
		Kit.add_collision(n, Vector3(6, 100, 6), Vector3(x, 50, -14))
		for h in [40, 70, 92]:
			_piece(n, "cyl", Vector3(x, h, -14), Vector3(8, 1.4, 8), Kit.glow(GREEN, 2.0, Color("#f2e6dc")))
		_dome(n, Vector3(x, 100, -14), 5.2, 4, Kit.stone(Color("#a9c6bf")))


# The war memorial: a triumphal arch on the edge of the cliff.
static func monument(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var stone := Kit.stone(Color("#e2d6bf"))
	for s in [-1, 1]:
		Kit.box(n, Vector3(6, 18, 8), Vector3(s * 7, 9, 0), stone)
	Kit.box(n, Vector3(22, 6, 8), Vector3(0, 21, 0), stone)
	_piece(n, "cyl", Vector3(0, 26, 0), Vector3(1.6, 4, 1.6), Kit.color(Color("#c9a24a"), 0.3, 0.8))
	_piece(n, "sphere", Vector3(0, 28.6, 0), Vector3(2.4, 2.0, 1.0), Kit.color(Color("#c9a24a"), 0.3, 0.8))
	Kit.box(n, Vector3(22, 1, 8.2), Vector3(0, 18.5, 0), Kit.glow(Color("#fff0c8"), 1.8, Color("#e2d6bf")), false)


# --- Béjaïa -------------------------------------------------------------------
# The Cap Carbon lighthouse on its rock in the sea, with a turning beam.
static func lighthouse(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var rock := Kit.ground("rock", 8)
	for k in 6:
		_piece(n, "sphere", Vector3(b.rnd.randf_range(-20, 20), b.rnd.randf_range(-6, 6), b.rnd.randf_range(-20, 20)), Vector3(30, 40, 30) * b.rnd.randf_range(0.7, 1.2), rock)
	_piece(n, "cyl", Vector3(0, 30, 0), Vector3(5, 18, 5), Kit.stone(WHITE))
	_piece(n, "cyl", Vector3(0, 40.5, 0), Vector3(4, 3, 4), Kit.glow(Color("#fff3b0"), 4.0, Color("#e8f2f4")))
	_piece(n, "cone", Vector3(0, 43, 0), Vector3(4.6, 2, 4.6), Kit.stone(Color("#c8343c")))
	var beam := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 9
	cone.height = 160
	beam.mesh = cone
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0, 0, 0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = m
	Kit.pools[m] = Color(0.35, 0.33, 0.2)
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 40.5, 0)
	n.add_child(pivot)
	beam.position = Vector3(0, 0, -80)
	beam.rotation.x = PI / 2
	pivot.add_child(beam)
	var spin := pivot.create_tween().set_loops()
	spin.tween_property(pivot, "rotation:y", TAU, 8.0).from(0.0)


# Bab El Bahr, the old sea gate by the port.
static func gate(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var stone := Kit.stone(Color("#cdb48c"))
	for s in [-1, 1]:
		Kit.box(n, Vector3(5, 12, 7), Vector3(s * 6, 6, 0), stone)
	Kit.box(n, Vector3(17, 5, 7), Vector3(0, 12.5, 0), stone)
	_piece(n, "cyl", Vector3(0, 9.5, 0), Vector3(7, 7.2, 7), stone, Vector3(PI / 2, 0, 0))
	for x in range(-8, 9, 3):
		Kit.box(n, Vector3(1.6, 1.6, 7), Vector3(x, 15.8, 0), stone, false)


# A sandy beach down to the sea, with umbrellas.
static func beach(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var length: float = lm.get("length", 160.0)
	Kit.box(n, Vector3(length, 1, 30), Vector3(0, -2.4, -15), Kit.ground("sand", 6))
	var colors := [Color("#c8343c"), Color("#2f6fb0"), Color("#ffc93c"), Color("#3a8a5a")]
	for k in int(length / 14):
		var p := Vector3(-length / 2 + 8 + k * 14, -1.9, -12 + (k % 2) * 8)
		_piece(n, "cyl", p + Vector3(0, 1.2, 0), Vector3(0.12, 2.4, 0.12), Kit.stone(Color("#eeeeee")))
		_piece(n, "cone", p + Vector3(0, 2.6, 0), Vector3(3.6, 0.9, 3.6), Kit.stone(colors[k % colors.size()]))


# A fishing boat on the water, blue and white like those in the ports.
static func boat(parent: Node3D, pos: Vector3, rnd: RandomNumberGenerator) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rnd.randf_range(-0.3, 0.3)
	parent.add_child(n)
	var hull: Color = [Color("#2f6fb0"), Color("#f4f2ec"), Color("#c8343c")][rnd.randi() % 3]
	_piece(n, "box", Vector3(0, 0.6, 0), Vector3(3.2, 1.6, 9), Kit.color(hull, 0.6))
	_piece(n, "box", Vector3(0, 1.5, 0), Vector3(3.3, 0.3, 9.1), Kit.stone(Color("#f4f2ec")))
	_piece(n, "box", Vector3(0, 0.6, -5.2), Vector3(2.4, 1.6, 2.4), Kit.color(hull, 0.6), Vector3(0, PI / 4, 0))
	_piece(n, "box", Vector3(0, 2.4, 1.5), Vector3(2, 1.8, 2.6), Kit.stone(Color("#f4f2ec")))
	_piece(n, "cyl", Vector3(0, 4, -1.5), Vector3(0.15, 5, 0.15), Kit.stone(Color("#7a5a3a")))
	var bob := n.create_tween().set_loops()
	bob.tween_property(n, "position:y", pos.y + 0.25, 1.6 + rnd.randf()).set_trans(Tween.TRANS_SINE)
	bob.tween_property(n, "position:y", pos.y - 0.1, 1.6 + rnd.randf()).set_trans(Tween.TRANS_SINE)
