# The story: where Nemla is in it, what she must do now, and what happens
# when she gets there. The story itself (chapters, steps, lines) is in
# story_data.gd. Like the other rules there are no nodes here: the game
# says where Nemla is, whether she drives and what time it is, and plays
# the lines these functions give back.
#
# The save keeps state.story:
#   { step, stage, done, intro, work_left }
# `step` is the index of the step under way; `stage` is how far it is:
#   talk, travel:   "go"
#   deliver, ride:  "pickup" → "dropoff"
#   repair:         "go" → "work" (work_left seconds of Fix to hold)
#   night:          "go" → "wait" (there, waiting for the night)
# `intro` is the last chapter whose title card was shown.
#
# A story step is not a De9De9 job: state.mission is untouched, so jobs can
# be taken and finished while a step waits.
class_name Story

const KINDS := ["talk", "deliver", "ride", "repair", "travel", "night"]
const STAGES := {
	"talk": ["go"], "travel": ["go"], "deliver": ["pickup", "dropoff"], "ride": ["pickup", "dropoff"],
	"repair": ["go", "work"], "night": ["go", "wait"],
}
# A night step is done at night: from a quarter past eight to five.
const NIGHT_FROM := 20.25
const NIGHT_UNTIL := 5.0


static func new_state() -> Dictionary:
	return {"step": 0, "stage": STAGES[StoryData.STEPS[0].kind][0], "done": false, "intro": -1, "work_left": 0.0}


static func is_night(hour: float) -> bool:
	return hour >= NIGHT_FROM or hour < NIGHT_UNTIL


static func finished(state: Dictionary) -> bool:
	return state.story.done or int(state.story.step) >= StoryData.STEPS.size()


# The step under way, or {} once the story is finished.
static func current(state: Dictionary) -> Dictionary:
	return {} if finished(state) else StoryData.STEPS[int(state.story.step)]


static func stage(state: Dictionary) -> String:
	var step := current(state)
	if step.is_empty():
		return ""
	var stages: Array = STAGES[step.kind]
	var saved: String = state.story.stage
	return saved if stages.has(saved) else stages[0]


static func chapter_index(id: String) -> int:
	for i in StoryData.CHAPTERS.size():
		if StoryData.CHAPTERS[i].id == id:
			return i
	return -1


# The chapter of the step under way, or {} once the story is finished.
static func chapter(state: Dictionary) -> Dictionary:
	var step := current(state)
	return {} if step.is_empty() else StoryData.CHAPTERS[chapter_index(step.chapter)]


# Every place a step sends Nemla to, in its city.
static func places(step: Dictionary) -> Array:
	match step.kind:
		"deliver", "ride":
			return [step.from, step.to]
		"travel":
			return []
	return [step.at]


# The place to reach now, in the city Nemla is in: the step's place, or the
# station when the step is in another city. "" once the story is finished.
static func target(state: Dictionary) -> String:
	var step := current(state)
	if step.is_empty():
		return ""
	if state.city != step.city:
		return StoryData.STATION
	match step.kind:
		"deliver", "ride":
			return step.from if stage(state) == "pickup" else step.to
		"travel":
			return ""
	return step.at


# What to show as the objective: { text, place, city, away }. `away` means
# the step is in another city (`city`): take the train; `text` is then ""
# unless the step itself is the journey. {} once the story is finished.
static func objective(state: Dictionary) -> Dictionary:
	var step := current(state)
	if step.is_empty():
		return {}
	var away: bool = state.city != step.city
	var text: String = step.objective
	if away and step.kind != "travel":
		text = ""
	elif stage(state) != STAGES[step.kind][0]:
		text = step.get("then", text)
	return {"text": text, "place": target(state), "city": step.city, "away": away}


# What Lina says when Nemla calls: { speaker, text, city }; {city} in the
# text stands for the name of `city`.
static func hint(state: Dictionary) -> Dictionary:
	var step := current(state)
	if step.is_empty():
		return {"speaker": "lina", "text": StoryData.HINT_DONE, "city": state.city}
	if state.city != step.city and step.kind != "travel":
		return {"speaker": "lina", "text": StoryData.HINT_AWAY, "city": step.city}
	return {"speaker": "lina", "text": step.hint, "city": step.city}


# Where the story is: { step, steps, chapter, chapters, chapters_done, done },
# counting steps and chapters from 1.
static func progress(state: Dictionary) -> Dictionary:
	var total := StoryData.STEPS.size()
	var chapters := StoryData.CHAPTERS.size()
	if finished(state):
		return {"step": total, "steps": total, "chapter": chapters, "chapters": chapters, "chapters_done": chapters, "done": true}
	var index := chapter_index(current(state).chapter)
	return {"step": int(state.story.step) + 1, "steps": total, "chapter": index + 1, "chapters": chapters, "chapters_done": index, "done": false}


# A new chapter starts (its first step is under way, in its city, and its
# title was not shown yet): { chapter, id, title, city, lines, hour }, once.
# `hour` is the time the chapter starts at, or -1 to leave the clock alone.
static func intro(state: Dictionary) -> Dictionary:
	var step := current(state)
	if step.is_empty():
		return {}
	var index := chapter_index(step.chapter)
	var c: Dictionary = StoryData.CHAPTERS[index]
	if index <= int(state.story.intro) or state.city != c.city:
		return {}
	state.story.intro = index
	return {"chapter": index, "id": c.id, "title": c.title, "city": c.city, "lines": c.get("intro", []), "hour": c.get("hour", -1.0)}


# Nemla reached a place: `in_car` says whether she drove there, `hour` is
# the time of day. Returns {} when nothing happens, { ok = false, why }
# when something is missing ("car": a ride needs the car; "day": it is not
# night yet), { ok = true, stage, lines } when the step moves on, or what
# `_complete` gives when the step is done.
static func reach(state: Dictionary, place: String, in_car := false, hour := 12.0) -> Dictionary:
	var step := current(state)
	if step.is_empty() or state.city != step.city or place != target(state):
		return {}
	var story: Dictionary = state.story
	var now := stage(state)
	match step.kind:
		"talk":
			return _complete(state, step.get("before", []) + step.get("after", []))
		"deliver", "ride":
			if step.kind == "ride" and not in_car:
				return {"ok": false, "why": "car"}
			if now == "pickup":
				story.stage = "dropoff"
				return {"ok": true, "stage": "dropoff", "lines": step.get("before", [])}
			return _complete(state, step.get("after", []))
		"repair":
			if now == "go":
				story.stage = "work"
				story.work_left = step.seconds
				return {"ok": true, "stage": "work", "lines": step.get("before", [])}
		"night":
			if is_night(hour):
				return _complete(state, step.get("after", []) if now == "wait" else step.get("before", []) + step.get("after", []))
			if now == "go":
				story.stage = "wait"
				return {"ok": true, "stage": "wait", "lines": step.get("before", [])}
			return {"ok": false, "why": "day"}
	return {}


# A repair: the player holds Fix at the place. Returns { stage, left } while
# there is work left, and what `_complete` gives when it is done.
static func work(state: Dictionary, seconds: float) -> Dictionary:
	var step := current(state)
	if step.is_empty() or step.kind != "repair" or stage(state) != "work" or state.city != step.city:
		return {}
	state.story.work_left -= seconds
	if state.story.work_left <= 0.0:
		return _complete(state, step.get("after", []))
	return {"ok": true, "stage": "work", "left": state.story.work_left}


# How much of a repair is done, from 0 to 1.
static func work_done(state: Dictionary) -> float:
	var step := current(state)
	if step.is_empty() or step.kind != "repair" or stage(state) != "work":
		return 0.0
	return clampf(1.0 - state.story.work_left / step.seconds, 0.0, 1.0)


# Nemla is in a city: a journey there is done. Returns {} otherwise.
static func arrive(state: Dictionary) -> Dictionary:
	var step := current(state)
	if step.is_empty() or step.kind != "travel" or state.city != step.city:
		return {}
	return _complete(state, step.get("after", []))


# The step under way is done: pays its reward, opens the city it unlocks,
# and moves to the next step (or ends the story, with its big reward).
# Returns { ok, done, id, kind, lines, coins, unlock, finished }: `coins` is
# everything paid, `unlock` the city opened or "".
static func _complete(state: Dictionary, lines: Array) -> Dictionary:
	var step := current(state)
	var story: Dictionary = state.story
	var reward: Dictionary = step.get("reward", {})
	var coins: int = reward.get("coins", 0)
	var unlock: String = reward.get("unlock", "")
	if unlock != "":
		CityShop.unlock(state, unlock)
	story.step = int(story.step) + 1
	story.work_left = 0.0
	var last: bool = story.step >= StoryData.STEPS.size()
	if last:
		story.done = true
		story.stage = ""
		coins += StoryData.FINALE
	else:
		story.stage = STAGES[StoryData.STEPS[story.step].kind][0]
	Wallet.earn(state, coins)
	return {"ok": true, "done": true, "id": step.id, "kind": step.kind, "lines": lines, "coins": coins, "unlock": unlock, "finished": last}
