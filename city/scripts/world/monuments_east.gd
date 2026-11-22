# The monuments of Constantine and Béjaïa: the Sidi M'Cid suspension bridge,
# the Sidi Rached viaduct, the Emir Abdelkader Mosque, the war memorial; the
# Cap Carbon lighthouse, Bab El Bahr and the beach. Each faces -Z (the
# bridges run along x) and is lit at night.
class_name MonumentsEast

const STONE := Color(1.12, 1.02, 0.86)
const GOLD := Color(0.86, 0.66, 0.24)


# How long a bridge is: the landmark's `span`, else the builder's gorge if it
# has one, else 70 m.
static func _span(b: CityBuilder, lm: Dictionary) -> float:
	if lm.has("span"):
		return lm.span
	var gorge: Variant = b.get("gorge")
	if gorge is Dictionary and (gorge as Dictionary).has("width"):
		return (gorge as Dictionary).width + 24.0
	return 70.0


# Tells the builder's map about the bridge's road, if it keeps one.
static func _road(b: CityBuilder, n: Node3D, span: float) -> void:
	var roads: Variant = b.get("roads")
	if roads is Array:
		var a := Mason.world(n, Vector3(-span / 2, 0, 0))
		var c := Mason.world(n, Vector3(span / 2, 0, 0))
		(roads as Array).append({"a": Vector2(a.x, a.z), "b": Vector2(c.x, c.z), "w": 10})


# The Sidi M'Cid suspension bridge, along x over the gorge: at each end a
# stone gate of two tall piers joined by an arch, the two cables hung between
# them and anchored behind, the deck on its hangers; lit at night. { span }
static func sidi_mcid(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var span := _span(b, lm)
	var m := Mason.new()    # stone
	var st := Mason.new()   # steel
	Kit.box(n, Vector3(span + 8, 1.4, 10), Vector3(0, -0.7, 0), Kit.ground("asphalt"))
	_road(b, n, span)
	st.color = Color(0.2, 0.24, 0.26)
	var px := span / 2 + 2.0   # where the piers stand
	var top := 25.0
	for s in [-1.0, 1.0]:
		# the deck's railing and the girder under it
		st.box(Vector3(0, 1.1, s * 4.9), Vector3(span + 4, 0.1, 0.12))
		st.box(Vector3(0, 0.6, s * 4.9), Vector3(span + 4, 0.06, 0.08))
		st.box(Vector3(0, -1.2, s * 4.7), Vector3(span + 4, 2.0, 0.3))
		var posts := int(span / 2.5)
		for k in posts + 1:
			st.box(Vector3(-span / 2 + k * span / posts, 0.55, s * 4.9), Vector3(0.1, 1.1, 0.1))
		Kit.add_collision(n, Vector3(span + 8, 1.4, 0.4), Vector3(0, 0.7, s * 5.0))
		# a gate at each end
		var x: float = s * px
		m.color = Color.WHITE
		m.arch(Vector3(x + s * 1.6, -14.0, 0), -s * PI / 2, 17.0, top + 14.0, 3.2, 10.4, 17.5, "round", 13.97, true, 18)
		for sz in [-1.0, 1.0]:
			m.taper(Vector3(x, -16.0, sz * 6.9), Vector2(5.2, 4.6), Vector2(3.6, 3.4), top + 16.0)
			m.box(Vector3(x, top + 0.9, sz * 6.9), Vector3(4.4, 1.8, 4.0))
			m.taper(Vector3(x, top + 1.8, sz * 6.9), Vector2(3.6, 3.4), Vector2(1.2, 1.2), 2.6)
			Kit.add_collision(n, Vector3(3.6, top, 3.4), Vector3(x, top / 2, sz * 6.9))
		m.slab(x - 2.0, x + 2.0, top - 0.6, top + 0.5, -8.9, 8.9)
		m.slab(x - 1.7, x + 1.7, top + 0.5, top + 2.6, -5.0, 5.0)
		m.color = Color(0.8, 0.76, 0.7)
		m.slab(x - 1.72, x + 1.72, 18.4, 19.2, -8.6, 8.6)
		for sz in [-1.0, 1.0]:
			m.slab(x - 1.72, x + 1.72, 6.0, 6.5, sz * 5.25, sz * 8.6)
	# the cables: over the gates, down to their anchors behind
	st.color = Color(0.16, 0.18, 0.2)
	var segs := 18
	var sag := top - 5.5
	var strings := []
	for sz in [-1.0, 1.0]:
		var pts := [Vector3(-px - 20.0, 0.6, sz * 6.9)]
		for k in segs + 1:
			var t := float(k) / segs
			var y := top + 1.0 - sag * 4.0 * t * (1.0 - t)
			var p := Vector3(lerpf(-px, px, t), y, sz * 6.9 - sz * 1.9 * 4.0 * t * (1.0 - t))
			pts.append(p)
			if k > 0 and k < segs:
				st.tube([p, Vector3(p.x, 0.0, sz * 5.0)], 0.05, 3)
		pts.append(Vector3(px + 20.0, 0.6, sz * 6.9))
		st.tube(pts, 0.2, 5)
		strings.append(pts)
		for sx in [-1.0, 1.0]:
			m.color = Color(0.86, 0.84, 0.8)
			m.box(Vector3(sx * (px + 20.5), 0.5, sz * 6.9), Vector3(4.0, 1.6, 3.0))
			Kit.add_collision(n, Vector3(4.0, 1.6, 3.0), Vector3(sx * (px + 20.5), 0.5, sz * 6.9))
	m.commit(n, Mason.flood("sandstone", STONE, y0 - 12.0, y0 + top + 4.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.9, Vector3.ZERO, 0.75))
	st.commit(n, Mason.paint(0.5, 0.5))
	for pts in strings:
		Mason.string_lights(b.batch, n, pts, Color(1.0, 0.9, 0.7), 1.5, 0.42, 0.36)
	for s in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Kit.lamp(b.batch, Mason.world(n, Vector3(s * (px + 7.0), 0, sz * 6.0)), n.rotation.y + (0.0 if sz < 0 else PI))
	Mason.light(n, Vector3(-px, 9.0, 0), Color(1.0, 0.85, 0.6), 2.2, 22.0)
	Mason.light(n, Vector3(px, 9.0, 0), Color(1.0, 0.85, 0.6), 2.2, 22.0)
	b.groups.append(Mason.world(n, Vector3(-px - 10.0, 0, -8)))


# The Sidi Rached viaduct, along x: a road on a tall row of stone arches,
# their piers going `depth` down to the bottom of the gorge. { span, depth }
static func sidi_rached(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var span := _span(b, lm)
	var depth := 90.0
	var gorge: Variant = b.get("gorge")
	if lm.has("depth"):
		depth = lm.depth
	elif gorge is Dictionary and (gorge as Dictionary).has("depth"):
		depth = (gorge as Dictionary).depth
	var m := Mason.new()
	Kit.box(n, Vector3(span + 8, 1.4, 10), Vector3(0, -0.7, 0), Kit.ground("asphalt"))
	_road(b, n, span)
	var count := maxi(3, int(round(span / 14.0)))
	var bay := span / count
	var pier := minf(3.4, bay * 0.26)
	var crown := 10.5   # from the springing course to the road
	m.arcade(Vector3(0, -1.4 - crown, -5.2), 0.0, count, bay, crown, 10.4, bay - pier, crown - 1.5, "round", 0.0, true, 18)
	for k in count + 1:
		var x := -span / 2 + k * bay
		var h := depth - crown - 1.4
		m.taper(Vector3(x, -depth, 0), Vector2(pier + 2.0, 13.6), Vector2(pier, 10.4), h)
		m.color = Color(0.82, 0.78, 0.72)
		m.box(Vector3(x, -1.4 - crown + 1.6, 0), Vector3(pier + 0.6, 0.6, 11.0))
		m.box(Vector3(x, -depth * 0.5, 0), Vector3(pier + 1.4, 0.7, 12.4))
		m.color = Color.WHITE
		# a buttress up each pier's two faces, to the parapet
		for s in [-1.0, 1.0]:
			m.taper(Vector3(x, -1.4 - crown + 1.9, s * 5.5), Vector2(1.6, 0.9), Vector2(1.2, 0.6), crown + 0.6)
			m.box(Vector3(x, 0.55, s * 5.55), Vector3(1.8, 1.7, 1.1))
	for s in [-1.0, 1.0]:
		# the cornice on its corbels, and the parapet
		m.box(Vector3(0, -1.55, s * 5.35), Vector3(span + 8, 0.5, 0.7))
		var corbels := int(span / 1.75)
		for k in corbels:
			m.box(Vector3(-span / 2 + (k + 0.5) * span / corbels, -2.0, s * 5.35), Vector3(0.4, 0.5, 0.6))
		m.box(Vector3(0, 0.55, s * 5.2), Vector3(span + 8, 1.1, 0.45))
		m.box(Vector3(0, 1.16, s * 5.2), Vector3(span + 8, 0.14, 0.6))
		Kit.add_collision(n, Vector3(span + 8, 1.3, 0.5), Vector3(0, 0.65, s * 5.2))
	m.commit(n, Mason.flood("stone_bricks", Color(1.2, 1.1, 0.92), y0 - depth, y0 + 2.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.9, Vector3.ZERO, 1.0))
	for k in count + 1:
		var x := -span / 2 + k * bay
		for s in [-1.0, 1.0]:
			Kit.lamp(b.batch, Mason.world(n, Vector3(x, 1.4, s * 5.55)), n.rotation.y + (PI if s > 0 else 0.0))
	b.groups.append(Mason.world(n, Vector3(span / 2 + 9.0, 0, 7)))


# The Emir Abdelkader Mosque: a white hall on a podium behind a porch of
# pointed arches, a great ribbed dome on its drum, four small domes, and two
# square minarets 107 m high with three balconies each, lit green at night.
static func emir_mosque(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var dk := Mason.new()
	var gw := Mason.new()
	var gl := Mason.new()
	var tl := Mason.new()
	var dr := Mason.new()
	dk.color = Mason.DARK
	var marble := Color(1.0, 0.96, 0.9)
	# the podium, its stairs, the hall
	m.color = Color(0.92, 0.9, 0.86)
	m.slab(-36, 36, 0, 2.0, -21, 35)
	m.stairs(Vector3(0, 0, -26.0), 0.0, 34.0, 10, 0.2, 0.5, 5.2)
	m.color = Color.WHITE
	m.slab(-33, 33, 2.0, 22.0, -14, 33)
	m.slab(-33.4, 33.4, 21.2, 22.0, -14.4, 33.4)
	for side in [[Vector3(-33, 22, -14), Vector3(33, 22, -14)], [Vector3(-33, 22, 33), Vector3(33, 22, 33)], [Vector3(-33, 22, -14), Vector3(-33, 22, 33)], [Vector3(33, 22, -14), Vector3(33, 22, 33)]]:
		m.merlons(side[0], side[1], 1.0, 1.4, 0.4)
	for s in [-1.0, 1.0]:
		m.windows(dk, Vector3(s * 33.02, 2.0, 9.5), -s * PI / 2, 6, 7.4, 19.0, 0.2, 2.0, 9.5, "pointed", 5.0, 12)
		tl.box(Vector3(s * 33.06, 19.8, 9.5), Vector3(0.08, 1.2, 46.0))
	# the porch: seven pointed arches on columns, three doors behind
	m.arcade(Vector3(0, 2.0, -20.0), 0.0, 7, 6.4, 13.5, 1.1, 4.2, 11.0, "pointed", 0.0, true, 16)
	m.slab(-22.4, 22.4, 15.0, 15.8, -20.4, -14)
	for s in [-1.0, 1.0]:
		m.slab(s * 22.4 - 0.6, s * 22.4 + 0.6, 2.0, 15.0, -20.0, -14)
	m.merlons(Vector3(-22.4, 15.8, -20.2), Vector3(22.4, 15.8, -20.2), 0.9, 1.2, 0.35)
	tl.box(Vector3(0, 14.6, -20.04), Vector3(44.8, 1.0, 0.08))
	for k in 8:
		var x := (k - 3.5) * 6.4
		for d in [-0.75, 0.75]:
			if absf(x + d) < 22.0:
				m.column(Vector3(x + d, 2.0, -20.3), 6.0, 0.22)
	for k in 3:
		var x := (k - 1) * 12.8
		dr.picture(Vector3(x + 2.0, 2.0, -14.04), Vector3(-4.0, 0, 0), Vector3(0, 7.4, 0))
		m.arch(Vector3(x, 2.0, -14.3), 0.0, 6.4, 11.0, 0.3, 4.4, 9.4, "pointed", 0.0, false, 14)
	# the great dome
	var dc := Vector3(0, 22.0, 10.0)
	m.slab(-12.5, 12.5, 22.0, 26.0, -2.5, 22.5)
	m.lathe([Vector2(11.4, 4.0), Vector2(11.4, 11.0), Vector2(12.0, 11.4), Vector2(12.0, 12.2), Vector2(10.8, 12.2)], 16, dc, true)
	for k in 16:
		var a := TAU * (k + 0.5) / 16
		gw.box(dc + Vector3(cos(a) * 11.25, 7.6, sin(a) * 11.25), Vector3(1.5, 4.4, 0.2), -a + PI / 2)
	tl.lathe_u = 70.0
	tl.lathe([Vector2(11.5, 10.0), Vector2(11.5, 11.0)], 16, dc, true)
	m.dome(dc + Vector3(0, 12.2, 0), 11.0, 13.5, "pointed", 24, 9)
	m.ribs(dc + Vector3(0, 12.2, 0), 11.0, 13.5, "pointed", 24, 0.35, 0.15)
	m.color = GOLD
	m.finial(dc + Vector3(0, 25.4, 0), 5.0, 0.5)
	m.color = Color.WHITE
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * 27.0, 22.0, 9.5 + sz * 18.0)
			m.lathe([Vector2(3.8, 0), Vector2(3.8, 2.4), Vector2(4.1, 2.5), Vector2(4.1, 2.9), Vector2(3.5, 2.9)], 8, c, true, PI / 8)
			m.dome(c + Vector3(0, 2.9, 0), 3.6, 4.2, "pointed", 12, 6)
			m.color = GOLD
			m.finial(c + Vector3(0, 6.9, 0), 1.8)
			m.color = Color.WHITE
	# the two minarets
	for s in [-1.0, 1.0]:
		var c := Vector3(s * 39.5, 0, -15.0)
		var stages := [[0.0, 46.0, 6.6], [46.0, 76.0, 5.2], [76.0, 94.0, 4.0]]
		for st in stages:
			var ya: float = st[0]
			var yb: float = st[1]
			var w: float = st[2]
			m.slab(c.x - w / 2, c.x + w / 2, ya, yb, c.z - w / 2, c.z + w / 2)
			for q in 4:
				var yaw := q * PI / 2
				var f := Vector3(-sin(yaw), 0, -cos(yaw))
				m.arch(c + f * (w / 2 + 0.16) + Vector3(0, ya + 3.0, 0), yaw, w, yb - ya - 7.0, 0.16, w * 0.42, yb - ya - 11.0, "pointed", 1.6, false, 10)
				tl.box(c + f * (w / 2 + 0.05) + Vector3(0, yb - 3.2, 0), Vector3(w + 0.1, 1.2, 0.08) if q % 2 == 0 else Vector3(0.08, 1.2, w + 0.1))
				gl.box(c + f * (w / 2 + 1.0) + Vector3(0, yb - 0.75, 0), Vector3(w + 2.0, 0.18, 0.18) if q % 2 == 0 else Vector3(0.18, 0.18, w + 2.0))
			# the balcony on its corbelled course
			m.taper(Vector3(c.x, yb - 1.9, c.z), Vector2(w, w), Vector2(w + 2.2, w + 2.2), 1.4)
			m.slab(c.x - w / 2 - 1.2, c.x + w / 2 + 1.2, yb - 0.5, yb, c.z - w / 2 - 1.2, c.z + w / 2 + 1.2)
			var hw := w / 2 + 1.05
			for side in [[Vector3(-hw, 0, -hw), Vector3(hw, 0, -hw)], [Vector3(-hw, 0, hw), Vector3(hw, 0, hw)], [Vector3(-hw, 0, -hw), Vector3(-hw, 0, hw)], [Vector3(hw, 0, -hw), Vector3(hw, 0, hw)]]:
				m.merlons(c + Vector3(0, yb, 0) + (side[0] as Vector3), c + Vector3(0, yb, 0) + (side[1] as Vector3), 0.6, 1.0, 0.25)
		m.lathe([Vector2(1.5, 94.0), Vector2(1.5, 100.0), Vector2(1.9, 100.3), Vector2(1.9, 100.8), Vector2(1.4, 100.8)], 8, c, true, PI / 8)
		for q in 4:
			var a := q * PI / 2
			dk.box(c + Vector3(cos(a) * 1.42, 97.2, sin(a) * 1.42), Vector3(0.9, 3.6, 0.16), -a + PI / 2)
		m.dome(c + Vector3(0, 100.8, 0), 1.5, 2.6, "pointed", 10, 5)
		m.color = GOLD
		m.finial(c + Vector3(0, 103.2, 0), 3.8, 0.4)
		m.color = Color.WHITE
		Kit.add_collision(n, Vector3(6.6, 94, 6.6), c + Vector3(0, 47, 0))
		Mason.light(n, c + Vector3(0, 48.0, 0), Color(0.3, 1.0, 0.5), 2.0, 26.0)
	m.commit(n, Mason.flood("stucco", marble, y0, y0 + 104.0, Mason.WARM, Mason.WARM, Color(0.75, 1.0, 0.8), 0.8, Vector3.ZERO, 0.85))
	dk.commit(n, Mason.paint(0.9))
	gw.commit(n, Kit.glow(Color(1.0, 0.82, 0.5), 2.4, Color(0.14, 0.16, 0.2)))
	gl.commit(n, Kit.glow(Color(0.2, 1.0, 0.45), 4.0, Color(0.5, 0.8, 0.6)))
	tl.commit(n, Mason.painted("mon_zellige", Vector2(1.2, 1.2), "self", 0.55))
	dr.commit(n, Mason.painted("casbah_door", Vector2.ONE, "self", 0.4))
	Kit.add_collision(n, Vector3(66, 22, 47), Vector3(0, 11, 9.5))
	Kit.add_collision(n, Vector3(72, 2, 56), Vector3(0, 1, 7))
	for k in 8:
		Kit.add_collision(n, Vector3(2.2, 13, 1.1), Vector3((k - 3.5) * 6.4, 8.5, -19.45))
	Mason.ramp(n, Vector3(0, 0, -26.0), Vector3(0, 2.0, -21.0), 34.0)
	Mason.light(n, Vector3(0, 8.0, -17.0), Color(1.0, 0.85, 0.6), 2.0, 22.0)
	b.groups.append(Mason.world(n, Vector3(8, 0, -30)))


# The war memorial of Constantine: a triumphal arch on the edge of the
# cliff, columns on its two faces, a winged Victory in bronze on top.
static func monument(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var br := Mason.new()
	var cv := Mason.new()
	# steps all round, the arch, its attic
	for k in 3:
		m.box(Vector3(0, 0.15 + k * 0.3, 0), Vector3(20.0 - k * 1.2, 0.3, 12.0 - k * 1.2))
	m.arch(Vector3(0, 0.9, -4.0), 0.0, 16.0, 15.6, 8.0, 6.4, 11.6, "round", 0.0, true, 22)
	m.slab(-8.5, 8.5, 16.0, 16.9, -4.5, 4.5)
	m.slab(-8.0, 8.0, 16.9, 20.6, -4.0, 4.0)
	m.slab(-8.6, 8.6, 20.6, 21.4, -4.6, 4.6)
	m.slab(-2.2, 2.2, 21.4, 23.0, -1.6, 1.6)
	for sz in [-1.0, 1.0]:
		var yaw := 0.0 if sz < 0 else PI
		cv.box(Vector3(0, 18.75, sz * 4.03), Vector3(11.0, 2.4, 0.06))
		for s in [-1.0, 1.0]:
			# two columns on pedestals each side of the arch, a niche between them
			for d in [4.2, 7.2]:
				m.box(Vector3(s * d, 2.0, sz * 4.6), Vector3(1.3, 2.2, 1.3))
				m.column(Vector3(s * d, 3.1, sz * 4.6), 11.4, 0.42)
				m.box(Vector3(s * d, 15.25, sz * 4.5), Vector3(1.5, 1.5, 1.3))
			m.arch(Vector3(s * 5.7, 3.1, sz * 4.08), yaw, 2.0, 7.0, 0.08, 1.3, 4.6, "round", 1.2, false, 8)
			cv.box(Vector3(s * 5.7, 12.4, sz * 4.03), Vector3(1.9, 2.2, 0.06))
			m.color = Color(0.97, 0.96, 0.92)
			m.figure(Vector3(s * 5.7, 21.4, sz * 3.0), 2.4, yaw)
			m.color = Color.WHITE
			Kit.add_collision(n, Vector3(4.8, 16.5, 9.4), Vector3(s * 5.6, 8.25, 0))
		# the keystone and a band along the springing
		m.box(Vector3(0, 13.25, sz * 4.1), Vector3(1.0, 1.4, 0.4))
		for s in [-1.0, 1.0]:
			m.box(Vector3(s * 5.65, 9.0, sz * 4.05), Vector3(4.8, 0.35, 0.2))
	br.color = Mason.BRONZE
	br.figure(Vector3(0, 23.0, 0), 4.6, 0.0, true, true)
	m.commit(n, Mason.flood("stucco", Color(1.0, 0.94, 0.82), y0, y0 + 24.0, Mason.WARM, Mason.WARM, Mason.WARM, 1.0, Vector3.ZERO, 0.8))
	br.commit(n, Mason.paint(0.6, 0.35))
	cv.commit(n, Mason.painted("mon_carve", Vector2(1.2, 1.2), "self", 0.6))
	Kit.add_collision(n, Vector3(20, 0.9, 12), Vector3(0, 0.45, 0))
	for s in [-1.0, 1.0]:
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 11.5, 0, -8.0)), n.rotation.y + PI)
		Mason.flag(n, Vector3(s * 12.5, 0, 2.0), 9.0)
	Mason.light(n, Vector3(0, 5.0, 0), Color(1.0, 0.85, 0.6), 2.0, 14.0)
	b.groups.append(Mason.world(n, Vector3(4, 0, -11)))


# --- Béjaïa -------------------------------------------------------------------
# The Cap Carbon lighthouse: a rock out of the sea, the keeper's white house
# under red tiles, the tower with its gallery and lantern, and two beams that
# turn through the night.
static func lighthouse(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var rnd := b.rnd
	var peak := 30.0
	# the rock: a rough cone with a flat top
	var rock := Mason.new()
	var ph := rnd.randf() * TAU
	var sectors := 18
	var rings := 7
	var grid := []
	for j in rings + 1:
		var t := float(j) / rings   # 0 at the top's edge, 1 at the foot
		var row := []
		for i in sectors:
			var a := TAU * i / sectors
			var reach := 9.0 + (44.0 * (1.0 + 0.22 * sin(3.0 * a + ph) + 0.14 * sin(5.0 * a + ph * 2.0)) - 9.0) * pow(t, 0.85)
			var y := peak - (peak + 7.0) * pow(t, 1.25) + (sin(a * 7.0 + j * 1.7) * 2.2 + sin(a * 3.0 + j) * 1.6) * t * (1.0 - t) * 4.0
			row.append(Vector3(cos(a) * reach, y, sin(a) * reach))
		grid.append(row)
	for j in rings:
		for i in sectors:
			var i2 := (i + 1) % sectors
			var p0: Vector3 = grid[j][i]
			rock.quad(p0, grid[j][i2], grid[j + 1][i2], grid[j + 1][i], p0 * Vector3(1, 0, 1) + Vector3(0, 20, 0))
	for i in sectors:
		rock.tri(Vector3(0, peak, 0), grid[0][i], grid[0][(i + 1) % sectors], Vector3.UP)
	var rock_mesh := rock.commit(n, Kit.surface("rock"))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = rock_mesh.mesh.create_trimesh_shape()
	body.add_child(shape)
	n.add_child(body)
	# the keeper's house and the tower
	var m := Mason.new()
	var rf := Mason.new()
	var dk := Mason.new()
	var gl := Mason.new()
	dk.color = Mason.DARK
	m.slab(-6.5, 3.0, peak, peak + 4.6, -3.2, 3.2)
	m.slab(-6.8, 3.3, peak + 4.6, peak + 4.9, -3.5, 3.5)
	rf.quad(Vector3(-7.0, peak + 4.9, -3.7), Vector3(3.5, peak + 4.9, -3.7), Vector3(3.5, peak + 6.6, 0), Vector3(-7.0, peak + 6.6, 0), Vector3(0, 1, -1))
	rf.quad(Vector3(-7.0, peak + 4.9, 3.7), Vector3(3.5, peak + 4.9, 3.7), Vector3(3.5, peak + 6.6, 0), Vector3(-7.0, peak + 6.6, 0), Vector3(0, 1, 1))
	m.tri(Vector3(-6.8, peak + 4.9, -3.5), Vector3(-6.8, peak + 4.9, 3.5), Vector3(-6.8, peak + 6.5, 0), Vector3.LEFT)
	for k in 3:
		dk.box(Vector3(-5.0 + k * 2.6, peak + 2.4, -3.2), Vector3(0.9, 1.4, 0.1))
	dk.color = Color(0.3, 0.2, 0.12)
	dk.box(Vector3(1.6, peak + 1.1, -3.2), Vector3(1.0, 2.2, 0.1))
	var tc := Vector3(3.6, peak, 0)
	m.lathe([Vector2(2.6, 0), Vector2(2.6, 1.0), Vector2(2.3, 1.2), Vector2(1.8, 13.0), Vector2(2.9, 13.6), Vector2(2.9, 13.9), Vector2(1.6, 13.9)], 12, tc)
	m.color = Color(0.8, 0.14, 0.14)
	m.lathe([Vector2(2.22, 4.6), Vector2(2.12, 6.4)], 12, tc)
	m.lathe([Vector2(1.98, 9.4), Vector2(1.9, 11.0)], 12, tc)
	dk.color = Color(0.15, 0.15, 0.16)
	for k in 12:
		var a := TAU * k / 12
		dk.box(tc + Vector3(cos(a) * 2.8, 14.4, sin(a) * 2.8), Vector3(0.07, 1.0, 0.07))
		dk.box(tc + Vector3(cos(a) * 1.5, 15.2, sin(a) * 1.5), Vector3(0.08, 2.6, 0.08))
	dk.lathe([Vector2(2.84, 14.85), Vector2(2.84, 14.95), Vector2(2.76, 14.95)], 12, tc)
	gl.lathe([Vector2(1.45, 13.9), Vector2(1.45, 16.5)], 12, tc)
	m.lathe([Vector2(1.75, 16.5), Vector2(1.75, 16.8), Vector2(0.4, 18.2), Vector2(0.15, 18.4), Vector2(0.15, 19.4), Vector2(0, 19.6)], 12, tc)
	m.commit(n, Mason.flood("stucco", Color(1.0, 0.99, 0.96), y0 + peak, y0 + peak + 20.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.5, Vector3.ZERO, 1.0))
	rf.commit(n, Kit.surface("roof_tiles"))
	dk.commit(n, Mason.paint(0.8))
	gl.commit(n, Kit.glow(Color(1.0, 0.93, 0.6), 6.0, Color(0.8, 0.88, 0.9)))
	Kit.add_collision(n, Vector3(9.5, 5, 6.4), Vector3(-1.75, peak + 2.5, 0))
	Mason.solid_round(n, 2.6, 14.0, tc + Vector3(0, 7.0, 0))
	# the beams
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.albedo_color = Color(0, 0, 0)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	Kit.pools[beam_mat] = Color(0.2, 0.19, 0.11)
	var pivot := Node3D.new()
	pivot.position = tc + Vector3(0, 15.2, 0)
	n.add_child(pivot)
	for s in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.5
		cone.bottom_radius = 9.0
		cone.height = 150.0
		cone.radial_segments = 10
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		beam.mesh = cone
		beam.material_override = beam_mat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0, 0, -s * 76.0)
		beam.rotation.x = s * PI / 2
		pivot.add_child(beam)
	var spin := pivot.create_tween().set_loops()
	spin.tween_property(pivot, "rotation:y", TAU, 9.0).from(0.0)
	Mason.light(n, tc + Vector3(0, 15.2, 0), Color(1.0, 0.92, 0.6), 3.0, 40.0)
	Mason.flag(n, Vector3(-5.5, peak, 5.5), 7.0)


# Bab El Bahr, the old sea gate (the Porte Sarrasine): a tall pointed arch
# in a thick wall of weathered stone and brick, what is left of the
# ramparts on each side.
static func gate(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var y0 := Mason.world_y(n)
	var m := Mason.new()
	var brick := Color(0.92, 0.74, 0.62)
	# the gate: an outer arch, the passage a little narrower behind it
	m.arch(Vector3(0, 0, -3.0), 0.0, 15.0, 12.6, 0.6, 6.8, 10.0, "pointed", 0.0, false, 22)
	m.arch(Vector3(0, 0, -2.4), 0.0, 15.0, 12.6, 5.4, 5.6, 9.2, "pointed", 0.0, true, 22)
	m.color = brick
	m.arch(Vector3(0, 0, -3.12), 0.0, 8.4, 11.0, 0.12, 6.8, 10.0, "pointed", 0.0, false, 22)
	m.color = Color.WHITE
	# the broken top: what is left of the parapet
	m.slab(-7.8, 7.8, 12.6, 13.2, -3.3, 3.3)
	m.slab(-7.5, -2.0, 13.2, 14.6, -3.0, -2.2)
	m.slab(1.0, 5.0, 13.2, 14.2, -3.0, -2.2)
	m.merlons(Vector3(-7.5, 14.6, -2.6), Vector3(-2.0, 14.6, -2.6), 1.1, 1.0, 0.8, false, 0.9)
	m.slab(-7.5, 3.0, 13.2, 13.9, 2.2, 3.0)
	m.color = brick
	m.slab(-7.52, 7.52, 10.9, 11.3, -3.04, 3.04)
	m.color = Color.WHITE
	for s in [-1.0, 1.0]:
		# a buttress each side, then the rampart running down
		m.taper(Vector3(s * 8.6, 0, 0), Vector2(3.0, 7.6), Vector2(2.2, 6.4), 11.0)
		m.taper(Vector3(s * 13.0, 0, 0.6), Vector2(6.4, 4.4), Vector2(6.0, 3.6), 7.2 if s > 0 else 5.4)
		m.taper(Vector3(s * 18.4, 0, 0.6), Vector2(4.6, 4.2), Vector2(3.6, 3.4), 4.4 if s > 0 else 2.6)
		Kit.add_collision(n, Vector3(6.2, 12.6, 6.4), Vector3(s * 6.2, 6.3, 0))
		Kit.add_collision(n, Vector3(11, 5, 4.4), Vector3(s * 15.0, 2.5, 0.6))
		Kit.lamp(b.batch, Mason.world(n, Vector3(s * 9.0, 0, -6.5)), n.rotation.y + PI)
	m.merlons(Vector3(10.2, 7.2, -0.8), Vector3(15.8, 7.2, -0.8), 1.1, 1.0, 0.8, false, 0.9)
	m.commit(n, Mason.flood("stone_bricks", Color(1.22, 1.08, 0.88), y0, y0 + 15.0, Mason.WARM, Mason.WARM, Mason.WARM, 0.9, Vector3.ZERO, 0.8))
	Mason.light(n, Vector3(0, 4.5, 0), Color(1.0, 0.8, 0.5), 2.0, 12.0)
	b.groups.append(Mason.world(n, Vector3(5, 0, -9)))


# A beach: sand sloping down to the sea in front (-Z), parasols and
# sunbeds, a row of beach huts, a lifeguard's chair. { length: 160 }
static func beach(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	var length: float = lm.get("length", 160.0)
	var sand := Mason.new()
	var m := Mason.new()
	var foot := Vector3(0, -3.4, -36.0)
	var head := Vector3(0, -0.15, 0)
	sand.quad(Vector3(-length / 2, head.y, head.z), Vector3(length / 2, head.y, head.z), Vector3(length / 2, foot.y, foot.z), Vector3(-length / 2, foot.y, foot.z), Vector3.UP)
	for s in [-1.0, 1.0]:
		sand.quad(Vector3(s * length / 2, head.y, head.z), Vector3(s * length / 2, foot.y, foot.z), Vector3(s * length / 2, foot.y - 1.0, foot.z), Vector3(s * length / 2, foot.y - 1.0, head.z), Vector3(s, 0, 0))
	sand.commit(n, Kit.surface("sand", Color(1.3, 1.24, 1.12)))
	Mason.ramp(n, foot, head, length, 1.0)
	var slope := (head.y - foot.y) / (head.z - foot.z)
	var colors := [Color(0.82, 0.16, 0.2), Color(0.18, 0.42, 0.72), Color(0.98, 0.78, 0.2), Color(0.2, 0.55, 0.36), Color(0.95, 0.94, 0.9)]
	var count := int(length / 9.0)
	for k in count:
		var z := -9.0 - (k % 3) * 6.5
		var p := Vector3(-length / 2 + 6.0 + k * (length - 12.0) / maxf(1.0, count - 1), head.y + z * slope, z)
		# a parasol in two colours, two sunbeds under it
		m.color = Color(0.9, 0.9, 0.88)
		m.lathe([Vector2(0.04, 0), Vector2(0.04, 2.3), Vector2(0, 2.3)], 5, p)
		var c: Color = colors[k % colors.size()]
		for i in 8:
			m.color = c if i % 2 == 0 else Color(0.96, 0.95, 0.92)
			var a0 := TAU * i / 8
			var a1 := TAU * (i + 1) / 8
			var top := p + Vector3(0, 2.5, 0)
			var e0 := p + Vector3(cos(a0) * 1.9, 1.95, sin(a0) * 1.9)
			var e1 := p + Vector3(cos(a1) * 1.9, 1.95, sin(a1) * 1.9)
			m.tri(top, e0, e1, Vector3.UP)
			m.tri(top, e0, e1, Vector3.DOWN)
		for s in [-1.0, 1.0]:
			m.color = Color(0.95, 0.95, 0.93)
			m.box(p + Vector3(s * 1.0, 0.32, 0.4), Vector3(0.7, 0.08, 1.9))
			m.color = c
			m.box(p + Vector3(s * 1.0, 0.38, 0.5), Vector3(0.6, 0.06, 1.5))
			m.color = Color(0.95, 0.95, 0.93)
			m.box(p + Vector3(s * 1.0, 0.16, 1.1), Vector3(0.6, 0.3, 0.08))
			m.box(p + Vector3(s * 1.0, 0.16, -0.3), Vector3(0.6, 0.3, 0.08))
	# beach huts along the top, striped doors
	var huts := maxi(2, int(length / 40.0))
	for h in huts:
		var x0 := -length / 2 + 14.0 + h * (length - 28.0) / maxf(1.0, huts - 1)
		for k in 4:
			var x := x0 + (k - 1.5) * 2.5
			var c: Color = colors[(k + h) % 4]
			m.color = c.lerp(Color(0.97, 0.96, 0.93), 0.72)
			m.box(Vector3(x, 1.15, -3.0), Vector3(2.3, 2.3, 2.6))
			m.color = c
			m.box(Vector3(x, 1.0, -4.32), Vector3(0.9, 1.9, 0.06))
			m.quad(Vector3(x - 1.3, 2.3, -4.5), Vector3(x + 1.3, 2.3, -4.5), Vector3(x + 1.3, 3.1, -3.0), Vector3(x - 1.3, 3.1, -3.0), Vector3(0, 1, -1))
			m.quad(Vector3(x - 1.3, 2.3, -1.5), Vector3(x + 1.3, 2.3, -1.5), Vector3(x + 1.3, 3.1, -3.0), Vector3(x - 1.3, 3.1, -3.0), Vector3(0, 1, 1))
			m.color = Color(0.97, 0.96, 0.93)
			m.tri(Vector3(x - 1.15, 2.3, -4.3), Vector3(x + 1.15, 2.3, -4.3), Vector3(x, 3.0, -4.3), Vector3.FORWARD)
		Kit.add_collision(n, Vector3(10.2, 3, 2.8), Vector3(x0, 1.5, -3.0))
	# the lifeguard's chair and its flag
	var lg := Vector3(3.0, head.y - 17.0 * slope, -17.0)
	m.color = Color(0.96, 0.96, 0.94)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m.tube([lg + Vector3(sx * 0.9, 0, sz * 0.9), lg + Vector3(sx * 0.55, 2.6, sz * 0.55)], 0.06, 4)
	m.box(lg + Vector3(0, 2.6, 0), Vector3(1.4, 0.1, 1.4))
	m.box(lg + Vector3(0, 3.2, 0.65), Vector3(1.4, 1.1, 0.08))
	m.color = Color(0.85, 0.2, 0.2)
	m.box(lg + Vector3(0, 4.3, 0), Vector3(1.7, 0.08, 1.7))
	m.commit(n, Mason.paint(0.8))
	Mason.flag(n, lg + Vector3(1.2, 0, 1.0), 5.5)
	for k in 4:
		Kit.palm(b.batch, Mason.world(n, Vector3(-length / 2 + 8.0 + k * (length - 16.0) / 3.0, 0, 2.0)), 9.0, 60 + k)
	b.groups.append(Mason.world(n, Vector3(-10, head.y - 6.0 * slope, -6)))
