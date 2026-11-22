extends TestCase
# The real cities' maps (assets/maps, made by tools/osm_city.py) have what
# the game and the story need.

const IDS := ["alger", "oran", "constantine", "bejaia"]


func map(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/maps/%s/map.json" % id))


func test_every_city_has_a_map() -> void:
	for id in IDS:
		ok(RealCity.has_map(id), "a map for " + id)
		var m := map(id)
		ok(m.size[0] > 1000 and m.size[1] > 1000, id + " to be more than 1 km across")
		ok(m.buildings.size() > 20, id + " to have buildings")
		ok(FileAccess.file_exists("res://assets/maps/%s/roads.json" % id), id + " to have its streets")


func test_the_story_s_places_are_on_the_maps() -> void:
	for id in IDS:
		var here := {}
		for p in map(id).places:
			here[p.id] = true
		for step in StoryData.STEPS:
			if step.city != id:
				continue
			for key in ["at", "from", "to"]:
				if step.has(key) and step[key] is String and step[key] != "":
					ok(here.has(step[key]), "%s: the place %s (step %s)" % [id, step[key], step.id])
		ok(here.has("gare"), id + ": the station as a place")


func test_stations_homes_and_start_are_inside_the_map() -> void:
	for id in IDS:
		var m := map(id)
		var half_w: float = m.size[0] / 2 - 24
		var half_d: float = m.size[1] / 2 - 24
		var kinds := {}
		for mk in m.markers:
			kinds[mk.kind] = true
			ok(absf(mk.x) < half_w and absf(mk.z) < half_d, "%s: the %s marker inside the map" % [id, mk.kind])
		ok(kinds.has("station"), id + ": a station")
		for p in m.places:
			ok(absf(p.x) < half_w and absf(p.z) < half_d, "%s: the place %s inside the map" % [id, p.id])
		ok(absf(m.spawn[0]) < half_w and absf(m.spawn[2]) < half_d, id + ": the start inside the map")
		for spec in CityEconomy.HOUSES:
			if spec.city == id:
				ok(m.markers.any(func(mk): return mk.kind == "house" and mk.id == spec.id), "%s: the home %s" % [id, spec.id])
