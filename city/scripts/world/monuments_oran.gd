# The monuments of Oran: the Hôtel de Ville and its two lions, the theatre on
# the Place du 1er Novembre, the column in the middle of the place, Santa
# Cruz (the fort on the summit, the chapel below it), the glass towers, and a
# record shop for a street corner. Each faces -Z and is lit at night.
class_name MonumentsOran

const CREAM := Color(1.0, 0.93, 0.78)
const SLATE := Color(0.3, 0.33, 0.38)
const GOLD := Color(0.86, 0.66, 0.24)


# The Hôtel de Ville: a cream palace on a high base. Wide stairs between two
# bronze lions go up to three arched doors; above them tall windows between
# columns, the clock under its pediment and a little lantern; wings with
# arched windows and a balustrade, a slate-roofed pavilion at each end.
static func hotel_de_ville(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()    # stone
	var sl := Mason.new()   # slate and zinc, bronze
	var dk := Mason.new()
	var gw := Mason.new()   # lit windows
	var ck := Mason.new()
	var dr := Mason.new()
	dk.color = Mason.DARK
	# the base, the body and its two floors
	m.color = Color(0.9, 0.88, 0.84)
	m.slab(-25.3, 25.3, 0, 2.0, -9.3, 11.3)
	m.color = Color.WHITE
	m.slab(-25, 25, 2.0, 16.5, -9, 11)
	m.slab(-25.2, 25.2, 8.5, 8.9, -9.3, 11.2)
	m.slab(-25.5, 25.5, 15.5, 16.5, -9.6, 11.5)
	for s in [-1.0, 1.0]:
		# the wings: three bays of arched windows on each floor, pilasters between
		m.windows(dk, Vector3(s * 13.0, 2.0, -9.2), 0.0, 3, 3.4, 6.5, 0.2, 1.7, 4.3, "round", 1.0)
		m.windows(gw if s > 0 else dk, Vector3(s * 13.0, 8.9, -9.2), 0.0, 3, 3.4, 6.6, 0.2, 1.6, 4.8, "round", 0.9)
		for k in 4:
			m.box(Vector3(s * (7.9 + k * 3.4), 12.2, -9.32), Vector3(0.5, 6.6, 0.25))
			m.box(Vector3(s * (7.9 + k * 3.4), 15.3, -9.36), Vector3(0.8, 0.4, 0.34))
		for k in 3:
			m.box(Vector3(s * (9.6 + k * 3.4), 9.0, -9.75), Vector3(2.4, 0.2, 0.9))
			m.balustrade(Vector3(s * (9.6 + k * 3.4) - 1.1, 9.1, -10.1), Vector3(s * (9.6 + k * 3.4) + 1.1, 9.1, -10.1), 0.9, 0.36)
		m.balustrade(Vector3(s * 8.2, 16.5, -9.4), Vector3(s * 18.0, 16.5, -9.4), 1.0, 0.5)
		# the end pavilions under their slate roofs
		m.slab(s * 18.0, s * 25.4, 2.0, 17.2, -10.2, -9)
		m.window(dk, Vector3(s * 21.7, 2.0, -10.4), 0.0, 5.0, 6.5, 0.2, 2.0, 4.6, "round", 1.0)
		m.window(dk, Vector3(s * 21.7, 8.9, -10.4), 0.0, 5.0, 6.6, 0.2, 2.0, 5.0, "round", 0.9)
		m.box(Vector3(s * 21.7, 9.0, -10.95), Vector3(3.2, 0.2, 0.9))
		m.balustrade(Vector3(s * 21.7 - 1.5, 9.1, -11.3), Vector3(s * 21.7 + 1.5, 9.1, -11.3), 0.9, 0.36)
		m.slab(s * 17.8, s * 25.7, 17.2, 17.9, -10.5, 11.5)
		sl.color = SLATE
		sl.taper(Vector3(s * 21.7, 17.9, 0.5), Vector2(7.6, 21.6), Vector2(4.6, 17.0), 4.2)
		sl.box(Vector3(s * 21.7, 22.2, 0.5), Vector3(4.9, 0.25, 17.3))
		m.box(Vector3(s * 21.7, 19.6, -10.0), Vector3(2.2, 2.6, 1.4))
		dk.box(Vector3(s * 21.7, 19.7, -10.72), Vector3(1.2, 1.5, 0.1))
		# the sides
		m.windows(dk, Vector3(s * 25.02, 2.0, 1.0), -s * PI / 2, 5, 3.9, 6.5, 0.18, 1.7, 4.3, "round", 1.0)
		m.windows(dk, Vector3(s * 25.02, 8.9, 1.0), -s * PI / 2, 5, 3.9, 6.6, 0.18, 1.6, 4.8, "round", 0.9)
	sl.color = SLATE
	sl.taper(Vector3(0, 16.5, 1.0), Vector2(36.0, 19.0), Vector2(30.0, 9.0), 2.6)
	# the middle: three doors, three great windows between columns, the clock
	m.slab(-8.5, 8.5, 2.0, 17.5, -11.5, -9)
	m.arcade(Vector3(0, 2.0, -11.5), 0.0, 3, 5.4, 6.5, 1.1, 3.2, 5.6, "round", 0.0, false, 16)
	for k in 3:
		var x := (k - 1) * 5.4
		dr.picture(Vector3(x + 1.6, 2.0, -10.38), Vector3(-3.2, 0, 0), Vector3(0, 5.2, 0))
		dk.box(Vector3(x, 4.8, -10.35), Vector3(3.6, 5.6, 0.1))
		m.window(gw, Vector3(x, 8.9, -11.72), 0.0, 5.4, 6.6, 0.22, 2.5, 5.6, "round", 0.5, 14)
	m.slab(-8.7, 8.7, 8.5, 8.9, -12.5, -9)
	m.balustrade(Vector3(-8.5, 8.9, -12.3), Vector3(8.5, 8.9, -12.3), 0.95, 0.45)
	for k in 4:
		var x := (k - 1.5) * 5.4
		for d in [-0.5, 0.5]:
			m.column(Vector3(x + d, 8.9, -12.0), 6.4, 0.24)
	m.slab(-8.9, 8.9, 15.3, 16.3, -12.6, -9)
	m.slab(-9.2, 9.2, 16.3, 16.7, -12.9, -9)
	m.slab(-8.5, 8.5, 16.7, 18.0, -11.5, -9)
	m.slab(-3.4, 3.4, 18.0, 21.6, -11.8, -9.6)
	ck.picture(Vector3(1.3, 18.5, -11.83), Vector3(-2.6, 0, 0), Vector3(0, 2.6, 0))
	m.slab(-3.8, 3.8, 21.6, 22.0, -12.1, -9.4)
	m.tri(Vector3(-3.8, 22.0, -12.0), Vector3(3.8, 22.0, -12.0), Vector3(0, 23.8, -12.0), Vector3.FORWARD)
	m.quad(Vector3(-3.8, 22.0, -12.0), Vector3(0, 23.8, -12.0), Vector3(0, 23.8, -9.5), Vector3(-3.8, 22.0, -9.5), Vector3(-1, 2, 0))
	m.quad(Vector3(3.8, 22.0, -12.0), Vector3(0, 23.8, -12.0), Vector3(0, 23.8, -9.5), Vector3(3.8, 22.0, -9.5), Vector3(1, 2, 0))
	m.tri(Vector3(-3.8, 22.0, -9.5), Vector3(3.8, 22.0, -9.5), Vector3(0, 23.8, -9.5), Vector3.BACK)
	for s in [-1.0, 1.0]:
		m.color = Color(0.96, 0.95, 0.9)
		m.figure(Vector3(s * 5.6, 18.0, -10.6), 2.6, 0.0)
		m.color = Color.WHITE
		m.taper(Vector3(s * 7.9, 18.0, -10.9), Vector2(0.9, 0.9), Vector2(0.5, 0.5), 1.8)
	# the lantern on the roof
	var lc := Vector3(0, 19.0, -5.5)
	m.slab(-2.2, 2.2, 16.5, 21.0, -7.7, -3.3)
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		m.arch(lc + f * 1.9 + Vector3(0, 2.0, 0), yaw, 3.8, 4.0, 0.4, 1.8, 3.2, "round", 0.3, true, 10)
	m.slab(-2.3, 2.3, 25.0, 25.5, -7.8, -3.2)
	sl.dome(lc + Vector3(0, 6.5, 0), 2.1, 2.6, "pointed", 12, 6)
	sl.color = GOLD
	sl.finial(lc + Vector3(0, 9.0, 0), 1.8)
	# the stairs and the two lions
	m.stairs(Vector3(0, 0, -17.6), 0.0, 17.0, 12, 2.0 / 12.0, 0.5, 6.2)
	sl.color = Mason.BRONZE
	for s in [-1.0, 1.0]:
		m.slab(s * 8.5, s * 11.1, 0, 2.6, -17.6, -13.0)
		m.slab(s * 8.3, s * 11.3, 2.6, 2.9, -17.8, -12.8)
		sl.lion(Vector3(s * 9.8, 2.9, -15.3), 3.6, 0.0)
		Kit.add_collision(n, Vector3(2.8, 5, 4.8), Vector3(s * 9.8, 2.5, -15.3))
		Kit.add_collision(n, Vector3(7.6, 17, 2), Vector3(s * 21.7, 8.5, -10))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 14.0, 0, -15.0)), n.rotation.y + PI)
		Kit.palm(b.batch, Mason.world(n, Vector3(s * 20.0, 0, -15.5)), 9.5, 31 + int(s))
		Mason.flag(n, Vector3(s * 2.7, 9.6, -12.4), 2.4, 0.0, true)
	var front := n.transform.basis * Vector3(0, -0.25, -1)
	m.commit(n, Mason.flood("stucco", CREAM, y0, y0 + 26.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.8, front, 0.6))
	sl.commit(n, Mason.paint(0.5, 0.3))
	dk.commit(n, Mason.paint(0.9))
	gw.commit(n, Kit.glow(Color(1.0, 0.8, 0.5), 2.2, Color(0.14, 0.14, 0.16)))
	ck.commit(n, Mason.painted("mon_clock", Vector2.ONE, "night", 2.0))
	dr.commit(n, Mason.painted("door", Vector2.ONE, "self", 0.4))
	Kit.add_collision(n, Vector3(50, 17, 20), Vector3(0, 8.5, 1))
	Kit.add_collision(n, Vector3(17, 2, 2.5), Vector3(0, 1, -10.2))
	for k in 4:
		Kit.add_collision(n, Vector3(2.0, 6.5, 1.1), Vector3((k - 1.5) * 5.4, 5.2, -10.95))
	Mason.ramp(n, Vector3(0, 0, -17.6), Vector3(0, 2.0, -11.6), 17.0)
	Mason.garland(b.batch, Mason.world(n, Vector3(-25, 16.4, -9.8)), Mason.world(n, Vector3(-8.7, 16.4, -9.8)), 0.6)
	Mason.garland(b.batch, Mason.world(n, Vector3(8.7, 16.4, -9.8)), Mason.world(n, Vector3(25, 16.4, -9.8)), 0.6)
	Mason.flag(n, Vector3(0, 23.8, -10.6), 5.0)
	Mason.light(n, Vector3(0, 5.0, -14.5), Color(1.0, 0.82, 0.55), 1.8, 16.0)
	b.groups.append(Mason.world(n, Vector3(5, 0, -21)))


# The theatre (the opera) of the Place du 1er Novembre: an ornate cream
# front. Steps and three doors; above, a loggia of three great arches between
# columns; a balustrade with statues on top; and at each side a tower ending
# in an open belvedere under a ribbed dome.
static func opera(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var sl := Mason.new()
	var dk := Mason.new()
	var gw := Mason.new()
	var dr := Mason.new()
	var cv := Mason.new()
	dk.color = Mason.DARK
	var joint := Color(0.74, 0.7, 0.62)
	# the house behind, and the stage's tall box at the back
	m.slab(-16, 16, 0, 16.0, -9, 16)
	m.slab(-10, 10, 16.0, 22.0, 4, 16)
	m.slab(-16.3, 16.3, 15.2, 16.0, -9.3, 16.3)
	m.slab(-10.3, 10.3, 21.4, 22.0, 3.7, 16.3)
	sl.color = SLATE
	sl.taper(Vector3(0, 16.0, -2.5), Vector2(31.0, 12.0), Vector2(26.0, 4.0), 2.2)
	for s in [-1.0, 1.0]:
		m.windows(dk, Vector3(s * 16.02, 0, 3.5), -s * PI / 2, 5, 4.6, 8.0, 0.18, 1.6, 4.2, "round", 2.2)
		m.windows(dk, Vector3(s * 16.02, 8.0, 3.5), -s * PI / 2, 5, 4.6, 7.2, 0.18, 1.6, 4.4, "round", 1.2)
	# the front between the towers: steps, three doors, the loggia
	m.stairs(Vector3(0, 0, -15.6), 0.0, 20.0, 6, 0.2, 0.45, 3.6)
	m.slab(-9, 9, 0, 1.2, -12.9, -9)
	m.slab(-9, 9, 1.2, 7.0, -11.5, -9)
	m.color = joint
	for k in 6:
		m.slab(-9.02, 9.02, 1.9 + k * 0.8, 1.96 + k * 0.8, -11.54, -9)
	m.color = Color.WHITE
	for k in 3:
		var x := (k - 1) * 6.0
		dk.box(Vector3(x, 3.7, -11.5), Vector3(3.0, 5.0, 0.12))
		dr.picture(Vector3(x + 1.3, 1.2, -11.58), Vector3(-2.6, 0, 0), Vector3(0, 4.4, 0))
		m.box(Vector3(x, 6.45, -11.75), Vector3(3.8, 0.35, 0.6))
	m.slab(-9.3, 9.3, 7.0, 7.5, -12.6, -9)
	m.balustrade(Vector3(-9.0, 7.5, -12.35), Vector3(9.0, 7.5, -12.35), 0.95, 0.42)
	m.arcade(Vector3(0, 7.5, -11.6), 0.0, 3, 6.0, 7.7, 0.9, 4.0, 6.8, "round", 0.0, false, 18)
	gw.backdrop(Vector3(0, 7.5, -11.6), 0.0, 18.0, 7.7, 1.9)
	for k in 3:
		# the windows' bars, seen against the light
		var x := (k - 1) * 6.0
		dk.box(Vector3(x, 10.6, -9.72), Vector3(4.2, 0.12, 0.06))
		for d in [-1.0, 0.0, 1.0]:
			dk.box(Vector3(x + d * 1.1, 10.9, -9.72), Vector3(0.1, 6.6, 0.06))
		cv.box(Vector3(x, 14.6, -11.64), Vector3(1.6, 1.0, 0.06))
	for k in 4:
		var x := (k - 1.5) * 6.0
		for d in [-0.55, 0.55]:
			m.column(Vector3(x + d, 7.5, -12.0), 6.6, 0.26)
		m.box(Vector3(x, 14.5, -11.95), Vector3(2.0, 0.7, 1.0))
	m.slab(-9.4, 9.4, 15.2, 16.2, -12.6, -9)
	m.slab(-9.7, 9.7, 16.2, 16.6, -12.9, -9)
	m.balustrade(Vector3(-9.0, 16.6, -12.3), Vector3(-3.0, 16.6, -12.3), 1.0, 0.45)
	m.balustrade(Vector3(3.0, 16.6, -12.3), Vector3(9.0, 16.6, -12.3), 1.0, 0.45)
	# the statues over the middle
	m.slab(-3.0, 3.0, 16.6, 18.4, -12.6, -10.6)
	cv.box(Vector3(0, 17.5, -12.63), Vector3(4.6, 1.3, 0.06))
	m.color = Color(0.97, 0.96, 0.92)
	m.figure(Vector3(0, 18.4, -11.6), 3.4, 0.0, true, true)
	m.figure(Vector3(-2.0, 18.4, -11.7), 2.2, 0.35)
	m.figure(Vector3(2.0, 18.4, -11.7), 2.2, -0.35)
	m.color = Color.WHITE
	# the two towers
	for s in [-1.0, 1.0]:
		var cx: float = s * 12.6
		var tc := Vector3(cx, 0, -10.2)
		m.slab(cx - 3.6, cx + 3.6, 0, 17.4, -13.8, -6.6)
		for face in [[0.0, tc + Vector3(0, 0, -3.6)], [-s * PI / 2, tc + Vector3(s * 3.6, 0, 0)]]:
			var yaw: float = face[0]
			var f := Vector3(-sin(yaw), 0, -cos(yaw))
			var o: Vector3 = (face[1] as Vector3) + f * 0.2
			m.window(dk, o + Vector3(0, 0.6, 0), yaw, 4.4, 6.2, 0.2, 1.8, 4.0, "round", 1.2)
			m.window(dk, o + Vector3(0, 7.5, 0), yaw, 4.4, 7.6, 0.2, 2.0, 5.4, "round", 0.9)
			m.box(o + f * 0.45 + Vector3(0, 7.55, 0), Vector3(3.2, 0.25, 0.9) if yaw == 0.0 else Vector3(0.9, 0.25, 3.2))
			cv.box(o + f * 0.03 + Vector3(0, 15.9, 0), Vector3(4.6, 1.1, 0.06) if yaw == 0.0 else Vector3(0.06, 1.1, 4.6))
		m.slab(cx - 4.1, cx + 4.1, 17.4, 18.3, -14.3, -6.1)
		# the belvedere: an arch on each side between corner piers
		for q in 4:
			var yaw := q * PI / 2
			var f := Vector3(-sin(yaw), 0, -cos(yaw))
			m.arch(tc + f * 3.0 + Vector3(0, 18.3, 0), yaw, 6.0, 5.6, 0.7, 2.6, 4.4, "round", 0.5, true, 12)
			m.balustrade(tc + f * 3.5 + Vector3.UP.cross(f) * -1.2 + Vector3(0, 18.3, 0), tc + f * 3.5 + Vector3.UP.cross(f) * 1.2 + Vector3(0, 18.3, 0), 0.9, 0.4)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				m.column(tc + Vector3(sx * 3.25, 18.3, sz * 3.25), 5.0, 0.2)
				m.taper(tc + Vector3(sx * 3.3, 24.8, sz * 3.3), Vector2(0.8, 0.8), Vector2(0.3, 0.3), 1.6)
		m.slab(cx - 3.9, cx + 3.9, 23.9, 24.8, -14.1, -6.3)
		m.lathe([Vector2(3.0, 0), Vector2(3.0, 1.2), Vector2(3.2, 1.3), Vector2(3.2, 1.6), Vector2(2.6, 1.6)], 8, tc + Vector3(0, 24.8, 0), true, PI / 8)
		sl.color = Color(0.62, 0.6, 0.55)
		sl.dome(tc + Vector3(0, 26.4, 0), 2.9, 3.6, "pointed", 16, 7)
		sl.ribs(tc + Vector3(0, 26.4, 0), 2.9, 3.6, "pointed", 8, 0.26, 0.1)
		sl.drum(tc + Vector3(0, 29.8, 0), 0.7, 1.4, 8)
		sl.dome(tc + Vector3(0, 31.2, 0), 0.85, 0.9, "pointed", 8, 4)
		sl.color = GOLD
		sl.finial(tc + Vector3(0, 32.0, 0), 1.6)
		Kit.add_collision(n, Vector3(7.2, 25, 7.2), Vector3(cx, 12.5, -10.2))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 12.5, 0, -17.0)), n.rotation.y + PI)
		Mason.flag(n, Vector3(s * 3.0, 8.2, -12.5), 2.4, 0.0, true)
	var front := n.transform.basis * Vector3(0, -0.25, -1)
	m.commit(n, Mason.flood("stucco", CREAM, y0, y0 + 32.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.85, front, 0.65))
	sl.commit(n, Mason.paint(0.55, 0.25))
	dk.commit(n, Mason.paint(0.9))
	gw.commit(n, Kit.glow(Color(1.0, 0.78, 0.45), 2.6, Color(0.2, 0.2, 0.22)))
	dr.commit(n, Mason.painted("door", Vector2.ONE, "self", 0.4))
	cv.commit(n, Mason.painted("mon_carve", Vector2(1.2, 1.2), "self", 0.6))
	Kit.add_collision(n, Vector3(32, 16, 25), Vector3(0, 8, 3.5))
	Kit.add_collision(n, Vector3(18, 7, 3), Vector3(0, 3.5, -10.4))
	Mason.ramp(n, Vector3(0, 0, -15.6), Vector3(0, 1.2, -12.9), 20.0)
	Mason.garland(b.batch, Mason.world(n, Vector3(-9, 16.5, -12.9)), Mason.world(n, Vector3(9, 16.5, -12.9)), 0.7)
	Mason.light(n, Vector3(0, 4.0, -14.0), Color(1.0, 0.82, 0.55), 1.8, 15.0)
	b.groups.append(Mason.world(n, Vector3(-4, 0, -20)))


# The column of the Place du 1er Novembre: an obelisk on a pedestal with a
# gilded winged figure on top, in a round basin, with palms, lamps and
# strings of lights.
static func column(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var gd := Mason.new()
	var wt := Mason.new()
	m.lathe([Vector2(8.6, 0), Vector2(8.6, 0.75), Vector2(8.0, 0.75), Vector2(8.0, 0.3)], 20)
	wt.lathe([Vector2(8.0, 0.5), Vector2(0, 0.5)], 20)
	m.lathe([Vector2(3.6, 0), Vector2(3.6, 0.9), Vector2(3.0, 0.9), Vector2(3.0, 1.5), Vector2(0, 1.5)], 8, Vector3.ZERO, true, PI / 8)
	m.slab(-1.9, 1.9, 1.5, 5.2, -1.9, 1.9)
	m.slab(-2.2, 2.2, 1.5, 2.0, -2.2, 2.2)
	m.slab(-2.2, 2.2, 5.0, 5.5, -2.2, 2.2)
	gd.color = Mason.BRONZE
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		gd.box(f * 1.92 + Vector3(0, 3.5, 0), Vector3(2.2, 2.0, 0.08) if q % 2 == 0 else Vector3(0.08, 2.0, 2.2))
	m.taper(Vector3(0, 5.5, 0), Vector2(2.4, 2.4), Vector2(1.2, 1.2), 12.5)
	m.slab(-0.9, 0.9, 18.0, 18.5, -0.9, 0.9)
	gd.color = GOLD
	gd.ball(Vector3(0, 19.0, 0), Vector3(0.55, 0.55, 0.55), 8, 5)
	gd.figure(Vector3(0, 19.4, 0), 3.2, 0.0, true, true)
	m.commit(n, Mason.flood("stucco", Color(1.0, 0.95, 0.84), y0, y0 + 20.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.9, Vector3.ZERO, 0.8))
	gd.commit(n, Mason.paint(0.4, 0.6))
	wt.commit(n, Kit.water())
	Mason.solid_round(n, 8.6, 1.5, Vector3(0, 0.75, 0))
	Kit.add_collision(n, Vector3(4, 18, 4), Vector3(0, 9, 0))
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		var p := Vector3(cos(a) * 12.5, 0, sin(a) * 12.5)
		Kit.lamp(b.batch, Mason.world(n, p), n.rotation.y - a - PI / 2)
		Mason.garland(b.batch, Mason.world(n, Vector3(cos(a) * 1.9, 5.4, sin(a) * 1.9)), Mason.world(n, p + Vector3(0, 5.2, 0)), 0.9)
		Kit.palm(b.batch, Mason.world(n, Vector3(cos(a + PI / 4) * 17.0, 0, sin(a + PI / 4) * 17.0)), 10.0, k + 40)
	Mason.light(n, Vector3(0, 3.0, -6.0), Color(1.0, 0.85, 0.6), 1.5, 14.0)
	b.groups.append(Mason.world(n, Vector3(6, 0, -12)))


# Santa Cruz, on Murdjadjo above the bay: the old fort on the summit, its
# sloping stone walls following the rock, and below it the chapel with its
# arcades and its tower carrying the white statue. The fort looks for the
# highest rock within `search` (72) m of the landmark's place, the chapel for
# the most level ground about 68 m from it, towards `chapel` ([x, z] from the
# fort, by default in front and a little to the left); both stand on the
# ground the builder gives. n's meta "fort" and "chapel" say where they are.
static func santa_cruz(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()    # the fort's stone
	var c := Mason.new()    # the chapel's stone
	var dk := Mason.new()
	var rf := Mason.new()   # tiles
	var sl := Mason.new()   # the dome's lead
	var vg := Mason.new()   # the statue
	dk.color = Mason.DARK
	# where the rock is highest
	var reach: float = lm.get("search", 72.0)
	var peak := Vector2.ZERO
	var peak_h := Mason.ground(b, n, 0, 0)
	for step in [18.0, 4.5]:
		var centre := peak
		for i in range(-4, 5):
			for j in range(-4, 5):
				var q: Vector2 = centre + Vector2(i, j) * (step as float)
				if q.length() > reach:
					continue
				var h := Mason.ground(b, n, q.x, q.y)
				if h > peak_h + 0.3:
					peak_h = h
					peak = q
	var fort := Vector3(peak.x, peak_h, peak.y)
	n.set_meta("fort", fort)
	m.push(Transform3D(Basis.IDENTITY, fort))
	dk.push(Transform3D(Basis.IDENTITY, fort))
	# the fort: sloping walls round the summit, down to the rock
	var ring := [Vector2(-15, -10), Vector2(-4, -14.5), Vector2(10, -12.5), Vector2(19, -5.5), Vector2(17, 7), Vector2(6, 12.5), Vector2(-10, 11), Vector2(-19, 3)]
	var wall_top := 6.0
	for k in ring.size():
		var a: Vector2 = ring[k]
		var c2: Vector2 = ring[(k + 1) % ring.size()]
		var foot := minf(Mason.ground(b, n, peak.x + a.x, peak.y + a.y), Mason.ground(b, n, peak.x + c2.x, peak.y + c2.y)) - peak_h - 3.0
		foot = clampf(foot, -34.0, wall_top - 5.0)
		var out := Vector2(c2.y - a.y, -(c2.x - a.x)).normalized()
		if out.dot((a + c2) / 2) < 0.0:
			out = -out
		var batter := (wall_top - foot) * 0.13
		var o3 := Vector3(out.x, 0, out.y)
		var a1 := Vector3(a.x, wall_top, a.y)
		var b1 := Vector3(c2.x, wall_top, c2.y)
		var a0 := Vector3(a.x, foot, a.y) + o3 * batter
		var b0 := Vector3(c2.x, foot, c2.y) + o3 * batter
		m.quad(a0, b0, b1, a1, o3 + Vector3(0, 0.2, 0))
		m.quad(a1, b1, b1 - o3 * 1.8, a1 - o3 * 1.8, Vector3.UP)
		m.quad(a1 - o3 * 1.8, b1 - o3 * 1.8, b1 - o3 * 1.8 + Vector3(0, -3.2, 0), a1 - o3 * 1.8 + Vector3(0, -3.2, 0), -o3)
		m.merlons(a1 - o3 * 0.3 + (b1 - a1).normalized() * 0.7, b1 - o3 * 0.3 - (b1 - a1).normalized() * 0.7, 1.3, 1.0, 0.55, false, 1.1)
		Mason.solid(n, Vector3(a.distance_to(c2), wall_top - foot + 1.0, 2.4), Transform3D(Basis(Vector3.UP, atan2(-(c2.y - a.y), c2.x - a.x)), fort + Vector3((a.x + c2.x) / 2, (wall_top + foot) / 2, (a.y + c2.y) / 2) - o3 * 0.5))
		# the corners: a buttress down to the rock, a round turret on every other one
		var corner := Vector3(a.x, 0, a.y)
		m.taper(corner + Vector3(0, foot, 0) + corner.normalized() * batter, Vector2(3.4, 3.4), Vector2(2.0, 2.0), wall_top - foot, atan2(-a.y, a.x))
		if k % 2 == 0:
			var p := corner + corner.normalized() * 0.5
			m.lathe([Vector2(0.3, 0.8), Vector2(1.9, 2.8), Vector2(1.9, 8.0), Vector2(2.2, 8.2), Vector2(2.2, 8.6), Vector2(0, 10.2)], 10, p)
			dk.box(p + corner.normalized() * 1.9 + Vector3(0, 6.4, 0), Vector3(0.45, 1.1, 0.45), atan2(-a.y, a.x))
	# the yard inside, and the keep with its flag
	m.lathe([Vector2(15.0, 2.6), Vector2(0, 3.4)], 10, Vector3.ZERO, true, 0.0, TAU, Vector2(1.15, 0.8))
	m.slab(-6.5, 5, 2.6, 10.6, -4.2, 3.8)
	m.slab(-6.9, 5.4, 10.6, 11.1, -4.6, 4.2)
	m.merlons(Vector3(-6.5, 11.1, -4.4), Vector3(5, 11.1, -4.4), 1.2, 0.95, 0.45, false, 1.0)
	m.merlons(Vector3(-6.5, 11.1, 4.0), Vector3(5, 11.1, 4.0), 1.2, 0.95, 0.45, false, 1.0)
	m.slab(5, 9.5, 2.6, 7.6, -3, 2.4)
	for k in 3:
		dk.box(Vector3(-4.2 + k * 3.4, 7.6, -4.2), Vector3(0.65, 1.5, 0.14))
	dk.box(Vector3(7.2, 4.6, -3.0), Vector3(1.6, 2.8, 0.14))
	m.pop()
	dk.pop()
	Kit.add_collision(n, Vector3(15.5, 11, 8.4), fort + Vector3(0.6, 5.5, -0.2))
	Mason.flag(n, fort + Vector3(-0.8, 11.1, 0), 8.0)
	var front := n.transform.basis * Vector3(0, -0.3, -1)
	m.commit(n, Mason.flood("stone_bricks", Color(1.22, 1.08, 0.86), y0 + peak_h - 12.0, y0 + peak_h + 12.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.8, front, 0.8))
	# the chapel: the most level ground on that side of the fort
	var want: Array = lm.get("chapel", [22.0, -66.0])
	var bearing := atan2(want[1] as float, want[0] as float)
	var site := Vector2.ZERO
	var site_h := 0.0
	var site_low := 0.0
	var best := 1e9
	for turn in [0.0, -0.22, 0.22, -0.44, 0.44, -0.66, 0.66, -0.88, 0.88]:
		for dist in [68.0, 56.0, 82.0]:
			var a: float = bearing + (turn as float)
			var q: Vector2 = peak + Vector2(cos(a), sin(a)) * (dist as float)
			var hi := -1e9
			var lo := 1e9
			for corner in [Vector2.ZERO, Vector2(-13, -13), Vector2(13, -13), Vector2(13, 17), Vector2(-13, 17)]:
				var h := Mason.ground(b, n, q.x + corner.x, q.y + corner.y)
				hi = maxf(hi, h)
				lo = minf(lo, h)
			var score := hi - lo + maxf(0.0, hi - (peak_h - 6.0)) * 2.0 + absf(turn) * 3.0 + absf(dist - 68.0) * 0.05
			if score < best - 0.01:
				best = score
				site = q
				site_h = hi
				site_low = lo
	var gy := site_h
	var low := maxf(site_low, gy - 30.0)
	var origin := Vector3(site.x, gy, site.y)
	n.set_meta("chapel", origin)
	for mason in [c, dk, rf, sl, vg]:
		(mason as Mason).push(Transform3D(Basis.IDENTITY, origin))
	c.color = Color(0.92, 0.9, 0.84)
	c.slab(-15, 15, low - gy - 2.5, 0, -15, 19)
	c.color = Color.WHITE
	c.balustrade(Vector3(-15, 0, -14.8), Vector3(15, 0, -14.8), 1.0, 0.6)
	for s in [-1.0, 1.0]:
		c.balustrade(Vector3(s * 14.8, 0, -14.8), Vector3(s * 14.8, 0, -3.0), 1.0, 0.6)
	# the nave, its tiled roof, the arcades along its sides and front
	c.slab(-5, 5, 0, 8.5, -2, 15)
	c.tri(Vector3(-5, 8.5, -2), Vector3(5, 8.5, -2), Vector3(0, 11.2, -2), Vector3.FORWARD)
	c.tri(Vector3(-5, 8.5, 15), Vector3(5, 8.5, 15), Vector3(0, 11.2, 15), Vector3.BACK)
	rf.quad(Vector3(-5.5, 8.3, -2.4), Vector3(-5.5, 8.3, 15.4), Vector3(0, 11.4, 15.4), Vector3(0, 11.4, -2.4), Vector3(-1, 1, 0))
	rf.quad(Vector3(5.5, 8.3, -2.4), Vector3(5.5, 8.3, 15.4), Vector3(0, 11.4, 15.4), Vector3(0, 11.4, -2.4), Vector3(1, 1, 0))
	for s in [-1.0, 1.0]:
		c.arcade(Vector3(s * 11.0, 0, 6.5), -s * PI / 2, 5, 3.4, 5.0, 0.6, 2.3, 3.9, "round", 0.0, true, 10)
		c.slab(s * 5.0, s * 11.4, 5.0, 5.5, -2, 15)
		c.windows(dk, Vector3(s * 5.02, 0, 6.5), -s * PI / 2, 4, 4.0, 8.0, 0.14, 1.0, 3.0, "round", 3.4, 8)
		Kit.add_collision(n, Vector3(0.8, 5.5, 17), origin + Vector3(s * 11.0, 2.75, 6.5))
	c.arcade(Vector3(-8.0, 0, -2.3), 0.0, 2, 3.0, 5.0, 0.6, 2.0, 3.9, "round", 0.0, true, 10)
	c.arcade(Vector3(8.0, 0, -2.3), 0.0, 2, 3.0, 5.0, 0.6, 2.0, 3.9, "round", 0.0, true, 10)
	# the tower in front, and the statue on it
	var tc := Vector3(0, 0, -5.0)
	c.slab(-2.8, 2.8, 0, 14.0, -7.8, -2.2)
	c.window(dk, tc + Vector3(0, 0, -2.94), 0.0, 5.0, 6.0, 0.14, 2.0, 4.4, "round", 0.0)
	c.window(dk, tc + Vector3(0, 7.0, -2.94), 0.0, 4.0, 5.0, 0.14, 1.2, 3.2, "round", 0.8)
	c.slab(-3.1, 3.1, 14.0, 14.6, -8.1, -1.9)
	for q in 4:
		var yaw := q * PI / 2
		var f := Vector3(-sin(yaw), 0, -cos(yaw))
		c.arch(tc + f * 2.6 + Vector3(0, 14.6, 0), yaw, 5.2, 5.6, 0.6, 2.4, 4.4, "round", 0.4, true, 10)
	c.slab(-3.0, 3.0, 20.2, 20.9, -8.0, -2.0)
	c.lathe([Vector2(2.2, 0), Vector2(2.2, 1.6), Vector2(2.4, 1.7), Vector2(2.4, 2.0), Vector2(1.9, 2.0)], 8, tc + Vector3(0, 20.9, 0), true, PI / 8)
	c.dome(tc + Vector3(0, 22.9, 0), 2.0, 1.8, "round", 12, 5)
	c.drum(tc + Vector3(0, 24.5, 0), 0.7, 1.2, 8)
	vg.figure(tc + Vector3(0, 25.7, 0), 4.0, 0.0)
	# the domed chapel at the back
	var dc := Vector3(0, 0, 15.0)
	c.lathe([Vector2(5.2, 0), Vector2(5.2, 7.0), Vector2(5.6, 7.2), Vector2(5.6, 7.8), Vector2(4.8, 7.8)], 8, dc, true, PI / 8)
	sl.color = Color(0.66, 0.7, 0.7)
	sl.dome(dc + Vector3(0, 7.8, 0), 5.0, 4.4, "round", 16, 6)
	sl.ribs(dc + Vector3(0, 7.8, 0), 5.0, 4.4, "round", 12, 0.25, 0.1)
	sl.drum(dc + Vector3(0, 12.0, 0), 0.8, 1.4, 8)
	sl.dome(dc + Vector3(0, 13.4, 0), 0.9, 0.9, "round", 8, 4)
	sl.color = GOLD
	sl.box(dc + Vector3(0, 15.2, 0), Vector3(0.16, 1.8, 0.16))
	sl.box(dc + Vector3(0, 15.5, 0), Vector3(0.9, 0.16, 0.16))
	for k in 8:
		var a := TAU * k / 8.0
		dk.box(dc + Vector3(cos(a) * 5.15, 4.2, sin(a) * 5.15), Vector3(1.0, 2.6, 0.2), -a + PI / 2)
	for mason in [c, dk, rf, sl, vg]:
		(mason as Mason).pop()
	Kit.add_collision(n, Vector3(30, gy - low + 3.0, 34), origin + Vector3(0, (low - gy - 3.0) / 2, 2))
	Kit.add_collision(n, Vector3(10, 9, 17), origin + Vector3(0, 4.5, 6.5))
	Kit.add_collision(n, Vector3(5.6, 21, 5.6), origin + Vector3(0, 10.5, -5))
	c.commit(n, Mason.flood("stucco", Color(1.0, 0.95, 0.84), y0 + gy - 6.0, y0 + gy + 26.0, Mason.WARM, Mason.WARM, Mason.WARM, 1.0, front, 0.8))
	dk.commit(n, Mason.paint(0.9))
	rf.commit(n, Kit.surface("roof_tiles"))
	sl.commit(n, Mason.paint(0.7, 0.1))
	vg.commit(n, Kit.glow(Color(1.0, 0.95, 0.85), 2.2, Color(0.96, 0.96, 0.94)))
	Mason.light(n, origin + Vector3(0, 4.0, -11.0), Color(1.0, 0.85, 0.6), 1.6, 16.0)
	b.groups.append(Mason.world(n, origin + Vector3(6, 0.1, -11)))


# Oran's glass towers by the sea: curtain walls that mirror the sky between
# white concrete piers, each with its crown; `heights` gives one for each.
static func towers(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var heights: Array = lm.get("heights", [86, 72, 64])
	var g := Mason.new()   # glass
	var m := Mason.new()   # concrete
	var gl := Mason.new()  # beacons
	for k in heights.size():
		var h: float = heights[k]
		var p := Vector3(k * 34 - (heights.size() - 1) * 17, 0, (k % 2) * 16)
		var w := 20.0
		g.color = [Color(1.0, 1.0, 1.0), Color(0.82, 0.95, 1.05), Color(1.05, 0.98, 0.9), Color(0.9, 1.0, 1.0)][k % 4]
		g.box(p + Vector3(0, h / 2 + 3.0, 0), Vector3(w, h - 6.0, w))
		g.box(p + Vector3(0, h + 3.0, 0), Vector3(w - 6.0, 6.0, w - 6.0))
		g.box(p + Vector3(0, 3.2, 0), Vector3(w + 4.4, 5.4, w + 4.4))
		m.box(p + Vector3(0, 0.3, 0), Vector3(w + 5.0, 0.6, w + 5.0))
		m.box(p + Vector3(0, 6.2, 0), Vector3(w + 5.4, 0.7, w + 5.4))
		m.box(p + Vector3(0, h + 0.3, 0), Vector3(w + 0.8, 0.8, w + 0.8))
		m.box(p + Vector3(0, h + 6.3, 0), Vector3(w - 5.2, 0.6, w - 5.2))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				m.box(p + Vector3(sx * (w / 2 - 0.4), h / 2 + 0.3, sz * (w / 2 - 0.4)), Vector3(1.6, h, 1.6))
		if k % 2 == 0:
			# a white spine up the front and the back
			for sz in [-1.0, 1.0]:
				m.box(p + Vector3(0, h / 2 + 2.0, sz * (w / 2 + 0.1)), Vector3(4.4, h + 3.4, 0.6))
		else:
			for sx in [-1.0, 1.0]:
				m.box(p + Vector3(sx * (w / 2 + 0.1), h / 2 + 2.0, 0), Vector3(0.6, h + 3.4, 4.4))
		m.box(p + Vector3(2.0, h + 8.2, 1.0), Vector3(5.0, 3.2, 4.0))
		m.box(p + Vector3(-3.0, h + 11.0, -2.0), Vector3(0.3, 9.0, 0.3))
		gl.box(p + Vector3(-3.0, h + 15.8, -2.0), Vector3(0.6, 0.6, 0.6))
		Kit.add_collision(n, Vector3(w + 4.4, 7, w + 4.4), p + Vector3(0, 3.5, 0))
		Kit.add_collision(n, Vector3(w, h, w), p + Vector3(0, h / 2, 0))
	var glass := ShaderMaterial.new()
	glass.shader = load("res://scripts/world/glass.gdshader")
	g.commit(n, glass)
	m.commit(n, Mason.flood("stucco", Color(1.0, 1.0, 0.98), y0, y0 + 90.0, Mason.WARM, Color(0.8, 0.85, 1.0), Color(0.8, 0.85, 1.0), 0.3, Vector3.ZERO, 0.8))
	gl.commit(n, Kit.glow(Color(1.0, 0.1, 0.1), 5.0, Color(0.8, 0.1, 0.1)))
	for k in heights.size() + 1:
		Kit.palm(b.batch, Mason.world(n, Vector3(k * 34 - heights.size() * 17, 0, -17)), 9.0, 50 + k)


# A record shop for a street corner (an invented name): closed roller
# shutters covered in posters under a red fascia, a big yellow sign "RAÏ
# RECORDS / أسطوانات الراي" across the corner, lit at night. Place it at the
# corner of a building, on the pavement, turned so that -Z points out
# across the corner; its two fronts run back along the building's walls
# (`wing` metres each, 7 by default).
static func record_shop(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var wing: float = lm.get("wing", 7.0)
	var sg := Mason.new()   # the pictures
	var fr := Mason.new()   # the shop front's frame
	var gl := Mason.new()   # neon
	var lp := Mason.new()   # lamps
	var maroon := Color(0.36, 0.08, 0.1)
	for s in [-1.0, 1.0]:
		var along := Vector3(s * 0.7071, 0, 0.7071)   # along the wall, away from the corner
		var out := Vector3(s * 0.7071, 0, -0.7071)    # out of the wall
		var yaw := atan2(-out.x, -out.z)
		# seen from outside, "right" runs with `along` on one side and against it on the other
		var right := Vector3.UP.cross(out)
		var dirn := 1.0 if right.dot(along) > 0.0 else -1.0
		fr.color = maroon
		fr.box(along * (wing / 2 + 0.2) + out * 0.11 + Vector3(0, 2.1, 0), Vector3(wing + 0.1, 4.2, 0.22), yaw)
		fr.color = Color(0.2, 0.2, 0.22)
		fr.box(along * (wing / 2 + 0.2) + out * 0.14 + Vector3(0, 0.12, 0), Vector3(wing + 0.2, 0.24, 0.3), yaw)
		# two shutters and the fascia over them
		var w2 := (wing - 0.9) / 2
		for k in 2:
			var u0 := 0.5 + k * (w2 + 0.3)
			var o := along * (u0 if dirn > 0 else u0 + w2) + out * 0.24 + Vector3(0, 0.24, 0)
			sg.picture(o, right * w2, Vector3(0, 2.86, 0), Rect2(0.4375 * ((k + (0 if s > 0 else 1)) % 2), 0.25, 0.4375, 0.5))
			fr.color = Color(0.25, 0.06, 0.08)
			fr.box(along * (u0 + w2 + 0.15) + out * 0.25 + Vector3(0, 1.7, 0), Vector3(0.22, 3.2, 0.08), yaw)
		var fo := along * (0.4 if dirn > 0 else wing) + out * 0.26 + Vector3(0, 3.22, 0)
		sg.picture(fo, right * (wing - 0.4), Vector3(0, 0.82, 0), Rect2(0, 0.75, 1, 0.125))
		gl.box(along * (wing / 2 + 0.2) + out * 0.3 + Vector3(0, 4.12, 0), Vector3(wing - 0.4, 0.06, 0.06), yaw)
		# a hanging sign at the end of the front, read from both ways
		var hang := along * wing + out * 0.22 + Vector3(0, 4.4, 0)
		fr.color = Color(0.1, 0.1, 0.1)
		fr.box(hang + out * 0.4 + Vector3(0, 1.1, 0), Vector3(0.9, 2.3, 0.08), yaw + PI / 2)
		for r in [-out, out]:
			var rv: Vector3 = r
			var from := hang + out * (0.82 if rv.dot(out) < 0.0 else 0.28) + rv.cross(Vector3.UP) * 0.05 + Vector3(0, 0.02, 0)
			sg.picture(from, rv * 0.54, Vector3(0, 2.16, 0), Rect2(0.875, 0.25, 0.125, 0.5))
		# posters pasted on the wall beyond
		var po := along * (wing + (0.5 if dirn > 0 else 4.1)) + out * 0.03 + Vector3(0, 1.3, 0)
		sg.picture(po, right * 3.6, Vector3(0, 0.45, 0), Rect2(0, 0.878, 1, 0.118))
		# a lamp over the fascia
		lp.box(along * (wing * 0.5) + out * 0.9 + Vector3(0, 4.55, 0), Vector3(0.3, 0.12, 0.3), yaw)
		fr.tube([along * (wing * 0.5) + out * 0.2 + Vector3(0, 4.9, 0), along * (wing * 0.5) + out * 0.9 + Vector3(0, 4.9, 0), along * (wing * 0.5) + out * 0.9 + Vector3(0, 4.62, 0)], 0.025, 4)
	# the big sign across the corner, on its brackets
	fr.color = Color(0.1, 0.1, 0.1)
	fr.box(Vector3(0, 5.1, -1.25), Vector3(5.5, 1.56, 0.2))
	for s in [-1.0, 1.0]:
		fr.tube([Vector3(s * 2.4, 5.1, -1.2), Vector3(s * 2.4, 5.1, 2.3)], 0.04, 4)
		lp.box(Vector3(s * 1.4, 6.12, -1.9), Vector3(0.34, 0.12, 0.3))
		fr.tube([Vector3(s * 1.4, 5.9, -1.2), Vector3(s * 1.4, 6.3, -1.4), Vector3(s * 1.4, 6.2, -1.9)], 0.025, 4)
	sg.picture(Vector3(2.7, 4.4, -1.36), Vector3(-5.4, 0, 0), Vector3(0, 1.4, 0), Rect2(0, 0, 1, 0.25))
	# the corner itself: a narrow door in a splayed front
	fr.color = maroon
	fr.box(Vector3(0, 2.1, -0.32), Vector3(1.5, 4.2, 0.3))
	fr.color = Color(0.12, 0.1, 0.1)
	fr.box(Vector3(0, 1.3, -0.5), Vector3(1.0, 2.5, 0.08))
	gl.box(Vector3(0, 2.72, -0.52), Vector3(1.0, 0.06, 0.06))
	sg.commit(n, Mason.painted("record_shop", Vector2.ONE, "night", 1.6))
	fr.commit(n, Mason.paint(0.7))
	gl.commit(n, Kit.glow(Color(1.0, 0.25, 0.55), 4.0, Color(0.8, 0.5, 0.6)))
	lp.commit(n, Kit.glow(Color(1.0, 0.85, 0.55), 5.0, Color(0.9, 0.88, 0.8)))
	Mason.light(n, Vector3(0, 3.6, -3.0), Color(1.0, 0.82, 0.5), 1.6, 10.0)
