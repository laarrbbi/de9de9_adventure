# Cars, homes and the train. Each returns { ok = true, ... } or
# { ok = false, why, ...details }.
class_name CityShop


static func no(why: String, details := {}) -> Dictionary:
	var out := {"ok": false, "why": why}
	out.merge(details)
	return out


static func car(id: String) -> Dictionary:
	for c in CityEconomy.CARS:
		if c.id == id:
			return c
	return {}


static func house(id: String) -> Dictionary:
	for h in CityEconomy.HOUSES:
		if h.id == id:
			return h
	return {}


static func buy_car(state: Dictionary, id: String) -> Dictionary:
	var c := car(id)
	if c.is_empty():
		return no("missing")
	if state.cars.has(id):
		state.car = id
		return {"ok": true, "id": id, "price": 0}
	if not Wallet.spend(state, c.price):
		return no("coins", {"short": c.price - state.coins})
	state.cars.append(id)
	state.car = id
	return {"ok": true, "id": id, "price": c.price}


static func buy_house(state: Dictionary, id: String) -> Dictionary:
	var h := house(id)
	if h.is_empty():
		return no("missing")
	if state.houses.has(id):
		return no("owned")
	if not Wallet.spend(state, h.price):
		return no("coins", {"short": h.price - state.coins})
	state.houses.append(id)
	return {"ok": true, "id": id, "price": h.price}


static func travel_cost(state: Dictionary, city: String) -> int:
	return 0 if Missions.owns_house_in(state, city) else CityEconomy.TRAVEL_COST


static func travel(state: Dictionary, city: String) -> Dictionary:
	if not CityEconomy.CITIES.has(city):
		return no("missing")
	if state.city == city:
		return no("here")
	if not state.mission.is_empty():
		return no("busy")
	var cost := travel_cost(state, city)
	if not Wallet.spend(state, cost):
		return no("coins", {"short": cost - state.coins})
	state.city = city
	return {"ok": true, "city": city, "price": cost}
