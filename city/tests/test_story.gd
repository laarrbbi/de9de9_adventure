extends TestCase

const DAY := 12.0
const NIGHT := 21.0


func game() -> Dictionary:
	return CitySave.new_game()


# A game where the story is at the step called `id`, with Nemla in its city.
func at_step(id: String) -> Dictionary:
	var s := game()
	for i in StoryData.STEPS.size():
		var step: Dictionary = StoryData.STEPS[i]
		if step.id == id:
			s.story.step = i
			s.story.stage = Story.STAGES[step.kind][0]
			s.story.intro = Story.chapter_index(step.chapter)
			if step.kind != "travel":
				s.city = step.city
			return s
	failures.append("no step called " + id)
	return s


func place_ids(city: String) -> Array:
	return Cities.get_city(city).places.map(func(p): return p.id)


func check_lines(lines, what: String) -> void:
	ok(typeof(lines) == TYPE_ARRAY, what + " to be a list of lines")
	ok(lines.size() <= 5, what + " to have 5 lines at most")
	ok(lines.is_empty() or lines.size() >= 2, what + " to have at least 2 lines")
	for line in lines:
		ok(typeof(line) == TYPE_ARRAY and line.size() == 2, what + " lines to be [speaker, text]")
		ok(StoryData.CHARACTERS.has(line[0]), "%s: a speaker called %s" % [what, line[0]])
		ok(line[1].length() > 0 and line[1].length() <= StoryData.MAX_LINE, "%s: a line of 1 to %d letters, not %d (%s)" % [what, StoryData.MAX_LINE, line[1].length(), line[1]])


# Plays one whole step with the rules, the way the game does. Returns what
# the step gave when it was done.
func play_step(s: Dictionary) -> Dictionary:
	var step := Story.current(s)
	var places := place_ids(s.city)
	if step.kind != "travel":
		ok(places.has(Story.target(s)), "%s: a place called %s in %s" % [step.id, Story.target(s), s.city])
	match step.kind:
		"talk":
			return Story.reach(s, Story.target(s))
		"deliver":
			eq(Story.reach(s, step.to), {}, step.id + ": the drop-off before the pickup does nothing")
			eq(Story.reach(s, step.from).get("stage"), "dropoff", step.id + ": picked up")
			return Story.reach(s, Story.target(s))
		"ride":
			eq(Story.reach(s, step.from).get("why"), "car", step.id + ": a ride needs the car")
			eq(Story.reach(s, step.from, true).get("stage"), "dropoff", step.id + ": picked up by car")
			eq(Story.reach(s, step.to).get("why"), "car", step.id + ": the car all the way")
			return Story.reach(s, step.to, true)
		"repair":
			eq(Story.work(s, 1.0), {}, step.id + ": no fixing before getting there")
			eq(Story.reach(s, step.at).get("stage"), "work", step.id + ": work to do")
			eq(Story.work(s, step.seconds / 2.0).get("left"), step.seconds / 2.0, step.id + ": half fixed")
			return Story.work(s, step.seconds)
		"night":
			eq(Story.reach(s, step.at, false, DAY).get("stage"), "wait", step.id + ": there by day")
			eq(Story.reach(s, step.at, false, DAY + 1.0).get("why"), "day", step.id + ": not night yet")
			return Story.reach(s, step.at, false, NIGHT)
		"travel":
			eq(Story.target(s), StoryData.STATION, step.id + ": the way to the station")
			ok(places.has(StoryData.STATION), "a station place in " + s.city)
			eq(Story.arrive(s), {}, step.id + ": not there yet")
			eq(CityShop.travel(s, step.city).get("ok"), true, step.id + ": the train to " + step.city)
			return Story.arrive(s)
	return {}


func test_the_cast_is_complete() -> void:
	for id in ["nemla", "lina", "zohra", "said", "yacine", "hamid", "nesrine"]:
		ok(StoryData.CHARACTERS.has(id), "a character called " + id)
	for id in StoryData.CHARACTERS:
		var c: Dictionary = StoryData.CHARACTERS[id]
		ok(c.get("name", "") != "" and c.get("role", "") != "", id + " to have a name and a role")
		ok(Color.html_is_valid(c.get("color", "")), id + " to have a colour")


func test_every_step_is_valid() -> void:
	var seen := {}
	var chapter := 0
	var per_chapter := {}
	ok(StoryData.STEPS.size() >= 28 and StoryData.STEPS.size() <= 36, "28 to 36 steps, not %d" % StoryData.STEPS.size())
	for step in StoryData.STEPS:
		var id: String = step.get("id", "")
		ok(id != "" and not seen.has(id), "a step id used once: " + id)
		seen[id] = true
		ok(Story.KINDS.has(step.get("kind")), id + ": a known kind")
		ok(CityEconomy.CITIES.has(step.get("city")), id + ": a known city")
		var index := Story.chapter_index(step.get("chapter", ""))
		ok(index >= chapter and index <= chapter + 1, id + ": chapters in order")
		chapter = maxi(chapter, index)
		per_chapter[index] = per_chapter.get(index, 0) + 1
		for key in ["objective", "then"]:
			if step.has(key) or key == "objective":
				var text: String = step.get(key, "")
				ok(text.length() > 0 and text.length() <= StoryData.MAX_OBJECTIVE, "%s: %s of 1 to %d letters, not %d" % [id, key, StoryData.MAX_OBJECTIVE, text.length()])
		ok(step.get("hint", "").length() > 0 and step.get("hint", "").length() <= StoryData.MAX_LINE, "%s: a hint of 1 to %d letters, not %d" % [id, StoryData.MAX_LINE, step.get("hint", "").length()])
		check_lines(step.get("before", []), id + " before")
		check_lines(step.get("after", []), id + " after")
		var reward: Dictionary = step.get("reward", {})
		ok(typeof(reward.get("coins")) == TYPE_INT and reward.coins >= 0, id + ": a reward in coins")
		ok(not reward.has("unlock") or CityEconomy.CITIES.has(reward.unlock), id + ": unlocks a known city")
		match step.kind:
			"deliver", "ride":
				ok(step.has("from") and step.has("to") and step.from != step.to, id + ": two different places")
				ok(step.has("then"), id + ": a second objective")
				ok(not step.get("before", []).is_empty() or not step.get("after", []).is_empty(), id + ": something said")
			"repair":
				ok(step.has("at") and step.get("seconds", 0.0) > 0.0, id + ": a place and seconds of work")
				ok(step.has("then"), id + ": a second objective")
			"night":
				ok(step.has("at") and step.has("then"), id + ": a place and a second objective")
				ok(not step.get("after", []).is_empty(), id + ": something said when night comes")
			"talk":
				ok(step.has("at") and not step.get("before", []).is_empty(), id + ": a place and something said")
			"travel":
				ok(Story.places(step).is_empty(), id + ": no place of its own")
	eq(chapter, StoryData.CHAPTERS.size() - 1, "every chapter is played")
	for i in StoryData.CHAPTERS.size():
		var c: Dictionary = StoryData.CHAPTERS[i]
		ok(per_chapter.get(i, 0) >= 4, "chapter %s to have at least 4 steps" % c.id)
		ok(c.get("title", "") != "" and CityEconomy.CITIES.has(c.get("city")), "chapter %s to have a title and a city" % c.id)
		check_lines(c.get("intro", []), "chapter %s intro" % c.id)
	eq(StoryData.STEPS[StoryData.STEPS.size() - 1].kind, "night", "the story ends on the Night of Lights")


func test_every_place_is_in_its_city() -> void:
	for city in CityEconomy.CITIES:
		ok(place_ids(city).has(StoryData.STATION), "a station place in " + city)
	for step in StoryData.STEPS:
		var ids := place_ids(step.city)
		for place in Story.places(step):
			ok(ids.has(place), "%s: a place called %s in %s" % [step.id, place, step.city])
	# the places the story adds to the cities
	var added := {"alger": ["gare", "place_martyrs", "jardin_essai"], "oran": ["gare", "disquaire", "santa_cruz"],
		"constantine": ["gare", "universite"], "bejaia": ["gare", "cap_carbon", "yemma_gouraya"]}
	for city in added:
		for place in added[city]:
			ok(place_ids(city).has(place), "%s to have the place %s" % [city, place])
	for city in CityEconomy.CITIES:
		var data: Dictionary = Cities.get_city(city)
		var station: Array = data.markers.filter(func(m): return m.kind == "station")
		var gare: Array = data.places.filter(func(p): return p.id == StoryData.STATION)
		if not station.is_empty() and not gare.is_empty():
			eq(gare[0].at, station[0].at, "the station place of %s is at its station" % city)


func test_a_new_game_starts_the_story() -> void:
	var s := game()
	eq(s.story, {"step": 0, "stage": "go", "done": false, "intro": -1, "work_left": 0.0}, "the first step")
	eq(s.unlocked, ["alger"], "only Algiers is open")
	eq(Story.current(s).id, StoryData.STEPS[0].id, "the first step is under way")
	var intro := Story.intro(s)
	eq([intro.chapter, intro.title], [0, StoryData.CHAPTERS[0].title], "the first chapter's title")
	eq(Story.intro(s), {}, "shown once")
	eq(Story.progress(s), {"step": 1, "steps": StoryData.STEPS.size(), "chapter": 1, "chapters": 5, "chapters_done": 0, "done": false}, "progress")
	eq(Story.hint(s).speaker, "lina", "Lina gives the hint")


func test_a_talk_step_is_done_on_getting_there() -> void:
	var s := at_step("zohra")
	var step := Story.current(s)
	eq(Story.target(s), "place_martyrs", "where to go")
	eq(Story.objective(s), {"text": step.objective, "place": "place_martyrs", "city": "alger", "away": false}, "the objective")
	eq(Story.reach(s, "casbah"), {}, "another place does nothing")
	var coins: int = s.coins
	var r := Story.reach(s, "place_martyrs")
	eq([r.ok, r.done, r.id, r.coins, r.unlock, r.finished], [true, true, "zohra", 50, "", false], "done and paid")
	eq(r.lines, step.before, "its lines")
	eq(s.coins, coins + 50, "coins in the wallet")
	eq(s.totalEarned, 50, "counted as earned")
	eq(Story.current(s).id, "pastries", "on to the next step")
	eq(s.story.stage, "pickup", "at its first stage")


func test_a_delivery_goes_from_pickup_to_dropoff() -> void:
	var s := at_step("pastries")
	var step := Story.current(s)
	eq(Story.target(s), "casbah", "the pickup first")
	eq(Story.objective(s).text, step.objective, "the first objective")
	eq(Story.reach(s, "grande_poste"), {}, "not the drop-off yet")
	var r := Story.reach(s, "casbah")
	eq([r.ok, r.stage, r.lines], [true, "dropoff", step.before], "picked up")
	eq(Story.target(s), "grande_poste", "now the drop-off")
	eq(Story.objective(s).text, step.then, "the second objective")
	eq(Story.reach(s, "casbah"), {}, "the pickup is behind")
	r = Story.reach(s, "grande_poste")
	eq([r.done, r.coins, r.lines], [true, step.reward.coins, step.after], "delivered and paid")


func test_a_ride_needs_the_car() -> void:
	var s := at_step("first_ride")
	eq(Story.reach(s, "didouche"), {"ok": false, "why": "car"}, "on foot: no")
	eq(s.story.stage, "pickup", "nothing moved")
	eq(Story.reach(s, "didouche", true).stage, "dropoff", "by car: picked up")
	eq(Story.reach(s, "djamaa", false), {"ok": false, "why": "car"}, "on foot at the end: no")
	eq(Story.reach(s, "djamaa", true).done, true, "by car: done")


func test_a_repair_needs_fix_held_at_the_place() -> void:
	var s := at_step("rached")
	var step := Story.current(s)
	eq(Story.work(s, 2.0), {}, "nothing to fix before getting there")
	var r := Story.reach(s, "sidi_rached_e")
	eq([r.stage, r.lines], ["work", step.before], "work to do")
	eq(Story.objective(s).text, step.then, "hold Fix")
	eq(Story.target(s), "sidi_rached_e", "still the same place")
	eq(Story.reach(s, "sidi_rached_e"), {}, "getting there again does nothing")
	eq(Story.work(s, 1.5).left, step.seconds - 1.5, "still working")
	eq(Story.work_done(s), 1.5 / step.seconds, "how much is done")
	r = Story.work(s, step.seconds)
	eq([r.done, r.coins, r.lines], [true, step.reward.coins, step.after], "fixed and paid")
	eq(Story.work(s, 1.0), {}, "the next step is not a repair")


func test_a_night_step_waits_for_the_night() -> void:
	ok(not Story.is_night(12.0) and not Story.is_night(20.0) and not Story.is_night(5.0), "day")
	ok(Story.is_night(20.25) and Story.is_night(23.9) and Story.is_night(0.0) and Story.is_night(4.9), "night")
	var s := at_step("maqam_night")
	var step := Story.current(s)
	var r := Story.reach(s, "maqam", false, 17.5)
	eq([r.ok, r.stage, r.lines], [true, "wait", step.before], "there by day: wait")
	eq(Story.objective(s).text, step.then, "wait for the night")
	eq(Story.reach(s, "maqam", false, 19.0), {"ok": false, "why": "day"}, "not yet")
	eq(Story.reach(s, "grande_poste", false, 22.0), {}, "night somewhere else does nothing")
	r = Story.reach(s, "maqam", false, 20.5)
	eq([r.done, r.lines, r.unlock], [true, step.after, "oran"], "night: done, and Oran opens")
	# getting there when it is already night plays everything at once
	s = at_step("maqam_night")
	r = Story.reach(s, "maqam", false, 23.0)
	eq([r.done, r.lines], [true, step.before + step.after], "there by night: done at once")


func test_the_train_is_locked_until_the_story_opens_the_city() -> void:
	var s := game()
	for city in ["oran", "constantine", "bejaia"]:
		eq(CityShop.is_open(s, city), false, city + " starts locked")
		eq(CityShop.travel(s, city), {"ok": false, "why": "locked", "city": city}, "no train to " + city)
	eq([s.city, s.coins], ["alger", CityEconomy.START_COINS], "nothing paid, nowhere gone")
	ok(W.WORDS.has("why.locked"), "a reason to show the player")
	s = at_step("maqam_night")
	eq(CityShop.travel(s, "oran").why, "locked", "still locked before the step")
	Story.reach(s, "maqam", false, NIGHT)
	eq(s.unlocked, ["alger", "oran"], "the step opened Oran")
	eq(Story.objective(s), {"text": Story.current(s).objective, "place": "gare", "city": "oran", "away": true}, "take the train")
	eq(Story.arrive(s), {}, "not there yet")
	eq(CityShop.travel(s, "constantine").why, "locked", "Constantine comes later")
	var r := CityShop.travel(s, "oran")
	eq([r.ok, r.price, s.city], [true, CityEconomy.TRAVEL_COST, "oran"], "the train to Oran")
	var arrived := Story.arrive(s)
	eq([arrived.done, arrived.id], [true, "to_oran"], "the journey is done on arriving")
	eq(Story.current(s).chapter, "oran", "a new chapter")
	eq(Story.intro(s).title, StoryData.CHAPTERS[1].title, "with its title")
	eq(CityShop.travel(s, "alger").ok, true, "Algiers is always open")


func test_a_step_in_another_city_sends_nemla_to_the_station() -> void:
	var s := at_step("yacine")
	s.unlocked = ["alger", "oran"]
	s.city = "alger"
	eq(Story.target(s), StoryData.STATION, "to the station")
	eq(Story.objective(s), {"text": "", "place": "gare", "city": "oran", "away": true}, "take the train to Oran")
	eq(Story.hint(s), {"speaker": "lina", "text": StoryData.HINT_AWAY, "city": "oran"}, "Lina says so")
	eq(Story.reach(s, "gare"), {}, "nothing happens at the station itself")
	eq(Story.reach(s, "place_armes"), {}, "nor at a place of another city")
	CityShop.travel(s, "oran")
	eq(Story.target(s), "place_armes", "back in Oran: the step's place")
	eq(Story.hint(s).text, Story.current(s).hint, "and its hint")


func test_a_job_and_a_story_step_do_not_fight() -> void:
	var s := at_step("pastries")
	var places := {"casbah": Vector3.ZERO, "grande_poste": Vector3(300, 0, 0), "port": Vector3(0, 0, 200)}
	var job := {"id": "x", "kind": "delivery", "client": "Amina", "from": "casbah", "to": "port", "dist": 200, "pay": 130}
	Story.reach(s, "casbah")
	eq(Missions.accept(s, job, places, Vector3.ZERO).ok, true, "a job during a story step")
	eq(s.story.stage, "dropoff", "the step is still under way")
	eq(Missions.reach(s, "casbah").stage, "dropoff", "the job moves on its own")
	eq(Story.reach(s, "grande_poste").done, true, "the step is done during the job")
	eq(s.mission.stage, "dropoff", "the job is still under way")
	var coins: int = s.coins
	eq(Missions.reach(s, "port").done, true, "and can be finished")
	ok(s.coins > coins, "the job paid")
	eq(Story.current(s).id, "first_ride", "the story went on")
	s = at_step("to_oran")
	s.unlocked = ["alger", "oran"]
	s.mission = {"kind": "ride"}
	eq(CityShop.travel(s, "oran").why, "busy", "only a job keeps the train from leaving")


func test_the_whole_story_plays_through_with_the_rules() -> void:
	var s := game()
	var rewards := 0
	var fares := 0
	var titles := []
	var unlocked := []
	var guard := 0
	while not Story.finished(s) and guard < 200:
		guard += 1
		var intro := Story.intro(s)
		if not intro.is_empty():
			titles.append(intro.title)
		var step := Story.current(s)
		var before: int = s.coins
		var result := play_step(s)
		eq(result.get("done"), true, step.id + " to be done")
		if not result.get("done", false):
			break
		eq(result.id, step.id, "the step that was done")
		var paid: int = step.reward.coins + (StoryData.FINALE if result.finished else 0)
		eq(result.coins, paid, step.id + ": what it paid")
		var fare := CityEconomy.TRAVEL_COST if step.kind == "travel" else 0
		eq(s.coins, before + paid - fare, step.id + ": coins in the wallet")
		ok(s.coins >= 0, "never short of coins for the train")
		rewards += paid
		fares += fare
		if result.unlock != "":
			unlocked.append(result.unlock)
	eq(guard, StoryData.STEPS.size(), "one turn for each step")
	eq([s.story.done, Story.finished(s)], [true, true], "the story is finished")
	eq(titles, StoryData.CHAPTERS.map(func(c): return c.title), "every chapter's title, in order")
	eq(unlocked, ["oran", "constantine", "bejaia"], "the cities, one by one")
	eq(s.unlocked, CityEconomy.CITIES, "every city is open")
	eq(s.city, "alger", "it ends in Algiers")
	var total := StoryData.FINALE
	for step in StoryData.STEPS:
		total += step.reward.coins
	eq(rewards, total, "the rewards add up")
	eq(fares, 4 * CityEconomy.TRAVEL_COST, "four trains")
	eq(s.coins, CityEconomy.START_COINS + total - fares, "coins at the end")
	eq(s.totalEarned, total, "all of it earned")
	ok(StoryData.FINALE >= 2000, "a big reward at the end")
	# free play goes on
	eq(Story.current(s), {}, "no step")
	eq(Story.target(s), "", "no place")
	eq(Story.objective(s), {}, "no objective")
	eq(Story.intro(s), {}, "no title")
	eq(Story.reach(s, "maqam", true, NIGHT), {}, "nothing more happens")
	eq(Story.work(s, 1.0), {}, "nothing to fix")
	eq(Story.arrive(s), {}, "nowhere to arrive")
	eq(Story.hint(s).text, StoryData.HINT_DONE, "Lina sends Nemla to the jobs")
	eq(Story.progress(s), {"step": StoryData.STEPS.size(), "steps": StoryData.STEPS.size(), "chapter": 5, "chapters": 5, "chapters_done": 5, "done": true}, "all done")
	eq(Missions.accept(s, {"id": "x", "kind": "ride", "client": "Amina", "from": "a", "to": "b", "dist": 100, "pay": 130}, {"a": Vector3.ZERO, "b": Vector3(100, 0, 0)}, Vector3.ZERO).ok, true, "jobs go on")


func test_old_saves_start_the_story() -> void:
	var path := "user://test_story_old.json"
	var old := {"version": 1, "coins": 4200, "totalEarned": 9000, "city": "oran", "cars": ["petite", "berline"], "car": "berline",
		"houses": ["babeloued", "rhumel"], "mission": {}, "played": 600.5, "hour": 9.0, "stats": {"jobs": 12, "late": 1}}
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	var loaded := CitySave.load_game(path)
	DirAccess.remove_absolute(path)
	var s: Dictionary = loaded.state
	eq(loaded.fresh, false, "an old save, not a new game")
	eq(s.version, CitySave.VERSION, "brought up to date")
	eq(s.story, Story.new_state(), "the story starts at its first step")
	eq([s.coins, s.car, s.houses, s.stats.jobs], [4200, "berline", ["babeloued", "rhumel"], 12], "everything else is kept")
	eq(s.unlocked, ["alger", "oran", "constantine"], "the train still goes where the player lives")
	eq(CityShop.travel(s, "bejaia").why, "locked", "the other cities wait for the story")
	eq(Story.target(s), StoryData.STATION, "the story calls Nemla back to Algiers")
	eq(Story.intro(s), {}, "the first chapter waits for Algiers")
	eq(CityShop.travel(s, "alger").ok, true, "home by train")
	eq(Story.intro(s).chapter, 0, "and it starts there")
	# a save from before the story, never out of Algiers
	eq(CitySave.upgrade({"version": 1, "city": "alger", "houses": []}).unlocked, ["alger"], "only Algiers")
	# a save that already has the story is left as it is
	var now := at_step("garlands")
	now.unlocked = ["alger", "oran"]
	eq(CitySave.fill_in(CitySave.upgrade(now.duplicate(true)), CitySave.new_game()), now, "nothing changes")


func test_the_story_is_saved_and_loaded() -> void:
	var path := "user://test_story.json"
	var s := at_step("railing")
	Story.reach(s, "front_de_mer")
	Story.work(s, 1.5)
	CitySave.save_game(s, path)
	var loaded: Dictionary = CitySave.load_game(path).state
	DirAccess.remove_absolute(path)
	eq(loaded, s, "the same game")
	eq(Story.stage(loaded), "work", "still fixing")
	eq(Story.work(loaded, 2.0).left, 1.5, "where it was left")
	eq(Story.work(loaded, 2.0).done, true, "and it can be finished")
	# a save whose stage no longer fits the step starts the step again
	loaded.story.stage = "nonsense"
	eq(Story.stage(loaded), "go", "the first stage of the step")
	loaded.story.step = 999
	eq(Story.current(loaded), {}, "a step past the end: the story is over")
