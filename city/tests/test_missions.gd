extends TestCase

const PLACES := {"poste": Vector3(0, 0, 0), "port": Vector3(400, 0, 0), "casbah": Vector3(0, 0, 300)}


func game() -> Dictionary:
	return CitySave.new_game()


func job(kind := "delivery", from := "poste", to := "port") -> Dictionary:
	var rule: Dictionary = CityEconomy.JOBS[kind]
	var dist: float = PLACES[from].distance_to(PLACES[to])
	return {"id": "x", "kind": kind, "client": "Amina", "from": from, "to": to, "dist": dist, "pay": Missions.round5(rule.base + dist * rule.per_m)}


func test_offers_are_three_different_kinds_between_two_places() -> void:
	var offers := Missions.offers(PLACES, always(0.0))
	eq(offers.size(), CityEconomy.OFFERS, "count")
	eq(offers.map(func(o): return o.kind), ["delivery", "ride", "repair"], "kinds")
	ok(offers.all(func(o): return o.from != o.to), "two places")
	eq(offers[0].pay, Missions.round5(80 + 400 * 0.25), "pay by distance")


func test_a_delivery_from_pickup_to_dropoff_pays_with_a_time_bonus() -> void:
	var s := game()
	var j := job()
	eq(Missions.accept(s, j, PLACES, Vector3(0, 0, 100)).ok, true, "accepted")
	eq(Missions.accept(s, j, PLACES, Vector3.ZERO).why, "busy", "one at a time")
	eq(s.mission.deadline, roundi(500 / 8.0 + 30), "time for the whole trip")
	eq(Missions.target(s), "poste", "go to the pickup")
	eq(Missions.reach(s, "port"), {}, "not the pickup")
	eq(Missions.reach(s, "poste").stage, "dropoff", "picked up")
	eq(Missions.target(s), "port", "now the drop-off")
	s.played = s.mission.deadline / 2.0
	var coins: int = s.coins
	var r := Missions.reach(s, "port")
	eq(r.on_time, true, "on time")
	eq(r.coins, Missions.round5(j.pay * 1.25), "half the time left: +25%")
	eq(s.coins, coins + r.coins, "paid")
	eq(s.mission, {}, "done")
	eq(s.stats.jobs, 1, "counted")


func test_a_late_job_still_pays_half() -> void:
	var s := game()
	var j := job("ride")
	Missions.accept(s, j, PLACES, Vector3.ZERO)
	Missions.reach(s, "poste")
	s.played = s.mission.deadline + 10
	var r := Missions.reach(s, "port")
	eq([r.on_time, r.coins], [false, Missions.round5(j.pay * 0.5)], "half")
	eq(s.stats.late, 1, "counted late")


func test_a_repair_needs_work_at_the_client() -> void:
	var s := game()
	var j := job("repair", "casbah", "poste")
	Missions.accept(s, j, PLACES, Vector3.ZERO)
	Missions.reach(s, "casbah")
	eq(Missions.reach(s, "poste").stage, "work", "work to do")
	eq(Missions.work(s, 1.5).left, 2.5, "still working")
	var r := Missions.work(s, 3.0)
	eq(r.done, true, "fixed")
	eq(r.kind, "repair", "a repair")


func test_a_home_in_the_city_adds_10_percent() -> void:
	var s := game()
	s.houses = ["babeloued"]
	var j := job()
	Missions.accept(s, j, PLACES, PLACES.poste)
	Missions.reach(s, "poste")
	s.played = s.mission.deadline
	eq(Missions.reach(s, "port").coins, Missions.round5(j.pay * 1.1), "+10% at home in Algiers")


func test_cars_and_houses() -> void:
	var s := game()
	eq(CityShop.buy_car(s, "berline").why, "coins", "too poor")
	s.coins = 5000
	var r := CityShop.buy_car(s, "berline")
	eq([r.ok, r.price, s.coins, s.car], [true, 3000, 2000, "berline"], "bought and driving it")
	eq(CityShop.buy_car(s, "petite").price, 0, "switching to an owned car is free")
	eq(s.car, "petite", "switched")
	eq(CityShop.buy_house(s, "babeloued").why, "coins", "a home costs 2,500")
	s.coins = 3000
	eq(CityShop.buy_house(s, "babeloued").ok, true, "a home in Bab El Oued")
	eq(CityShop.buy_house(s, "babeloued").why, "owned", "once")


func test_the_train_is_free_to_a_city_with_a_home() -> void:
	var s := game()
	s.unlocked = CityEconomy.CITIES.duplicate()  # as when the story has opened them
	eq(CityShop.travel(s, "alger").why, "here", "already here")
	var r := CityShop.travel(s, "oran")
	eq([r.ok, r.price, s.city, s.coins], [true, 200, "oran", 300], "train to Oran")
	s.houses = ["babeloued"]
	eq(CityShop.travel(s, "alger").price, 0, "free home to Algiers")
	s.mission = {"kind": "ride"}
	eq(CityShop.travel(s, "oran").why, "busy", "not during a job")


func test_save_round_trip() -> void:
	var s := game()
	s.coins = 1234
	s.houses = ["gouraya"]
	CitySave.save_game(s, "user://test_city.json")
	var loaded := CitySave.load_game("user://test_city.json")
	eq(loaded.fresh, false, "loaded")
	eq(loaded.state, s, "same")
	DirAccess.remove_absolute("user://test_city.json")
