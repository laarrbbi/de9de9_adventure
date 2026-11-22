# The monuments of Algiers: the Grande Poste, Maqam Echahid, Djamaa El
# Djazair, El Aurassi, Notre-Dame d'Afrique, the station, the port, a
# neighbourhood mosque and an alley of the Casbah. Each is built by the
# Mason as a few meshes, faces -Z, and is floodlit at night.
class_name MonumentsAlger

const WHITE := Color(1.0, 0.985, 0.94)
const GOLD := Color(0.86, 0.66, 0.24)


# The Grande Poste: a neo-Moorish palace in white. Wide stairs go up to three
# great horseshoe arches; above them a gallery of small arches under stepped
# merlons; a square tower with a ribbed dome stands at each corner and a
# bigger dome over the hall. At night it is floodlit warm white, the gallery
# glows red and the left tower green.
static func grande_poste(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()    # white stone
	var mr := Mason.new()   # the gallery, red at night
	var mg := Mason.new()   # the left tower, green at night
	var dk := Mason.new()   # the dark of openings
	var gl := Mason.new()   # behind the gallery: glows red
	var gg := Mason.new()   # the left tower's belvedere: glows green
	var gw := Mason.new()   # warm windows
	var tl := Mason.new()   # zellige
	var dr := Mason.new()   # doors
	var cv := Mason.new()   # carved plaster
	dk.color = Mason.DARK
	# the body, its plinth, the podium and the stairs
	m.slab(-23, 23, 0, 20, -8, 14)
	m.color = Color(0.9, 0.88, 0.84)
	m.slab(-23.2, 23.2, 0, 1.6, -8.2, 14.2)
	m.color = Color.WHITE
	m.slab(-15.5, 15.5, 0, 2.0, -13.5, -8)
	m.stairs(Vector3(0, 0, -17.5), 0.0, 24, 8, 0.25, 0.5)
	for s in [-1.0, 1.0]:
		m.slab(s * 12.0, s * 13.2, 0, 2.7, -17.6, -13.5)
		m.slab(s * 11.8, s * 13.4, 2.7, 2.95, -17.8, -13.4)
	# the three great arches, and the bays beside them
	m.arcade(Vector3(0, 2.0, -12.0), 0.0, 3, 8.0, 13.0, 1.2, 5.0, 10.4, "horseshoe", 0.0, true, 22)
	for s in [-1.0, 1.0]:
		m.slab(s * 12.0, s * 15.5, 2.0, 15.0, -12.0, -10.8)
		m.window(dk, Vector3(s * 13.75, 2.0, -12.25), 0.0, 3.0, 12.0, 0.25, 1.1, 3.2, "horseshoe", 5.2)
		m.window(dk, Vector3(s * 13.75, 2.0, -12.26), 0.0, 2.4, 4.4, 0.26, 1.0, 2.2, "horseshoe", 1.2)
	for x in [-12.0, -4.0, 4.0, 12.0]:
		for s in [-1.0, 1.0]:
			if absf(x + s * 1.45) < 12.5:
				m.column(Vector3(x + s * 1.3, 2.0, -12.25), 6.9, 0.2)
		m.slab(x - 1.7, x + 1.7, 8.9, 9.3, -12.5, -10.7)
	# a frame round each arch (the alfiz) and carved plaster above them
	for x in [-8.0, 0.0, 8.0]:
		for s in [-1.0, 1.0]:
			m.slab(x + s * 3.45, x + s * 3.75, 9.3, 13.0, -12.12, -12.0)
		m.slab(x - 3.75, x + 3.75, 12.75, 13.05, -12.12, -12.0)
	cv.box(Vector3(0, 14.05, -12.04), Vector3(31.0, 1.6, 0.1))
	for s in [-1.0, 1.0]:
		cv.box(Vector3(s * 13.75, 11.4, -12.52), Vector3(2.2, 1.6, 0.06))
	# the loggia behind them: three doors under tiled panels
	for x in [-8.0, 0.0, 8.0]:
		dr.picture(Vector3(x + 1.5, 2.0, -8.03), Vector3(-3.0, 0, 0), Vector3(0, 5.6, 0))
		tl.box(Vector3(x, 8.6, -8.05), Vector3(4.0, 1.4, 0.1))
		m.slab(x - 2.1, x + 2.1, 7.6, 7.9, -8.3, -8.0)
	m.slab(-15.5, 15.5, 15.0, 20.0, -11.5, -8)
	# the tiled frieze, the gallery of small arches, the cornice and merlons
	tl.box(Vector3(0, 15.5, -12.03), Vector3(31.0, 1.0, 0.1))
	mr.arcade(Vector3(0, 16.0, -12.0), 0.0, 11, 31.0 / 11.0, 4.0, 0.5, 1.5, 3.0, "horseshoe", 0.45, false, 10)
	gl.backdrop(Vector3(0, 16.0, -12.0), 0.0, 31.0, 4.0, 0.48)
	m.slab(-15.9, 15.9, 20.0, 20.5, -12.5, -11.4)
	m.merlons(Vector3(-15.5, 20.5, -12.2), Vector3(15.5, 20.5, -12.2), 0.95, 1.3, 0.4)
	for s in [-1.0, 1.0]:
		m.slab(s * 22.7, s * 23.3, 20.0, 20.4, -7.0, 14.3)
		m.merlons(Vector3(s * 23.0, 20.4, -7.0), Vector3(s * 23.0, 20.4, 14.0), 0.95, 1.2, 0.4)
		# the sides: tall windows over small ones
		m.windows(dk, Vector3(s * 23.02, 2.0, 3.5), -s * PI / 2, 4, 5.25, 18.0, 0.2, 1.7, 6.0, "horseshoe", 6.2)
		for k in 4:
			dk.box(Vector3(s * 23.0, 4.6, 3.5 + (k - 1.5) * 5.25), Vector3(0.12, 2.2, 1.3))
	m.slab(-23.3, 23.3, 20.0, 20.4, 13.7, 14.3)
	m.merlons(Vector3(-23, 20.4, 14.0), Vector3(23, 20.4, 14.0), 0.95, 1.2, 0.4)
	for k in 7:
		dk.box(Vector3((k - 3) * 6.0, 13.0, 14.0), Vector3(1.4, 3.4, 0.12))
		dk.box(Vector3((k - 3) * 6.0, 5.0, 14.0), Vector3(1.4, 2.4, 0.12))
	# the corner towers
	for s in [-1.0, 1.0]:
		# seen from the front, +x is on the left: the green tower
		var t: Mason = mg if s > 0 else m
		var glow: Mason = gg if s > 0 else gw
		var cx: float = s * 19.5
		t.slab(cx - 4, cx + 4, 0, 25.0, -15, -7)
		for face in [[0.0, Vector3(cx, 0, -15.0)], [-s * PI / 2, Vector3(cx + s * 4.0, 0, -11.0)]]:
			var yaw: float = face[0]
			var o: Vector3 = face[1]
			var f := Vector3(-sin(yaw), 0, -cos(yaw))
			t.window(dk, o + f * 0.22, yaw, 4.0, 7.0, 0.22, 1.7, 4.4, "horseshoe", 0.0)
			t.windows(dk, o + f * 0.22 + Vector3.UP * 8.0, yaw, 2, 2.2, 5.5, 0.22, 1.05, 3.0, "horseshoe", 1.2)
			t.window(dk, o + f * 0.22 + Vector3.UP * 14.0, yaw, 4.4, 5.4, 0.22, 1.5, 3.4, "horseshoe", 1.0)
			t.box(o + f * 0.75 + Vector3.UP * 14.75, Vector3(3.2, 0.3, 1.1) if yaw == 0.0 else Vector3(1.1, 0.3, 3.2))
			t.windows(glow, o + f * 0.22 + Vector3.UP * 20.0, yaw, 3, 2.3, 4.4, 0.22, 1.2, 2.7, "horseshoe", 0.9)
			tl.box(o + f * 0.26 + Vector3.UP * 19.6, Vector3(7.0, 0.7, 0.1) if yaw == 0.0 else Vector3(0.1, 0.7, 7.0))
		t.slab(cx - 4.5, cx + 4.5, 25.0, 25.5, -15.5, -6.5)
		for side in [[Vector3(cx - 4.2, 25.5, -15.2), Vector3(cx + 4.2, 25.5, -15.2)], [Vector3(cx - 4.2, 25.5, -6.8), Vector3(cx + 4.2, 25.5, -6.8)],
				[Vector3(cx - 4.2, 25.5, -15.2), Vector3(cx - 4.2, 25.5, -6.8)], [Vector3(cx + 4.2, 25.5, -15.2), Vector3(cx + 4.2, 25.5, -6.8)]]:
			t.merlons(side[0], side[1], 0.8, 1.1, 0.35)
		var top := Vector3(cx, 25.5, -11.0)
		t.lathe([Vector2(3.3, 0), Vector2(3.3, 2.2), Vector2(3.5, 2.3), Vector2(3.5, 2.6), Vector2(0, 2.6)], 8, top, true, PI / 8)
		t.dome(top + Vector3(0, 2.6, 0), 3.2, 4.6, "pointed", 16, 7)
		t.ribs(top + Vector3(0, 2.6, 0), 3.2, 4.6, "pointed", 8, 0.3, 0.1)
		t.color = GOLD
		t.finial(top + Vector3(0, 7.1, 0), 2.4)
		t.color = Color.WHITE
	# the dome over the hall
	var hall := Vector3(0, 20.0, 3.0)
	m.lathe([Vector2(6.6, 0), Vector2(6.6, 3.0), Vector2(6.9, 3.1), Vector2(6.9, 3.5), Vector2(0, 3.5)], 16, hall, true)
	for k in 16:
		var a := TAU * (k + 0.5) / 16
		dk.box(hall + Vector3(cos(a) * 6.5, 1.6, sin(a) * 6.5), Vector3(0.9, 1.7, 0.3), -a + PI / 2)
	m.dome(hall + Vector3(0, 3.5, 0), 6.5, 7.6, "pointed", 20, 8)
	m.ribs(hall + Vector3(0, 3.5, 0), 6.5, 7.6, "pointed", 16, 0.3, 0.12)
	m.color = GOLD
	m.finial(hall + Vector3(0, 11.0, 0), 3.2)
	var front := n.transform.basis * Vector3(0, -0.25, -1)
	m.commit(n, Mason.flood("stucco", WHITE, y0, y0 + 32.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.8, front, 0.5))
	mr.commit(n, Mason.flood("stucco", WHITE, y0, y0 + 32.0, Mason.RED, Mason.RED, Mason.RED, 0.9, front, 1.0))
	mg.commit(n, Mason.flood("stucco", WHITE, y0, y0 + 30.0, Mason.GREEN, Color(0.5, 1.0, 0.6), Mason.WARM, 0.75, front, 0.6))
	cv.commit(n, Mason.painted("mon_carve", Vector2(1.6, 1.6), "self", 0.55))
	dk.commit(n, Mason.paint(0.9))
	gl.commit(n, Kit.glow(Color(1.0, 0.12, 0.1), 3.2, Color(0.16, 0.1, 0.09)))
	gg.commit(n, Kit.glow(Color(0.15, 1.0, 0.4), 2.6, Color(0.1, 0.12, 0.1)))
	gw.commit(n, Kit.glow(Color(1.0, 0.78, 0.45), 2.2, Color(0.12, 0.1, 0.08)))
	tl.commit(n, Mason.painted("mon_zellige", Vector2(1.0, 1.0), "self", 0.55))
	dr.commit(n, Mason.painted("door", Vector2.ONE, "self", 0.4))
	# what stops people and cars
	Kit.add_collision(n, Vector3(46, 20, 22), Vector3(0, 10, 3))
	Kit.add_collision(n, Vector3(31, 2, 5.5), Vector3(0, 1, -10.75))
	for s in [-1.0, 1.0]:
		Kit.add_collision(n, Vector3(8, 25, 8), Vector3(s * 19.5, 12.5, -11))
		Kit.add_collision(n, Vector3(3, 13, 1.2), Vector3(s * 4, 8.5, -11.4))
		Kit.add_collision(n, Vector3(4.5, 13, 1.2), Vector3(s * 13.25, 8.5, -11.4))
		Kit.add_collision(n, Vector3(1.2, 2.9, 4.1), Vector3(s * 12.6, 1.45, -15.5))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 14.5, 0, -19.5)), n.rotation.y + (PI / 2 if s < 0 else -PI / 2))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 6.5, 0, -20.5)), n.rotation.y + (PI / 2 if s < 0 else -PI / 2))
		Kit.palm(b.batch, Mason.world(n, Vector3(s * 24.5, 0, -19.5)), 9.0, 12 + int(s))
	Mason.ramp(n, Vector3(0, 0, -17.5), Vector3(0, 2.0, -13.5), 24.0)
	Mason.flag(n, Vector3(0, 20.5, -10.0), 7.0)
	Mason.light(n, Vector3(0, 7.0, -10.0), Color(1.0, 0.8, 0.55), 1.6, 14.0)
	b.groups.append(Mason.world(n, Vector3(7, 0, -23)))


# Maqam Echahid, the martyrs' memorial: three concrete palm leaves, 92 m
# high, that lean in and meet under a turret with a dome; a round esplanade
# with the eternal flame under them, a soldier at the foot of each leaf, and
# wide stairs down the hill. At night green below, white where the leaves
# meet, red at the top.
const MAQAM_H := 76.0  # where the leaves end, above the esplanade


static func _maqam_section(t: float) -> Array:
	var outer := 23.0 * pow(1.0 - t, 2.1) + 4.2
	var width := lerpf(12.0, 3.6, pow(t, 0.6))
	var inner := maxf(0.5, outer - width)
	var thick := lerpf(4.6, 2.8, t)
	return [outer, inner, thick]


static func maqam(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var top := 6.0  # the esplanade stands this high over the hilltop
	var m := Mason.new()   # the leaves and the turret
	var e := Mason.new()   # the esplanade
	var br := Mason.new()  # bronze
	var gl := Mason.new()  # the turret's windows, red at night
	var fl := Mason.new()  # the flame
	# the three leaves
	var steps := 18
	for k in 3:
		var a := TAU * k / 3.0 + PI / 2
		var d := Vector3(cos(a), 0, -sin(a))
		var s := Vector3(sin(a), 0, cos(a))
		var rings := []
		for i in steps + 1:
			var t := float(i) / steps
			var sec := _maqam_section(t)
			var outer: float = sec[0]
			var inner: float = sec[1]
			var th: float = sec[2]
			var y := top + MAQAM_H * t
			var o := Vector3(0, y, 0)
			rings.append([o + d * inner - s * th / 2, o + d * (outer - th * 0.45) - s * th / 2, o + d * outer, o + d * (outer - th * 0.45) + s * th / 2, o + d * inner + s * th / 2])
		for i in steps:
			var r0: Array = rings[i]
			var r1: Array = rings[i + 1]
			var centre: Vector3 = ((r0[0] as Vector3) + (r0[2] as Vector3) + (r1[0] as Vector3) + (r1[2] as Vector3)) / 4
			for j in 5:
				var j2 := (j + 1) % 5
				var mid: Vector3 = ((r0[j] as Vector3) + (r0[j2] as Vector3) + (r1[j] as Vector3) + (r1[j2] as Vector3)) / 4
				m.quad(r0[j], r0[j2], r1[j2], r1[j], (mid - centre) * Vector3(1, 0.2, 1))
		# a soldier in bronze at the foot of each leaf
		var foot := d * 29.6 + Vector3(0, top, 0)
		e.box(foot + Vector3(0, 1.6, 0), Vector3(2.6, 3.2, 2.6), a)
		br.color = Mason.BRONZE
		br.figure(foot + Vector3(0, 3.2, 0), 5.2, atan2(-d.x, -d.z))
		Kit.add_collision(n, Vector3(2.6, 8, 2.6), foot + Vector3(0, 4, 0), a)
		Kit.add_collision(n, Vector3(5, 26, 9), d * 20.0 + Vector3(0, top + 13, 0), a + PI / 2)
	# the turret where they meet, its ring, its dome
	var ty := top + MAQAM_H - 8.0
	m.lathe([Vector2(4.4, 0), Vector2(7.0, 1.6), Vector2(7.0, 2.4), Vector2(5.4, 2.4), Vector2(5.4, 12.0), Vector2(6.2, 12.4), Vector2(6.2, 13.4), Vector2(5.2, 13.4)], 16, Vector3(0, ty, 0))
	m.dome(Vector3(0, ty + 13.4, 0), 5.2, 7.0, "pointed", 16, 7)
	m.color = GOLD
	m.finial(Vector3(0, ty + 20.2, 0), 3.8)
	m.color = Color.WHITE
	gl.color = Color(0.12, 0.1, 0.1)
	for k in 8:
		var a := TAU * (k + 0.5) / 8
		gl.box(Vector3(cos(a) * 5.35, ty + 7.4, sin(a) * 5.35), Vector3(1.8, 5.6, 0.25), -a + PI / 2)
	# the esplanade: a round terrace, a low ring, the flame in its bowl
	e.lathe([Vector2(35.0, -12), Vector2(34.0, top - 0.5), Vector2(34.0, top), Vector2(0, top)], 24)
	e.color = Color(0.86, 0.84, 0.8)
	e.lathe([Vector2(34.4, top), Vector2(34.4, top + 0.9), Vector2(33.8, top + 0.9), Vector2(33.8, top)], 24)
	e.lathe([Vector2(17.0, top), Vector2(17.0, top + 0.35), Vector2(9.0, top + 0.35), Vector2(9.0, top)], 24)
	e.color = Color(0.7, 0.68, 0.66)
	e.lathe([Vector2(3.2, top), Vector2(2.6, top + 1.1), Vector2(2.0, top + 1.1), Vector2(1.6, top + 0.7), Vector2(0, top + 0.7)], 12)
	fl.lathe([Vector2(0.35, 0), Vector2(0.6, 0.5), Vector2(0.3, 1.2), Vector2(0, 2.0)], 7, Vector3(0, top + 0.7, 0))
	# the stairs down the hill in front
	var foot_z := -66.0
	var ground := minf(top - 2.0, Mason.ground(b, n, 0, foot_z))
	var count := int(ceil((top - ground) / 0.2))
	e.color = Color(0.92, 0.9, 0.86)
	e.stairs(Vector3(0, ground, foot_z), 0.0, 20.0, count, (top - ground) / count, (-33.0 - foot_z) / count, -33.0 - foot_z + 2.0)
	for s in [-1.0, 1.0]:
		# a low wall up each side of the stairs, sloping with them
		var lo := [Vector3(s * 10.0, ground - 3.0, foot_z - 0.4), Vector3(s * 11.4, ground - 3.0, foot_z - 0.4), Vector3(s * 11.4, top - 3.0, -32.0), Vector3(s * 10.0, top - 3.0, -32.0)]
		var hi := [Vector3(s * 10.0, ground + 1.0, foot_z - 0.4), Vector3(s * 11.4, ground + 1.0, foot_z - 0.4), Vector3(s * 11.4, top + 1.0, -32.0), Vector3(s * 10.0, top + 1.0, -32.0)]
		e.quad(hi[0], hi[1], hi[2], hi[3], Vector3.UP)
		e.quad(lo[0], lo[1], hi[1], hi[0], Vector3.FORWARD)
		e.quad(lo[1], lo[2], hi[2], hi[1], Vector3(s, 0, 0))
		e.quad(lo[0], lo[3], hi[3], hi[0], Vector3(-s, 0, 0))
	Mason.ramp(n, Vector3(0, ground, foot_z), Vector3(0, top, -33.0), 20.0)
	Mason.solid_round(n, 34.0, 20.0, Vector3(0, top - 10, 0))
	Kit.add_collision(n, Vector3(5, 2, 5), Vector3(0, top + 1, 0))
	var concrete := Color(1.0, 0.97, 0.9)
	m.commit(n, Mason.flood("plaster", concrete, y0 + top + 34.0, y0 + top + 80.0, Mason.GREEN, Color(1.0, 0.98, 0.9), Mason.RED, 1.0, Vector3.ZERO, 1.0))
	e.commit(n, Mason.flood("plaza", Color(1.0, 0.98, 0.95), y0 + top - 3.0, y0 + top + 5.0, Mason.WARM, Mason.WARM, Mason.GREEN, 0.3))
	br.commit(n, Mason.paint(0.6, 0.35))
	gl.commit(n, Kit.glow(Color(1.0, 0.15, 0.1), 3.0, Color(0.12, 0.1, 0.1)))
	fl.commit(n, Kit.glow(Color(1.0, 0.55, 0.15), 5.0, Color(0.9, 0.5, 0.15)), false)
	for k in 8:
		var a := TAU * (k + 0.5) / 8
		Kit.lamp(b.batch, Mason.world(n, Vector3(cos(a) * 32.0, top, sin(a) * 32.0)), n.rotation.y - a + PI)
	Mason.light(n, Vector3(0, top + 9.0, 0), Color(0.2, 1.0, 0.4), 3.0, 34.0)
	Mason.light(n, Vector3(0, top + 2.5, 0), Color(1.0, 0.6, 0.25), 1.5, 10.0)
	Mason.flag(n, Vector3(15, top, -29), 10.0)
	Mason.flag(n, Vector3(-15, top, -29), 10.0)
	b.groups.append(Mason.world(n, Vector3(10, top, -22)))


# Djamaa El Djazair: the minaret, 265 m of pale stone with a strip of lattice
# and glass up each side and a glazed lantern at the top; before the prayer
# hall and its dome, a wide court of white marble under galleries of flaring
# columns.
static func djamaa(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()    # white stone
	var lt := Mason.new()   # lattice and glass, lit from inside at night
	var fm := Mason.new()   # marble floor
	var gn := Mason.new()   # green marble, dark openings
	var ln := Mason.new()   # the lantern's glass
	var rnd := b.rnd
	# the floor: white marble with green bands
	fm.color = Color(0.66, 0.66, 0.64)
	fm.slab(-85, 85, -0.4, 0.06, -80, 80)
	gn.color = Color(0.02, 0.2, 0.16)
	for z in [-34.0, -6.0, 22.0]:
		gn.slab(-40, 40, 0.06, 0.08, z - 0.6, z + 0.6)
	for x in [-40.0, -14.0, 14.0, 40.0]:
		gn.slab(x - 0.6, x + 0.6, 0.06, 0.08, -46, 22)
	gn.slab(-5, 5, 0.06, 0.085, -11, -1)
	gn.color = Mason.DARK
	# the minaret
	var mz := -62.0
	var side := 24.0
	m.slab(-16, 16, 0, 9.0, mz - 16, mz + 16)
	m.slab(-16.5, 16.5, 9.0, 9.8, mz - 16.5, mz + 16.5)
	m.slab(-side / 2, side / 2, 9.8, 238.0, mz - side / 2, mz + side / 2)
	for k in 5:
		var y := 9.8 + (k + 1) * 45.6
		m.slab(-side / 2 - 0.5, side / 2 + 0.5, y - 1.2, y, mz - side / 2 - 0.5, mz + side / 2 + 0.5)
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		var c := Vector3(0, 0, mz) + f * (side / 2 + 0.06)
		lt.box(c + Vector3(0, 124.0, 0), Vector3(8.0, 224.0, 0.12) if q % 2 == 0 else Vector3(0.12, 224.0, 8.0))
		for s in [-1.0, 1.0]:
			m.box(c + Vector3.UP.cross(f) * s * 4.5 + f * 0.25 + Vector3(0, 124.0, 0), Vector3(0.8, 228.0, 0.6) if q % 2 == 0 else Vector3(0.6, 228.0, 0.8))
		# the gate at its foot
		m.window(gn, Vector3(0, 0, mz) + f * 16.3, yaw, 14.0, 9.0, 0.3, 5.0, 7.4, "pointed")
	ln.slab(-10.5, 10.5, 238.0, 261.0, mz - 10.5, mz + 10.5)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m.box(Vector3(sx * 10.6, 249.5, mz + sz * 10.6), Vector3(1.4, 23.0, 1.4))
	m.slab(-11.6, 11.6, 261.0, 262.2, mz - 11.6, mz + 11.6)
	m.color = GOLD
	m.finial(Vector3(0, 262.2, mz), 7.0, 0.7)
	m.color = Color.WHITE
	Kit.add_collision(n, Vector3(side, 262, side), Vector3(0, 131, mz))
	# the court's galleries: flaring columns under a flat roof, on three sides
	var cols := []
	for k in 12:
		var z := -43.0 + k * 5.9
		for x in [43.0, 49.0]:
			cols.append(Vector3(x, 0, z))
			cols.append(Vector3(-x, 0, z))
	for k in 13:
		var x := -36.0 + k * 6.0
		if absf(x) < 7.0:
			continue
		for z in [-43.0, -37.1]:
			cols.append(Vector3(x, 0, z))
	var calla := [Vector2(0.55, 0), Vector2(0.55, 0.5), Vector2(0.42, 0.7), Vector2(0.4, 9.2), Vector2(0.9, 11.4), Vector2(2.2, 13.0), Vector2(3.0, 13.6)]
	for c in cols:
		m.lathe(calla, 8, c, true, PI / 8)
		Kit.add_collision(n, Vector3(0.9, 13, 0.9), (c as Vector3) + Vector3(0, 6.5, 0))
	for s in [-1.0, 1.0]:
		m.slab(s * 39.8, s * 52.2, 13.6, 14.5, -46.3, 22)
	m.slab(-39.8, -6.0, 13.6, 14.5, -46.3, -33.8)
	m.slab(6.0, 39.8, 13.6, 14.5, -46.3, -33.8)
	# the prayer hall: tall columns before it, slits of lattice, the dome
	m.slab(-55, 55, 0, 30.0, 24, 78)
	m.slab(-56, 56, 30.0, 31.2, 23, 79)
	var tall := [Vector2(0.9, 0), Vector2(0.9, 0.8), Vector2(0.7, 1.1), Vector2(0.65, 19.0), Vector2(1.6, 23.0), Vector2(3.6, 25.6), Vector2(4.6, 26.4)]
	for k in 12:
		var c := Vector3(-49.5 + k * 9.0, 0, 20.0)
		m.lathe(tall, 8, c, true, PI / 8)
		Kit.add_collision(n, Vector3(1.4, 26, 1.4), c + Vector3(0, 13, 0))
	m.slab(-55, 55, 26.4, 28.0, 15.4, 24.5)
	for k in 11:
		var x := -45.0 + k * 9.0
		if absf(x) < 1.0:
			gn.color = Mason.DARK
			gn.box(Vector3(x, 8.0, 23.95), Vector3(5.0, 16.0, 0.1))
		else:
			lt.box(Vector3(x, 13.5, 23.94), Vector3(2.4, 21.0, 0.12))
	for s in [-1.0, 1.0]:
		for k in 5:
			lt.box(Vector3(s * 55.05, 14.0, 31.0 + k * 10.0), Vector3(0.12, 21.0, 2.4))
	var dc := Vector3(0, 31.2, 51.0)
	m.lathe([Vector2(22.0, 0), Vector2(22.0, 7.0), Vector2(23.0, 7.4), Vector2(23.0, 8.4), Vector2(0, 8.4)], 8, dc, true, PI / 8)
	for k in 8:
		var a := TAU * k / 8.0
		lt.box(dc + Vector3(cos(a) * 20.4, 3.6, sin(a) * 20.4), Vector3(10.0, 4.4, 0.14), -a + PI / 2)
	m.dome(dc + Vector3(0, 8.4, 0), 20.5, 21.0, "pointed", 24, 9)
	m.ribs(dc + Vector3(0, 8.4, 0), 20.5, 21.0, "pointed", 24, 0.5, 0.25)
	m.color = GOLD
	m.finial(dc + Vector3(0, 29.2, 0), 6.0, 0.6)
	Kit.add_collision(n, Vector3(110, 30, 54), Vector3(0, 15, 51))
	var stone := Color(1.0, 0.97, 0.9)
	m.commit(n, Mason.flood("stucco", stone, y0, y0 + 262.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.55, Vector3.ZERO, 0.55))
	lt.commit(n, Mason.painted("mon_lattice", Vector2(4.0, 4.0), "night", 2.6))
	ln.commit(n, Mason.painted("mon_lattice", Vector2(4.0, 4.0), "night", 5.5))
	fm.commit(n, Mason.painted("mon_marble", Vector2(7.0, 7.0), "", 0.0, false, 0.45))
	gn.commit(n, Mason.paint(0.55))
	# trees and palms in the court, people
	for k in 8:
		var p := Mason.world(n, Vector3(-27.0 + (k % 4) * 18.0, 0, -22.0 + (k / 4) * 28.0))
		var v := rnd.randi() % 3
		b.batch.add("tree%d" % v, Plants.tree(v), null, Transform3D(Basis(Vector3.UP, rnd.randf() * TAU).scaled(Vector3.ONE * rnd.randf_range(0.8, 1.05)), p))
	for k in 6:
		Kit.palm(b.batch, Mason.world(n, Vector3(-75.0 + k * 30.0, 0, -76.0)), 10.0, k + 3)
	Mason.light(n, Vector3(0, 250.0, mz), Color(1.0, 0.85, 0.6), 4.0, 50.0)
	b.groups.append(Mason.world(n, Vector3(4, 0.1, -14)))
	b.groups.append(Mason.world(n, Vector3(-20, 0.1, 4)))


# A neighbourhood mosque: a white hall with a porch of three arches, a green
# dome, and a square Maghreb minaret with its lantern, lit green at night.
static func minaret(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var dk := Mason.new()
	var tl := Mason.new()
	var gl := Mason.new()
	var dr := Mason.new()
	var green := Color(0.24, 0.62, 0.42)
	dk.color = Mason.DARK
	# the hall
	m.slab(-11, 7, 0, 8.0, -7, 11)
	m.slab(-11.3, 7.3, 8.0, 8.4, -7.3, 11.3)
	for side in [[Vector3(-11, 8.4, -7), Vector3(7, 8.4, -7)], [Vector3(-11, 8.4, 11), Vector3(7, 8.4, 11)], [Vector3(-11, 8.4, -7), Vector3(-11, 8.4, 11)], [Vector3(7, 8.4, -7), Vector3(7, 8.4, 11)]]:
		m.merlons(side[0], side[1], 0.7, 0.9, 0.3)
	m.windows(dk, Vector3(-11.02, 0, 2), PI / 2, 3, 5.0, 8.0, 0.18, 1.3, 3.6, "horseshoe", 2.2)
	m.windows(dk, Vector3(7.02, 0, 2), -PI / 2, 3, 5.0, 8.0, 0.18, 1.3, 3.6, "horseshoe", 2.2)
	m.windows(dk, Vector3(-2, 0, 11.02), PI, 3, 5.0, 8.0, 0.18, 1.3, 3.6, "horseshoe", 2.2)
	# the porch
	m.arcade(Vector3(-2, 0.3, -10.0), 0.0, 3, 3.4, 5.9, 0.6, 2.1, 4.5, "horseshoe", 0.0, true, 14)
	m.slab(-7.4, 3.4, 0, 0.3, -10.6, -7)
	m.slab(-7.3, 3.3, 6.2, 6.6, -10.4, -7)
	m.color = green
	m.taper(Vector3(-2, 6.6, -8.7), Vector2(10.8, 3.6), Vector2(10.8, 0.4), 1.1, 0.0, Vector2(0, 1.5))
	m.color = Color.WHITE
	for s in [-1.0, 1.0]:
		m.slab(-2 + s * 5.1 - 0.3, -2 + s * 5.1 + 0.3, 0.3, 6.2, -10.0, -7)
	dr.picture(Vector3(-0.9, 0.3, -7.03), Vector3(-2.2, 0, 0), Vector3(0, 4.4, 0))
	# the dome on its eight-sided drum
	var dc := Vector3(-2, 8.4, 2)
	m.lathe([Vector2(5.0, 0), Vector2(5.0, 1.8), Vector2(5.3, 1.9), Vector2(5.3, 2.2), Vector2(0, 2.2)], 8, dc, true, PI / 8)
	m.color = green
	m.dome(dc + Vector3(0, 2.2, 0), 4.9, 5.4, "pointed", 16, 7)
	m.color = GOLD
	m.finial(dc + Vector3(0, 7.5, 0), 1.8)
	m.color = Color.WHITE
	# the minaret: blind arches, a tiled band, a balcony, the lantern
	var c := Vector3(8.6, 0, -8.6)
	var w := 4.6
	m.slab(c.x - w / 2, c.x + w / 2, 0, 22.0, c.z - w / 2, c.z + w / 2)
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		var o := c + f * (w / 2 + 0.14)
		m.arch(o + Vector3(0, 5.0, 0), yaw, w, 8.4, 0.14, 2.2, 6.4, "horseshoe", 0.9, false, 12)
		m.arcade(o + Vector3(0, 13.4, 0), yaw, 2, w / 2, 6.2, 0.14, 1.1, 4.2, "horseshoe", 0.8, false, 10)
		tl.box(o + Vector3(0, 20.4, 0) - f * 0.1, Vector3(w + 0.1, 1.2, 0.1) if q % 2 == 0 else Vector3(0.1, 1.2, w + 0.1))
		gl.box(o + Vector3(0, 21.5, 0) + f * 0.35, Vector3(w + 1.0, 0.16, 0.16) if q % 2 == 0 else Vector3(0.16, 0.16, w + 1.0))
		dk.box(o + Vector3(0, 2.2, 0) - f * 0.1, Vector3(1.2, 2.6, 0.1) if q % 2 == 0 else Vector3(0.1, 2.6, 1.2))
	m.slab(c.x - w / 2 - 0.6, c.x + w / 2 + 0.6, 21.7, 22.2, c.z - w / 2 - 0.6, c.z + w / 2 + 0.6)
	var hw := w / 2 + 0.45
	for side in [[Vector3(-hw, 0, -hw), Vector3(hw, 0, -hw)], [Vector3(-hw, 0, hw), Vector3(hw, 0, hw)], [Vector3(-hw, 0, -hw), Vector3(-hw, 0, hw)], [Vector3(hw, 0, -hw), Vector3(hw, 0, hw)]]:
		m.merlons(c + Vector3(0, 22.2, 0) + (side[0] as Vector3), c + Vector3(0, 22.2, 0) + (side[1] as Vector3), 0.55, 0.85, 0.25)
	m.slab(c.x - 1.2, c.x + 1.2, 22.2, 27.2, c.z - 1.2, c.z + 1.2)
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		m.window(dk, c + f * 1.32 + Vector3(0, 23.0, 0), yaw, 2.4, 3.6, 0.12, 0.9, 2.4, "horseshoe", 0.5, 8)
	m.slab(c.x - 1.5, c.x + 1.5, 27.2, 27.5, c.z - 1.5, c.z + 1.5)
	m.color = green
	m.dome(c + Vector3(0, 27.5, 0), 1.25, 1.7, "pointed", 10, 5)
	m.color = GOLD
	m.finial(c + Vector3(0, 29.1, 0), 1.6)
	m.commit(n, Mason.flood("stucco", WHITE, y0, y0 + 30.0, Mason.WARM, Mason.WARM, Color(0.6, 1.0, 0.7), 0.7, Vector3.ZERO, 0.8))
	dk.commit(n, Mason.paint(0.9))
	tl.commit(n, Mason.painted("mon_zellige", Vector2(1.2, 1.2), "self", 0.55))
	gl.commit(n, Kit.glow(Color(0.2, 1.0, 0.45), 4.0, Color(0.5, 0.8, 0.6)))
	dr.commit(n, Mason.painted("casbah_door", Vector2.ONE, "self", 0.4))
	Kit.add_collision(n, Vector3(18, 8.4, 18), Vector3(-2, 4.2, 2))
	Kit.add_collision(n, Vector3(w, 22, w), c + Vector3(0, 11, 0))
	for x in [-7.1, -3.7, -0.3, 3.1]:
		Kit.add_collision(n, Vector3(1.0, 6, 0.6), Vector3(x, 3, -9.7))
	Mason.light(n, c + Vector3(0, 23.5, 0), Color(0.3, 1.0, 0.5), 1.6, 16.0)


# A station for the train between cities: a long hall behind a gallery of
# round arches, a taller middle with the clock, a red-tiled roof.
static func station(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var dk := Mason.new()
	var gw := Mason.new()
	var rf := Mason.new()
	var ck := Mason.new()
	var cream := Color(1.0, 0.96, 0.86)
	dk.color = Mason.DARK
	m.color = Color(0.86, 0.84, 0.8)
	m.slab(-23, 23, 0, 0.4, -9, 9)
	m.color = Color.WHITE
	m.slab(-22, 22, 0.4, 9.0, -6, 8)
	# the gallery of seven arches, between two end pavilions
	m.arcade(Vector3(0, 0.4, -8.0), 0.0, 7, 5.4, 7.8, 0.9, 3.6, 6.2, "round", 0.0, true, 16)
	m.slab(-18.9, 18.9, 7.6, 8.2, -8.0, -6)
	for s in [-1.0, 1.0]:
		m.slab(s * 18.9, s * 22.0, 0.4, 9.0, -8.2, -6)
		m.window(dk, Vector3(s * 20.45, 0.4, -8.22), 0.0, 3.0, 8.0, 0.2, 1.3, 3.4, "round", 2.4)
	for k in 7:
		var x := (k - 3) * 5.4
		if k % 2 == 1:
			dk.box(Vector3(x, 2.6, -6.0), Vector3(2.4, 4.4, 0.1))
		else:
			gw.box(Vector3(x, 3.4, -6.0), Vector3(2.2, 3.4, 0.1))
		m.box(Vector3(x, 6.3, -6.05), Vector3(2.9, 0.3, 0.2))
	# the cornice, and the middle raised with the clock under a pediment
	m.slab(-22.4, 22.4, 9.0, 9.5, -8.6, 8.4)
	m.slab(-8.1, 8.1, 9.5, 13.0, -8.4, -4.0)
	m.slab(-8.5, 8.5, 13.0, 13.4, -8.8, -3.6)
	for z in [-8.6, -3.8]:
		m.tri(Vector3(-8.5, 13.4, z), Vector3(8.5, 13.4, z), Vector3(0, 15.6, z), Vector3(0, 0, z + 6.2))
	m.quad(Vector3(-8.5, 13.4, -8.6), Vector3(0, 15.6, -8.6), Vector3(0, 15.6, -3.8), Vector3(-8.5, 13.4, -3.8), Vector3(-1, 3, 0))
	m.quad(Vector3(8.5, 13.4, -8.6), Vector3(0, 15.6, -8.6), Vector3(0, 15.6, -3.8), Vector3(8.5, 13.4, -3.8), Vector3(1, 3, 0))
	ck.picture(Vector3(1.5, 10.0, -8.46), Vector3(-3.0, 0, 0), Vector3(0, 3.0, 0))
	for s in [-1.0, 1.0]:
		m.window(dk, Vector3(s * 5.4, 9.5, -8.42), 0.0, 3.6, 3.5, 0.14, 1.2, 2.4, "round", 0.5)
	# the roof of red tiles
	var ey := 9.5
	var ry := 12.6
	var ex := 22.6
	var ez0 := -6.4
	var ez1 := 8.6
	var rz := (ez0 + ez1) / 2
	var rx := ex - (ez1 - ez0) / 2
	rf.quad(Vector3(-ex, ey, ez0), Vector3(ex, ey, ez0), Vector3(rx, ry, rz), Vector3(-rx, ry, rz), Vector3(0, 1, -1))
	rf.quad(Vector3(-ex, ey, ez1), Vector3(ex, ey, ez1), Vector3(rx, ry, rz), Vector3(-rx, ry, rz), Vector3(0, 1, 1))
	rf.tri(Vector3(-ex, ey, ez0), Vector3(-ex, ey, ez1), Vector3(-rx, ry, rz), Vector3(-1, 1, 0))
	rf.tri(Vector3(ex, ey, ez0), Vector3(ex, ey, ez1), Vector3(rx, ry, rz), Vector3(1, 1, 0))
	m.commit(n, Mason.flood("stucco", cream, y0, y0 + 16.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.7, n.transform.basis * Vector3(0, -0.2, -1)))
	dk.commit(n, Mason.paint(0.9))
	gw.commit(n, Kit.glow(Color(1.0, 0.8, 0.5), 2.4, Color(0.2, 0.22, 0.24)))
	rf.commit(n, Kit.surface("roof_tiles"))
	ck.commit(n, Mason.painted("mon_clock", Vector2.ONE, "night", 2.0))
	Landmarks._label(n, lm.get("label", "GARE"), Vector3(0, 8.62, -8.66), 130, Color("#16736c"))
	Kit.add_collision(n, Vector3(44, 9.5, 14), Vector3(0, 4.75, 1))
	for k in 8:
		Kit.add_collision(n, Vector3(1.8, 8, 0.9), Vector3((k - 3.5) * 5.4, 4, -7.55))
	for s in [-1.0, 1.0]:
		Kit.add_collision(n, Vector3(3.1, 9, 2.2), Vector3(s * 20.45, 4.5, -7.1))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 12.0, 0, -10.5)), n.rotation.y + PI)
	Mason.flag(n, Vector3(0, 15.6, -6.2), 5.0)
	Mason.light(n, Vector3(0, 5.0, -7.0), Color(1.0, 0.82, 0.55), 1.4, 16.0)


# El Aurassi: the long white hotel on its hill, floor on floor of balconies
# between concrete fins, a stair tower at each end, and a low entrance wing
# under a canopy at the end of a drive lined with palms.
static func aurassi(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var gs := Mason.new()
	var gl := Mason.new()
	var floors := 11
	var fh := 3.2
	var h := floors * fh
	Kit.box(n, Vector3(140, h, 20), Vector3(0, h / 2, 0), Kit.wall("facade_hotel", Vector3(6, 6.4, 6)))
	for k in floors + 1:
		for s in [-1.0, 1.0]:
			m.box(Vector3(0, k * fh, s * 10.8), Vector3(140, 0.28, 1.7))
			if k < floors:
				m.box(Vector3(0, k * fh + 0.62, s * 11.55), Vector3(140, 1.0, 0.14))
	for k in 24:
		for s in [-1.0, 1.0]:
			m.box(Vector3(-69.0 + k * 6.0, h / 2, s * 10.9), Vector3(0.35, h, 1.9))
	for s in [-1.0, 1.0]:
		m.slab(s * 70.0, s * 78.0, 0, h + 4.0, -11.5, 11.5)
		gs.box(Vector3(s * 74.0, h / 2 + 2.0, -11.52), Vector3(2.2, h - 4.0, 0.1))
	m.slab(-71, 71, h, h + 1.2, -12, 12)
	m.slab(-16, 16, h + 1.2, h + 5.0, -6, 6)
	m.slab(34, 46, h + 1.2, h + 3.6, -5, 5)
	m.box(Vector3(-40, h + 9.0, 0), Vector3(0.4, 16.0, 0.4))
	gl.box(Vector3(-40, h + 17.2, 0), Vector3(0.7, 0.7, 0.7))
	# the entrance wing and its canopy
	m.slab(-36, 36, 0, 7.5, -26, -11)
	m.slab(-37, 37, 7.5, 8.3, -27, -11)
	gs.box(Vector3(0, 3.0, -26.05), Vector3(44, 5.2, 0.12))
	m.slab(-13, 13, 5.6, 6.2, -36, -26)
	for s in [-1.0, 1.0]:
		m.drum(Vector3(s * 11.5, 0, -34.5), 0.4, 5.6, 8)
		Kit.add_collision(n, Vector3(0.8, 5.6, 0.8), Vector3(s * 11.5, 2.8, -34.5))
		Kit.add_collision(n, Vector3(8, h + 4, 23), Vector3(s * 74.0, h / 2 + 2, 0))
	Kit.add_collision(n, Vector3(72, 7.5, 15), Vector3(0, 3.75, -18.5))
	Kit.add_collision(n, Vector3(140, h, 3.4), Vector3(0, h / 2, 0))
	m.commit(n, Mason.flood("stucco", Color(1.0, 0.99, 0.96), y0, y0 + h + 6.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.45, Vector3.ZERO, 0.6))
	gs.color = Color(0.16, 0.24, 0.3)
	gs.commit(n, Kit.glow(Color(1.0, 0.82, 0.55), 1.4, Color(0.16, 0.24, 0.3)))
	gl.commit(n, Kit.glow(Color(1.0, 0.1, 0.1), 5.0, Color(0.8, 0.1, 0.1)))
	Kit.box(n, Vector3(11, 0.06, 62), Vector3(0, 0.0, -67.5), Kit.ground("asphalt"), false)
	for k in 7:
		for s in [-1.0, 1.0]:
			Kit.palm(b.batch, Mason.world(n, Vector3(s * 8.5, 0, -40.0 - k * 9.5)), 10.0, k * 2 + 20 + int(s))
	for s in [-1.0, 1.0]:
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 9.0, 0, -44.0)), n.rotation.y - s * PI / 2)
	Mason.flag(n, Vector3(0, h + 5.0, -5.0), 8.0)
	Mason.light(n, Vector3(0, 4.2, -31.0), Color(1.0, 0.85, 0.6), 2.0, 18.0)


# Notre-Dame d'Afrique, the basilica on the hill above Bab El Oued: seen from
# the sea, the round apse and its half dome, the great dome on its drum
# behind, and the square bell tower at the back; ochre stone banded with
# friezes of blue tiles.
static func notre_dame(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()    # stone
	var ld := Mason.new()   # the lead of the domes
	var dk := Mason.new()
	var tl := Mason.new()
	dk.color = Mason.DARK
	var lead := Color(0.62, 0.68, 0.7)
	var band := Color(0.8, 0.7, 0.58)
	m.color = Color(0.92, 0.9, 0.86)
	m.slab(-17, 17, -5, 0.25, -27, 37)
	m.color = Color.WHITE
	# the nave and its aisles
	m.slab(-8, 8, 0, 16.0, -14, 24)
	m.slab(-12.5, 12.5, 0, 9.0, -11, 24)
	m.slab(-8.4, 8.4, 16.0, 16.6, -14.4, 24.4)
	for s in [-1.0, 1.0]:
		m.windows(dk, Vector3(s * 12.52, 0, 14.5), -s * PI / 2, 3, 5.0, 9.0, 0.16, 1.2, 3.6, "round", 3.0)
		m.windows(dk, Vector3(s * 8.02, 9.0, 14.5), -s * PI / 2, 3, 5.0, 7.0, 0.16, 1.1, 3.0, "round", 2.2)
		tl.box(Vector3(s * 12.56, 8.3, 6.5), Vector3(0.08, 0.8, 35.0))
		tl.box(Vector3(s * 8.06, 15.4, 5.0), Vector3(0.08, 0.8, 38.0))
		m.slab(s * 12.3, s * 12.9, 9.0, 9.4, -11.2, 24.2)
	m.color = band
	for y in [2.6, 5.2, 11.2, 13.4]:
		m.slab(-8.08, 8.08, y, y + 0.45, -14.08, 24.08)
		if y < 9.0:
			m.slab(-12.58, 12.58, y, y + 0.45, -11.08, 24.08)
	m.color = Color.WHITE
	# the apse towards the front, with two smaller ones beside it
	var ap := Vector3(0, 0, -14)
	m.lathe([Vector2(8.0, 0), Vector2(8.0, 12.6), Vector2(8.5, 12.9), Vector2(8.5, 13.6), Vector2(7.6, 13.6)], 12, ap, false, PI, PI)
	ld.color = lead
	ld.dome(ap + Vector3(0, 13.6, 0), 7.8, 5.6, "round", 12, 6, false, PI, PI)
	for k in 7:
		var a := PI + PI * (k + 0.5) / 7
		var d := Vector3(cos(a), 0, sin(a))
		dk.box(ap + d * 8.0 + Vector3(0, 8.2, 0), Vector3(1.0, 3.6, 0.2), -a + PI / 2)
		m.box(ap + d * 8.1 + Vector3(0, 10.25, 0), Vector3(1.5, 0.3, 0.3), -a + PI / 2)
		m.box(ap + d * 8.1 + Vector3(0, 6.2, 0), Vector3(1.5, 0.3, 0.3), -a + PI / 2)
	tl.lathe_u = 25.0
	tl.lathe([Vector2(8.06, 4.4), Vector2(8.06, 5.2)], 12, ap, false, PI, PI)
	tl.lathe([Vector2(8.06, 11.4), Vector2(8.06, 12.4)], 12, ap, false, PI, PI)
	for s in [-1.0, 1.0]:
		var sp := Vector3(s * 10.2, 0, -11)
		m.lathe([Vector2(4.0, 0), Vector2(4.0, 7.6), Vector2(4.3, 7.8), Vector2(4.3, 8.3), Vector2(3.6, 8.3)], 10, sp, false, PI, PI)
		ld.dome(sp + Vector3(0, 8.3, 0), 3.8, 2.8, "round", 10, 5, false, PI, PI)
		dk.box(sp + Vector3(0, 4.6, -4.0), Vector3(0.8, 2.6, 0.2))
		# the transept, each arm ending in an apse
		m.slab(s * 8.0, s * 14.0, 0, 13.0, -3, 9)
		var tp := Vector3(s * 14.0, 0, 3)
		m.lathe([Vector2(5.0, 0), Vector2(5.0, 10.4), Vector2(5.4, 10.6), Vector2(5.4, 11.2), Vector2(4.6, 11.2)], 10, tp, false, -PI / 2 if s > 0 else PI / 2, PI)
		ld.dome(tp + Vector3(0, 11.2, 0), 4.8, 3.6, "round", 10, 5, false, -PI / 2 if s > 0 else PI / 2, PI)
		for k in 3:
			var a := (-PI / 2 if s > 0 else PI / 2) + PI * (k + 1.0) / 4
			dk.box(tp + Vector3(cos(a), 0, sin(a)) * 5.0 + Vector3(0, 6.4, 0), Vector3(0.9, 3.2, 0.2), -a + PI / 2)
	# the great dome on its drum
	var dc := Vector3(0, 16.6, 3)
	m.lathe([Vector2(7.2, -1.0), Vector2(7.2, 7.4), Vector2(7.8, 7.7), Vector2(7.8, 8.4), Vector2(6.8, 8.4)], 16, dc, true)
	tl.lathe_u = 45.0
	tl.lathe([Vector2(7.26, 6.2), Vector2(7.26, 7.2)], 16, dc, true)
	for k in 16:
		var a := TAU * (k + 0.5) / 16
		dk.box(dc + Vector3(cos(a) * 7.1, 3.4, sin(a) * 7.1), Vector3(1.0, 3.6, 0.25), -a + PI / 2)
	ld.dome(dc + Vector3(0, 8.4, 0), 7.0, 8.6, "pointed", 20, 8)
	ld.ribs(dc + Vector3(0, 8.4, 0), 7.0, 8.6, "pointed", 16, 0.3, 0.12)
	ld.drum(dc + Vector3(0, 16.6, 0), 1.3, 2.4, 8)
	ld.dome(dc + Vector3(0, 19.0, 0), 1.5, 1.6, "pointed", 8, 4)
	ld.color = GOLD
	ld.box(dc + Vector3(0, 21.9, 0), Vector3(0.22, 2.8, 0.22))
	ld.box(dc + Vector3(0, 22.4, 0), Vector3(1.4, 0.22, 0.22))
	# the bell tower at the back
	var tc := Vector3(0, 0, 28)
	m.slab(-4, 4, 0, 34.0, 24, 32)
	m.color = band
	for y in [9.0, 16.0, 23.6]:
		m.slab(-4.1, 4.1, y, y + 0.5, 23.9, 32.1)
	m.color = Color.WHITE
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		m.windows(dk, tc + f * 4.14 + Vector3(0, 25.0, 0), yaw, 2, 3.4, 8.0, 0.14, 1.6, 5.4, "round", 1.0)
		m.window(dk, tc + f * 4.14 + Vector3(0, 11.0, 0), yaw, 4.0, 4.6, 0.14, 1.2, 3.0, "round", 0.8)
		tl.box(tc + f * 4.2 + Vector3(0, 33.2, 0), Vector3(8.2, 0.9, 0.08) if q % 2 == 0 else Vector3(0.08, 0.9, 8.2))
	m.slab(-4.6, 4.6, 34.0, 34.8, 23.4, 32.6)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m.taper(tc + Vector3(sx * 3.9, 34.8, sz * 3.9), Vector2(1.1, 1.1), Vector2(0.3, 0.3), 2.4)
	m.lathe([Vector2(3.4, 0), Vector2(3.4, 2.0), Vector2(3.7, 2.2), Vector2(3.7, 2.6), Vector2(3.0, 2.6)], 8, tc + Vector3(0, 34.8, 0), true, PI / 8)
	ld.color = lead
	ld.dome(tc + Vector3(0, 37.4, 0), 3.3, 4.2, "pointed", 12, 6)
	ld.color = GOLD
	ld.box(tc + Vector3(0, 42.8, 0), Vector3(0.2, 2.6, 0.2))
	ld.box(tc + Vector3(0, 43.2, 0), Vector3(1.2, 0.2, 0.2))
	dk.color = Color(0.3, 0.2, 0.12)
	dk.box(Vector3(0, 2.2, 32.02), Vector3(2.6, 4.4, 0.1))
	m.commit(n, Mason.flood("sandstone", Color(1.0, 0.93, 0.8), y0, y0 + 40.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.8, Vector3.ZERO, 0.6))
	ld.commit(n, Mason.paint(0.7, 0.1))
	dk.commit(n, Mason.paint(0.9))
	tl.commit(n, Mason.painted("mon_zellige", Vector2(1.0, 1.0), "self", 0.55))
	Kit.add_collision(n, Vector3(25, 16, 35), Vector3(0, 8, 6.5))
	Kit.add_collision(n, Vector3(8, 34, 8), Vector3(0, 17, 28))
	Kit.add_collision(n, Vector3(16, 13, 8), Vector3(0, 6.5, -17))
	Kit.add_collision(n, Vector3(38, 13, 12), Vector3(0, 6.5, 3))
	Mason.light(n, Vector3(0, 6.0, -26.0), Color(1.0, 0.85, 0.6), 1.6, 20.0)


# The port: stacks of containers, three gantry cranes with their booms out
# over the water at the front, a shed, and floodlights on masts.
static var _container: ArrayMesh


static func port(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var rnd := b.rnd
	if _container == null:
		var c := Mason.new()
		c.box(Vector3(0, 1.3, 0), Vector3(12.2, 2.6, 2.44))
		_container = c.st.commit()
	var colors := [Color("#c8343c"), Color("#2f6fb0"), Color("#e0a030"), Color("#3a8a5a"), Color("#e8e4da"), Color("#b0562a")]
	var paint := Mason.painted("mon_container", Vector2(2.6, 2.6), "", 0.0, false, 0.6)
	for row in 2:
		for i in 6:
			for j in 3:
				for k in rnd.randi_range(1, 3):
					var p := Vector3(-34.0 + i * 13.4, k * 2.6, -10.0 + j * 5.2 + row * 24.0)
					b.batch.add("container", _container, paint, n.transform * Transform3D(Basis.IDENTITY, p), colors[rnd.randi() % colors.size()])
			Kit.add_collision(n, Vector3(12.4, 7.8, 13.0), Vector3(-34.0 + i * 13.4, 3.9, -4.8 + row * 24.0))
	# the cranes
	var st := Mason.new()  # steel, red
	var wh := Mason.new()  # machine houses, white
	var gl := Mason.new()
	var lampm := Mason.new()
	st.color = Color(0.78, 0.2, 0.16)
	wh.color = Color(0.92, 0.92, 0.9)
	for c in 3:
		var x := -30.0 + c * 30.0
		for sx in [-1.0, 1.0]:
			for z in [-30.0, -44.0]:
				st.box(Vector3(x + sx * 7.0, 15.0, z), Vector3(1.3, 30.0, 1.3))
				Kit.add_collision(n, Vector3(1.6, 30, 1.6), Vector3(x + sx * 7.0, 15.0, z))
				st.box(Vector3(x + sx * 7.0, 0.8, z), Vector3(2.4, 1.6, 3.4))
			st.box(Vector3(x + sx * 7.0, 12.0, -37.0), Vector3(1.0, 1.0, 14.0))
			st.box(Vector3(x + sx * 7.0, 29.4, -37.0), Vector3(1.2, 1.4, 15.2))
			st.tube([Vector3(x + sx * 7.0, 12.5, -30.0), Vector3(x + sx * 7.0, 29.0, -44.0)], 0.3, 4)
			# the boom's two girders, out over the water, and the back reach
			st.box(Vector3(x + sx * 2.0, 31.0, -47.0), Vector3(0.9, 1.6, 62.0))
			st.tube([Vector3(x + sx * 1.0, 46.0, -43.0), Vector3(x + sx * 2.0, 31.8, -76.0)], 0.18, 4)
			st.tube([Vector3(x + sx * 1.0, 46.0, -43.0), Vector3(x + sx * 2.0, 31.8, -60.0)], 0.18, 4)
			st.tube([Vector3(x + sx * 1.0, 46.0, -43.0), Vector3(x + sx * 2.0, 31.8, -18.0)], 0.18, 4)
			st.tube([Vector3(x + sx * 7.0, 30.0, -44.0), Vector3(x + sx * 1.0, 46.0, -43.0)], 0.35, 4)
			st.tube([Vector3(x + sx * 7.0, 30.0, -30.0), Vector3(x + sx * 1.0, 46.0, -43.0)], 0.3, 4)
		for z in [-30.0, -44.0]:
			st.box(Vector3(x, 29.4, z), Vector3(14.0, 1.4, 1.2))
			st.box(Vector3(x, 12.0, z), Vector3(14.0, 1.0, 1.0))
		for z in [-77.0, -62.0, -47.0, -18.0]:
			st.box(Vector3(x, 31.0, z), Vector3(4.6, 0.6, 0.6))
		st.box(Vector3(x, 46.3, -43.0), Vector3(3.0, 0.8, 1.0))
		wh.box(Vector3(x, 34.4, -27.0), Vector3(6.4, 5.0, 12.0))
		wh.box(Vector3(x, 28.6, -58.0), Vector3(2.6, 2.4, 3.0))
		gl.box(Vector3(x, 28.5, -59.55), Vector3(2.0, 1.2, 0.1))
		lampm.box(Vector3(x, 47.0, -43.0), Vector3(0.5, 0.6, 0.5))
		wh.tube([Vector3(x, 30.2, -58.0), Vector3(x, 14.0, -58.0)], 0.06, 3)
		st.box(Vector3(x, 13.0, -58.0), Vector3(2.4, 0.5, 6.0))
	# a shed with a pitched roof at the back, bollards along the quay
	wh.color = Color(0.86, 0.84, 0.78)
	wh.slab(-44, 4, 0, 7.0, 44, 58)
	st.color = Color(0.5, 0.3, 0.24)
	st.quad(Vector3(-45, 7.0, 43), Vector3(5, 7.0, 43), Vector3(5, 10.0, 51), Vector3(-45, 10.0, 51), Vector3(0, 1, -1))
	st.quad(Vector3(-45, 7.0, 59), Vector3(5, 7.0, 59), Vector3(5, 10.0, 51), Vector3(-45, 10.0, 51), Vector3(0, 1, 1))
	for s in [-1.0, 1.0]:
		wh.tri(Vector3(-20 + s * 24, 7.0, 44), Vector3(-20 + s * 24, 7.0, 58), Vector3(-20 + s * 24, 10.0, 51), Vector3(s, 0, 0))
	Kit.add_collision(n, Vector3(48, 8, 14), Vector3(-20, 4, 51))
	for k in 9:
		wh.color = Color(0.2, 0.2, 0.22)
		wh.drum(Vector3(-44.0 + k * 11.0, 0, -62.0), 0.35, 0.7, 6)
	# floodlight masts
	for s in [-1.0, 1.0]:
		var p := Vector3(s * 46.0, 0, 8.0)
		wh.color = Color(0.7, 0.72, 0.74)
		wh.lathe([Vector2(0.4, 0), Vector2(0.18, 26.0), Vector2(0, 26.0)], 6, p)
		wh.box(p + Vector3(0, 26.0, 0), Vector3(3.6, 0.3, 0.6))
		lampm.box(p + Vector3(-s * 0.2, 25.6, 0), Vector3(3.2, 0.5, 0.5))
		Kit.add_collision(n, Vector3(0.9, 26, 0.9), p + Vector3(0, 13, 0))
		Mason.light(n, p + Vector3(-s * 3.0, 24.0, 0), Color(1.0, 0.9, 0.7), 5.0, 55.0, p + Vector3(-s * 30.0, 0, 0), 55.0)
	st.commit(n, Mason.paint(0.55, 0.3))
	wh.commit(n, Mason.paint(0.7, 0.0))
	gl.commit(n, Kit.glow(Color(1.0, 0.85, 0.6), 2.5, Color(0.15, 0.2, 0.25)))
	lampm.commit(n, Kit.glow(Color(1.0, 0.92, 0.75), 6.0, Color(0.9, 0.9, 0.85)))


# An alley of the Casbah, a set piece: from the landmark's origin a stepped,
# cobbled lane `width` (4) m wide goes `length` (70) m towards -Z, down by
# `drop` (18) m, between old whitewashed and stone houses of two or three
# floors: studded doors, small windows, upper floors that lean out on wooden
# poles, awnings, arches across the lane, lanterns. It ends open at the
# bottom, so the sea shows there. The houses' outer walls go down to the
# ground the builder gives (height_at).
static func casbah_alley(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var length: float = lm.get("length", 70.0)
	var drop: float = lm.get("drop", 18.0)
	var width: float = lm.get("width", 4.0)
	var rnd := b.rnd
	var hw := width / 2
	var ww := Mason.new()   # whitewashed walls
	var sb := Mason.new()   # walls of rough stone
	var cb := Mason.new()   # cobbles
	var dk := Mason.new()   # openings, wood, iron
	var dr := Mason.new()   # doors
	var aw := Mason.new()   # awnings
	var gl := Mason.new()   # lanterns
	var slope := drop / length
	# the lane: long sloping steps with low risers
	var count := maxi(4, int(round(length / 1.75)))
	var run := length / count
	var rise := 0.12
	for i in count:
		var z0 := -i * run
		var ya := -i * drop / count
		var yb := ya - (drop / count - rise)
		cb.color = Color(1.0, 0.98, 0.94)
		cb.quad(Vector3(-hw - 0.3, ya, z0), Vector3(hw + 0.3, ya, z0), Vector3(hw + 0.3, yb, z0 - run), Vector3(-hw - 0.3, yb, z0 - run), Vector3.UP)
		cb.color = Color(1.1, 1.08, 1.02)
		cb.quad(Vector3(-hw - 0.3, yb, z0 - run), Vector3(hw + 0.3, yb, z0 - run), Vector3(hw + 0.3, yb - rise, z0 - run), Vector3(-hw - 0.3, yb - rise, z0 - run), Vector3.FORWARD)
		cb.quad(Vector3(-0.22, ya + 0.012, z0), Vector3(0.22, ya + 0.012, z0), Vector3(0.22, yb + 0.012, z0 - run), Vector3(-0.22, yb + 0.012, z0 - run), Vector3.UP)
	cb.color = Color(1.0, 0.98, 0.94)
	cb.slab(-hw - 3.0, hw + 3.0, -0.5, 0.0, 0.0, 5.0)
	cb.slab(-hw - 3.0, hw + 3.0, -drop - 0.5, -drop, -length - 5.0, -length)
	Mason.ramp(n, Vector3(0, -drop - 0.05, -length), Vector3(0, -0.05, 0), width + 1.0, 1.0)
	Kit.add_collision(n, Vector3(width + 6.0, 1.0, 5.0), Vector3(0, -0.5, 2.5))
	Kit.add_collision(n, Vector3(width + 6.0, 1.0, 5.0), Vector3(0, -drop - 0.5, -length - 2.5))
	# the houses, both sides
	var tints := [Color(1.0, 1.0, 0.98), Color(0.98, 0.95, 0.88), Color(0.9, 0.94, 1.0), Color(1.0, 0.97, 0.92)]
	var blues := [Color(0.25, 0.5, 0.75), Color(0.2, 0.42, 0.66), Color(0.3, 0.62, 0.66)]
	var lanterns := 0
	for s in [-1.0, 1.0]:
		var z := 3.0
		var index := 0
		while z > -length - 2.0:
			var front := rnd.randf_range(6.0, 10.0)
			var z1 := maxf(z - front, -length - 2.0)
			if z1 < -length + 2.0:
				z1 = -length - 2.0
			var floors := rnd.randi_range(2, 3)
			var ya := minf(0.0, z * slope)       # the lane at the house's upper end
			var yb := maxf(-drop, minf(0.0, z1 * slope))  # and at its lower end
			var top := ya + floors * 2.9 + rnd.randf_range(0.4, 1.2)
			var deep := rnd.randf_range(6.0, 8.5)
			var base := yb - 1.0
			for corner in [Vector2(s * (hw + deep), z), Vector2(s * (hw + deep), z1), Vector2(s * hw, z1)]:
				base = minf(base, Mason.ground(b, n, corner.x, corner.y) - 0.6)
			base = maxf(base, yb - 40.0)
			var stone := rnd.randf() < 0.42
			var w: Mason = sb if stone else ww
			w.color = Color(1.0, 0.96, 0.9) * rnd.randf_range(0.9, 1.05) if stone else tints[rnd.randi() % tints.size()]
			w.slab(s * hw, s * (hw + deep), base, top, z1, z)
			w.slab(s * (hw - 0.06), s * (hw + deep + 0.1), top, top + 0.25, z1 - 0.05, z + 0.05)
			Kit.add_collision(n, Vector3(deep, top - base, z - z1), Vector3(s * (hw + deep / 2), (top + base) / 2, (z + z1) / 2))
			var face := Vector3(-s, 0, 0)       # out of the wall, into the lane
			var along := Vector3(0, 0, s)       # to the right, seen from the lane
			var blue: Color = blues[rnd.randi() % blues.size()]
			# a painted band along the foot of whitewashed walls
			if not stone and rnd.randf() < 0.7:
				ww.color = blue
				ww.quad(Vector3(s * (hw - 0.03), ya - 0.1, z), Vector3(s * (hw - 0.03), yb - 0.1, z1), Vector3(s * (hw - 0.03), yb + 1.25, z1), Vector3(s * (hw - 0.03), ya + 1.25, z), face)
			# the door, on a stone step
			var zd := lerpf(z, z1, rnd.randf_range(0.55, 0.8))
			if zd < -1.0 and zd > -length + 1.0:
				var yd := zd * slope + 0.12
				dr.picture(Vector3(s * (hw - 0.05), yd, zd) - along * 0.7, along * 1.4, Vector3(0, 2.9, 0), Rect2(0.08, 0.1, 0.84, 0.9))
				ww.color = Color(0.8, 0.78, 0.74)
				ww.box(Vector3(s * (hw - 0.3), yd - 0.3, zd), Vector3(0.6, 0.6, 2.0))
			# small windows upstairs
			for k in rnd.randi_range(1, 3):
				var zw := lerpf(z, z1, (k + 0.5) / 3.0 + rnd.randf_range(-0.08, 0.08))
				var yw := top - 1.9 - (2.9 if k % 2 == 1 and floors > 2 else 0.0)
				ww.color = blue if rnd.randf() < 0.6 else Color(0.95, 0.94, 0.9)
				ww.box(Vector3(s * (hw - 0.03), yw, zw), Vector3(0.12, 1.15, 0.95))
				dk.color = Mason.DARK
				dk.box(Vector3(s * (hw - 0.05), yw, zw), Vector3(0.14, 0.85, 0.65))
				dk.color = Color(0.2, 0.17, 0.14)
				for bar in 3:
					dk.box(Vector3(s * (hw - 0.14), yw, zw + (bar - 1) * 0.2), Vector3(0.03, 0.85, 0.03))
				ww.color = Color(0.9, 0.88, 0.84)
				ww.box(Vector3(s * (hw - 0.12), yw - 0.62, zw), Vector3(0.28, 0.1, 1.1))
			# the top floor leaning out over the lane on wooden poles
			if floors == 3 and z - z1 > 6.5 and index % 2 == 0:
				var za := z - 0.8
				var zb := z1 + 0.8
				var oy := top - 3.0
				w.slab(s * (hw - 0.75), s * hw, oy, top, zb, za)
				dk.color = Color(0.3, 0.2, 0.12)
				var poles := maxi(2, int((za - zb) / 1.3))
				for p in poles + 1:
					var zp := lerpf(za - 0.15, zb + 0.15, float(p) / poles)
					dk.tube([Vector3(s * (hw - 0.02), oy - 1.3, zp), Vector3(s * (hw - 0.68), oy + 0.02, zp)], 0.06, 5)
				dk.box(Vector3(s * (hw - 0.64), oy - 0.06, (za + zb) / 2), Vector3(0.14, 0.14, za - zb))
				ww.color = blue
				ww.box(Vector3(s * (hw - 0.78), oy + 1.5, (za + zb) / 2), Vector3(0.1, 1.1, 0.9))
				dk.color = Mason.DARK
				dk.box(Vector3(s * (hw - 0.8), oy + 1.5, (za + zb) / 2), Vector3(0.1, 0.8, 0.6))
			# or an awning over the door
			elif rnd.randf() < 0.55 and zd < -2.0 and zd > -length + 3.0:
				var yaw_y := zd * slope + 3.5
				var colors := [Color(0.72, 0.2, 0.2), Color(0.25, 0.45, 0.3), Color(0.85, 0.75, 0.55), Color(0.3, 0.4, 0.6)]
				aw.color = colors[rnd.randi() % colors.size()]
				var o := Vector3(s * (hw - 0.02), yaw_y, zd) - along * 1.2
				aw.picture(o + face * 1.25 - Vector3(0, 0.55, 0), along * 2.4, -face * 1.25 + Vector3(0, 0.55, 0))
				dk.color = Color(0.3, 0.2, 0.12)
				for e in [0.05, 2.35]:
					dk.tube([o + along * e - Vector3(0, 1.3, 0), o + along * e + face * 1.25 - Vector3(0, 0.55, 0)], 0.035, 4)
			# a lantern on its bracket
			if index % 2 == (0 if s > 0 else 1) and z1 > -length:
				var zl := (z + z1) / 2 + 0.6
				var yl := zl * slope + 3.4
				dk.color = Color(0.12, 0.12, 0.12)
				dk.tube([Vector3(s * hw, yl + 0.5, zl), Vector3(s * (hw - 0.55), yl + 0.5, zl), Vector3(s * (hw - 0.55), yl + 0.25, zl)], 0.025, 4)
				dk.box(Vector3(s * (hw - 0.55), yl + 0.28, zl), Vector3(0.3, 0.05, 0.3))
				gl.box(Vector3(s * (hw - 0.55), yl + 0.08, zl), Vector3(0.22, 0.34, 0.22))
				if lanterns < 4 and index % 4 < 2:
					Mason.light(n, Vector3(s * (hw - 0.7), yl, zl), Color(1.0, 0.75, 0.42), 1.6, 9.0)
					lanterns += 1
			z = z1
			index += 1
	# arches across the lane; the middle one is a covered passage with a room over it
	var spots := [0.4, 0.62, 0.84]
	for k in 3:
		var za: float = -length * spots[k]
		var ya := za * slope
		var deep := 4.2 if k == 1 else 0.7
		var w: Mason = ww if k == 1 else sb
		w.color = Color(1.0, 0.97, 0.92)
		w.arch(Vector3(0, ya - deep * slope - 0.3, za), 0.0, width, 6.6 + deep * slope, deep, width - 1.1, 4.3 + deep * slope, "horseshoe" if k != 1 else "round", 0.0, true, 14)
		if k == 1:
			w.slab(-hw, hw, ya + 6.3, ya + 8.4, za, za + deep)
			ww.color = blues[0]
			ww.box(Vector3(0, ya + 7.2, za - 0.02), Vector3(0.9, 1.1, 0.1))
			dk.color = Mason.DARK
			dk.box(Vector3(0, ya + 7.2, za - 0.05), Vector3(0.6, 0.8, 0.1))
		for s in [-1.0, 1.0]:
			Kit.add_collision(n, Vector3(0.55, 6.0, deep), Vector3(s * (hw - 0.27), ya + 2.7, za + deep / 2))
	# beams and a string of lights across, a flag
	dk.color = Color(0.3, 0.2, 0.12)
	for t in [0.2, 0.5, 0.72]:
		var zb: float = -length * t
		dk.tube([Vector3(-hw, zb * slope + 4.6, zb), Vector3(hw, zb * slope + 4.75, zb)], 0.07, 5)
	var zg := -length * 0.9
	Mason.garland(b.batch, Mason.world(n, Vector3(-hw, zg * slope + 4.4, zg)), Mason.world(n, Vector3(hw, zg * slope + 4.4, zg - 3.0)), 0.5, 0.45, 0.12)
	Mason.flag(n, Vector3(hw - 0.02, -length * 0.3 * slope + 4.4, -length * 0.3), 1.7, PI / 2, true)
	var warm := Color(1.0, 0.8, 0.52)
	ww.commit(n, Mason.flood("whitewash", Color(1.0, 0.99, 0.96), y0 - drop, y0 + 10.0, warm, warm, warm, 0.22, Vector3.ZERO, 1.0))
	sb.commit(n, Mason.flood("stone_bricks", Color(1.12, 1.06, 0.96), y0 - drop, y0 + 10.0, warm, warm, warm, 0.25, Vector3.ZERO, 1.0))
	cb.commit(n, Mason.flood("cobble", Color(1.0, 0.97, 0.92), y0 - drop, y0 + 10.0, warm, warm, warm, 0.2, Vector3.ZERO, 1.0))
	dk.commit(n, Mason.paint(0.85))
	dr.commit(n, Mason.painted("casbah_door", Vector2.ONE, "self", 0.2))
	aw.commit(n, Mason.painted("awning", Vector2.ONE, "", 0.0, true, 0.9))
	gl.commit(n, Kit.glow(Color(1.0, 0.72, 0.36), 5.0, Color(0.95, 0.85, 0.6)))
	b.groups.append(Mason.world(n, Vector3(0.6, -drop * 0.5, -length * 0.5)))
