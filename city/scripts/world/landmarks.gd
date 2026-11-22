# The landmarks of Algiers, Oran, Constantine and Béjaïa. Each takes the
# builder and its line in cities.gd: { kind, at: [x, z], yaw, y, ... }, and
# is built under a node placed and turned for it: a landmark faces -Z before
# its yaw is applied, with the ground at its y = 0. The monuments themselves
# are in monuments_alger.gd, monuments_oran.gd and monuments_east.gd, built
# by the Mason (mason.gd) as a few detailed meshes; they light up at night,
# several in green, white and red as Algiers does.
#
# Of the builder a landmark only uses: batch (palms, lamps, garlands), rnd,
# groups (where people stand), height_at(x, z) and add_child.
class_name Landmarks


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


# An Algerian flag on a pole `height` tall at `pos`, waving; with `hanging`,
# on a short pole leaning out from a facade at `pos`, towards -Z turned by
# `yaw`. `parent` is a node, or a Batch for many flags (pos is then in the
# city's space).
static func flag(parent: Variant, pos: Vector3, height := 8.0, yaw := 0.0, hanging := false) -> void:
	Mason.flag(parent, pos, height, yaw, hanging)


# A string of green, white and red bulbs between two points (in the city's
# space), sagging in the middle; they glow at night.
static func garland(batch: Batch, from: Vector3, to: Vector3, sag := -1.0) -> void:
	Mason.garland(batch, from, to, sag)


# --- Algiers ----------------------------------------------------------------
# The Grande Poste, neo-Moorish and white: red gallery, green tower at night.
static func grande_poste(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.grande_poste(b, n, lm)


# Maqam Echahid: three concrete palm leaves, 92 m, on their esplanade.
static func maqam(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.maqam(b, n, lm)


# Djamaa El Djazair: the 265 m minaret, the court, the prayer hall's dome.
static func djamaa(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.djamaa(b, n, lm)


# El Aurassi: the long white hotel on the hill.
static func aurassi(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.aurassi(b, n, lm)


# Notre-Dame d'Afrique, on the hill above Bab El Oued.
static func notre_dame(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.notre_dame(b, n, lm)


# The port: gantry cranes and containers.
static func port(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.port(b, n, lm)


# A station for the train between cities. { label }
static func station(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.station(b, n, lm)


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
	MonumentsAlger.minaret(b, n, lm)


# An alley of the Casbah (a set piece): { length: 70, drop: 18, width: 4 }; it
# goes down from the landmark's place towards -Z, open at the bottom.
static func casbah_alley(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsAlger.casbah_alley(b, n, lm)


# --- Oran ---------------------------------------------------------------------
# The Hôtel de Ville, with its two lions on the steps.
static func hotel_de_ville(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.hotel_de_ville(b, n, lm)


# Santa Cruz: the fort on the summit, the chapel below. { chapel: [x, z], search }
static func santa_cruz(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.santa_cruz(b, n, lm)


# Oran's glass towers. { heights: [86, 72, 64] }
static func towers(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.towers(b, n, lm)


# The column of the Place du 1er Novembre, in its basin.
static func column(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.column(b, n, lm)


# The theatre (the opera) of the Place du 1er Novembre.
static func opera(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.opera(b, n, lm)


# A record shop on a street corner: put it at a building's corner, on the
# pavement, turned so that -Z points out across the corner. { wing: 7 }
static func record_shop(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsOran.record_shop(b, n, lm)


# --- Constantine ------------------------------------------------------------
# The Sidi M'Cid suspension bridge, along x. { span }
static func sidi_mcid(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.sidi_mcid(b, n, lm)


# The Sidi Rached viaduct of stone arches, along x. { span, depth }
static func sidi_rached(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.sidi_rached(b, n, lm)


# The Emir Abdelkader Mosque: two minarets of 107 m and a great dome.
static func emir_mosque(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.emir_mosque(b, n, lm)


# The war memorial: a triumphal arch with a winged Victory on top.
static func monument(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.monument(b, n, lm)


# --- Béjaïa -------------------------------------------------------------------
# The Cap Carbon lighthouse on its rock, with its turning beams.
static func lighthouse(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.lighthouse(b, n, lm)


# Bab El Bahr, the old sea gate: a pointed stone arch.
static func gate(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.gate(b, n, lm)


# A sandy beach down to the sea, with parasols and huts. { length: 160 }
static func beach(b: CityBuilder, n: Node3D, lm: Dictionary) -> void:
	MonumentsEast.beach(b, n, lm)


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
