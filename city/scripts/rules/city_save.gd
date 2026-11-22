# The save: one JSON file (user://city_save.json), as in De9De9 Adventure.
class_name CitySave

const PATH := "user://city_save.json"
# 2: the story (state.story) and the cities the train goes to (state.unlocked)
const VERSION := 2


static func new_game() -> Dictionary:
	return {
		"version": VERSION,
		"coins": CityEconomy.START_COINS,
		"totalEarned": 0,
		"city": "alger",
		"cars": ["petite"],
		"car": "petite",
		"houses": [],
		"mission": {},
		"played": 0.0,
		"hour": 17.5,
		"stats": {"jobs": 0, "late": 0},
		"story": Story.new_state(),
		"unlocked": ["alger"],
	}


static func load_game(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"state": new_game(), "fresh": true}
	var raw := FileAccess.get_file_as_string(path)
	var saved = JSON.parse_string(raw)
	if typeof(saved) != TYPE_DICTIONARY:
		var keep := FileAccess.open(path + ".unreadable", FileAccess.WRITE)
		if keep:
			keep.store_string(raw)
		return {"state": new_game(), "fresh": true}
	return {"state": fill_in(upgrade(whole(saved)), new_game()), "fresh": false}


static func save_game(state: Dictionary, path := PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state))
	return true


# Brings a save from an older version up to date. A save from before the
# story starts it at its first step (fill_in gives it a new state.story),
# and keeps the train going to the cities the player already lives in.
static func upgrade(saved: Dictionary) -> Dictionary:
	if int(saved.get("version", 1)) < 2 and not saved.has("unlocked"):
		var open := ["alger"]
		var known: Array = [saved.get("city", "alger")]
		var houses = saved.get("houses", [])
		for house in CityEconomy.HOUSES:
			if typeof(houses) == TYPE_ARRAY and houses.has(house.id):
				known.append(house.city)
		for city in known:
			if CityEconomy.CITIES.has(city) and not open.has(city):
				open.append(city)
		saved.unlocked = open
	saved.version = VERSION
	return saved


static func fill_in(saved: Dictionary, defaults: Dictionary) -> Dictionary:
	for key in defaults:
		if not saved.has(key):
			saved[key] = defaults[key]
		elif typeof(defaults[key]) == TYPE_DICTIONARY and typeof(saved[key]) == TYPE_DICTIONARY and not defaults[key].is_empty():
			fill_in(saved[key], defaults[key])
	return saved


# JSON reads every number as a float; counts and prices are whole.
static func whole(value):
	match typeof(value):
		TYPE_DICTIONARY:
			for key in value:
				value[key] = whole(value[key])
		TYPE_ARRAY:
			for i in value.size():
				value[i] = whole(value[i])
		TYPE_FLOAT:
			if value == floorf(value) and absf(value) < 9.0e15:
				return int(value)
	return value
