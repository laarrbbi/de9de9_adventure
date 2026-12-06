# The models of the city's actors: the vehicles (modelled in Blender, see
# car_models.gd: cars with Algerian plates, the minibus, the tram) and the
# people of the city (modelled in Blender too, see people.gd). Each faces -Z.
class_name Models

const GLASS := Color("#24384a")
const TYRE := Color("#1c1f22")


static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return Kit.piece(parent, "box", Kit.at(pos, size), mat)


static func paint_material(c: Color) -> StandardMaterial3D:
	return CarModels.paint_material(c)


static func glass_material() -> StandardMaterial3D:
	return CarModels.glass_material()


# A car: a body in glossy paint with dark glass all round, four wheels
# (meta "wheels": front-left, rear-left, front-right, rear-right, so they
# can spin and steer), lamps that come on at night, and a plate
# "12345 116 16" front and back. Kinds: petite, berline, taxi, suv, sport,
# minibus.
static func car(kind: String, paint: Color, plate: String, rnd: RandomNumberGenerator) -> Node3D:
	return CarModels.car(kind, paint, plate, rnd)


# A parked car in one light mesh, to be drawn many times: its first surface
# is the paint and takes each copy's colour.
static func parked(kind: String) -> ArrayMesh:
	return CarModels.parked(kind)


# An Algerian plate: serial, type and year, wilaya.
static func plate(city_code: String, rnd: RandomNumberGenerator) -> String:
	return "%05d %d%02d %s" % [rnd.randi_range(10000, 99999), rnd.randi_range(1, 2), rnd.randi_range(5, 24), city_code]


# The tram: three white cars with a red band, as in Algiers and Oran.
static func tram() -> Node3D:
	return CarModels.tram()


# --- People ---------------------------------------------------------------
# People are modelled and animated in Blender (tools/blender/people.py);
# People dresses them, colours them and makes them walk.

# Somebody of the street, feet at y = 0, facing -z.
static func person(rnd: RandomNumberGenerator) -> Node3D:
	return People.person(rnd)


# `phase` grows by four for each metre walked; `amount`: 0 standing, 1 walking.
static func walk(model: Node3D, phase: float, amount: float) -> void:
	People.walk(model, phase, amount)
