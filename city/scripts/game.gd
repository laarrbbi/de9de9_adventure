# The game (autoload "Game"): the save, play time, and what the player does
# with jobs, homes, cars and the train. The 3D world (main.gd) tells it
# where Nemla is and which places the city has.
extends Node

signal changed
signal toasted(text: String, kind: String)
signal travelled(city: String)
signal car_changed

const SAVE_EVERY := 15.0

var state: Dictionary = {}
var fresh := false
var places := {}        # place id → Vector3, in the current city
var place_names := {}   # place id → name
var offers := []
var save_path := CitySave.PATH  # where persist() writes; tests point it elsewhere


func _ready() -> void:
	if OS.get_cmdline_args().has("res://tests/run_tests.gd"):
		return
	var loaded := CitySave.load_game()
	state = loaded.state
	fresh = loaded.fresh
	var timer := Timer.new()
	timer.wait_time = SAVE_EVERY
	timer.autostart = true
	timer.timeout.connect(persist)
	add_child(timer)


func _process(delta: float) -> void:
	if not state.is_empty():
		state.played += delta


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		persist()


func persist() -> void:
	if not state.is_empty() and not CitySave.save_game(state, save_path):
		toast(W.t("toast.noSave"))


func toast(text: String, kind := "") -> void:
	toasted.emit(text, kind)


func refused(result: Dictionary) -> bool:
	if result.ok:
		return false
	Sfx.no()
	var vars := result.duplicate()
	if vars.has("short"):
		vars.short = W.num(vars.short)
	if vars.has("city"):
		vars.city = W.t("city." + str(vars.city))
	toast(W.t("why." + result.why, vars))
	return true


func place_name(id: String) -> String:
	return place_names.get(id, id)


# What the player should do now for the job, e.g. "Pick up Amina".
func stage_text() -> String:
	var m: Dictionary = state.mission
	if m.is_empty():
		return ""
	return W.t("stage.%s.%s" % [m.kind, m.stage], {"client": m.client})


func refresh_offers() -> void:
	offers = Missions.offers(places)
	changed.emit()


func accept(index: int, at: Vector3) -> void:
	if index >= offers.size():
		return
	var result := Missions.accept(state, offers[index], places, at)
	if refused(result):
		return
	Sfx.coins()
	toast(W.t("toast.accepted", {"what": stage_text() + " · " + place_name(Missions.target(state))}), "gold")
	offers.remove_at(index)
	changed.emit()


func cancel() -> void:
	Missions.cancel(state)
	Sfx.no()
	toast(W.t("toast.cancelled"))
	refresh_offers()


# Nemla reached the job's place.
func reach(place: String) -> void:
	var result := Missions.reach(state, place)
	if result.is_empty():
		return
	if result.get("done", false):
		_paid(result)
	else:
		Sfx.tap()
		toast(W.t("toast.next", {"what": stage_text() + ("" if result.stage == "work" else " · " + place_name(Missions.target(state)))}), "gold")
	changed.emit()


func work(seconds: float) -> void:
	var result := Missions.work(state, seconds)
	if result.get("done", false):
		_paid(result)
		changed.emit()


func _paid(result: Dictionary) -> void:
	Sfx.coins()
	Sfx.level_up()
	toast(W.t("toast.paid" if result.on_time else "toast.paidLate", {"coins": W.num(result.coins)}), "gold")
	get_tree().call_group("nemla", "cheer")  # Nemla is happy (NemlaModel)
	persist()
	if offers.size() < CityEconomy.OFFERS:
		refresh_offers()


func buy_car(id: String) -> void:
	var owned: bool = state.cars.has(id)
	var result := CityShop.buy_car(state, id)
	if refused(result):
		return
	if owned:
		Sfx.tap()
	else:
		Sfx.coins()
		toast(W.t("toast.boughtCar", {"car": W.t("car." + id)}), "gold")
	car_changed.emit()
	changed.emit()
	persist()


func buy_house(id: String) -> void:
	var result := CityShop.buy_house(state, id)
	if refused(result):
		return
	Sfx.level_up()
	toast(W.t("toast.boughtHome", {"home": W.t("home." + id)}), "gold")
	changed.emit()
	persist()


func sleep_at_home() -> void:
	Sfx.sleep()
	toast(W.t("toast.slept"), "gold")
	persist()


func travel(city: String) -> void:
	var result := CityShop.travel(state, city)
	if refused(result):
		return
	Sfx.wake()
	persist()
	travelled.emit(city)
	toast(W.t("toast.train", {"city": W.t("city." + city)}), "gold")


func bump(_speed: float) -> void:
	Sfx.no()
