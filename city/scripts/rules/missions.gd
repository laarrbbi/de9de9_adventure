# De9De9 jobs in the city: offers, the job under way, and pay. Positions of
# places come from the city being played (a place id → Vector3), so the
# rules stay testable. Times are seconds of play (state.played).
#
# A job: { id, kind, client, from, to, pay, dist }
# Under way, it also has: stage ("pickup" → "dropoff" → "work" for a
# repair), started, deadline.
class_name Missions


static func _random(rng: Callable) -> float:
	return rng.call() if rng.is_valid() else randf()


static func _pick(list: Array, rng: Callable):
	return list[mini(floori(_random(rng) * list.size()), list.size() - 1)]


static func round5(n: float) -> int:
	return maxi(5, roundi(n / 5.0) * 5)


# Jobs offered now in a city: different kinds, between two different places.
static func offers(places: Dictionary, rng := Callable()) -> Array:
	var ids: Array = places.keys()
	var kinds: Array = CityEconomy.JOBS.keys()
	var out := []
	for i in CityEconomy.OFFERS:
		var from = _pick(ids, rng)
		var others := ids.filter(func(p): return p != from)
		var to = _pick(others, rng) if not others.is_empty() else from
		var kind: String = kinds[i % kinds.size()] if i < kinds.size() else _pick(kinds, rng)
		var dist: float = places[from].distance_to(places[to])
		var job: Dictionary = CityEconomy.JOBS[kind]
		out.append({
			"id": "%s-%s-%s" % [kind, from, to], "kind": kind, "client": _pick(CityEconomy.CLIENTS, rng),
			"from": from, "to": to, "dist": roundi(dist),
			"pay": round5(job.base + dist * job.per_m),
		})
	return out


# Seconds allowed for a job, counting the way to the pickup from `at`.
static func time_allowed(job: Dictionary, places: Dictionary, at: Vector3) -> int:
	var rule: Dictionary = CityEconomy.JOBS[job.kind]
	var way: float = at.distance_to(places[job.from]) + places[job.from].distance_to(places[job.to])
	return roundi(way / rule.speed + rule.extra + rule.get("work", 0.0))


static func accept(state: Dictionary, job: Dictionary, places: Dictionary, at: Vector3) -> Dictionary:
	if not state.mission.is_empty():
		return {"ok": false, "why": "busy"}
	var m := job.duplicate()
	m.stage = "pickup"
	m.started = state.played
	m.deadline = state.played + time_allowed(job, places, at)
	state.mission = m
	return {"ok": true, "mission": m}


# The place the player must reach now, or "".
static func target(state: Dictionary) -> String:
	var m: Dictionary = state.mission
	if m.is_empty():
		return ""
	return m.from if m.stage == "pickup" else m.to


static func time_left(state: Dictionary) -> float:
	return state.mission.deadline - state.played if not state.mission.is_empty() else 0.0


# The player reached a place. Moves the job on, and pays when it's done.
# Returns { stage } while under way, the pay result when finished, or {}.
static func reach(state: Dictionary, place: String) -> Dictionary:
	var m: Dictionary = state.mission
	if m.is_empty() or place != target(state):
		return {}
	if m.stage == "pickup":
		m.stage = "dropoff"
		return {"stage": "dropoff"}
	if m.kind == "repair":
		m.stage = "work"
		m.work_left = CityEconomy.JOBS.repair.work
		return {"stage": "work"}
	return finish(state)


# A repair: the player holds the Fix button. Returns the pay when done.
static func work(state: Dictionary, seconds: float) -> Dictionary:
	var m: Dictionary = state.mission
	if m.is_empty() or m.stage != "work":
		return {}
	m.work_left -= seconds
	return finish(state) if m.work_left <= 0.0 else {"stage": "work", "left": m.work_left}


static func pay_for(state: Dictionary, m: Dictionary) -> Dictionary:
	var allowed: float = m.deadline - m.started
	var left: float = m.deadline - state.played
	var on_time := left >= 0.0
	var share := CityEconomy.TIME_BONUS_MAX * clampf(left / allowed, 0.0, 1.0) if on_time else 0.0
	var house := CityEconomy.HOUSE_BONUS if owns_house_in(state, state.city) else 0.0
	var coins: float = m.pay * (1.0 + share + house) if on_time else m.pay * CityEconomy.LATE_PAY
	return {"coins": round5(coins), "on_time": on_time, "bonus": share, "house": house}


static func finish(state: Dictionary) -> Dictionary:
	var result := pay_for(state, state.mission)
	Wallet.earn(state, result.coins)
	state.stats.jobs += 1
	if not result.on_time:
		state.stats.late += 1
	result.done = true
	result.kind = state.mission.kind
	state.mission = {}
	return result


static func cancel(state: Dictionary) -> void:
	state.mission = {}


static func owns_house_in(state: Dictionary, city: String) -> bool:
	for house in CityEconomy.HOUSES:
		if house.city == city and state.houses.has(house.id):
			return true
	return false
