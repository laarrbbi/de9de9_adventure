# Every word the player reads in De9De9 City, in one place for translation.
class_name W

const WORDS := {
	"city.alger": "Alger", "city.oran": "Oran", "city.constantine": "Constantine", "city.bejaia": "Béjaïa",
	"hud.time": "{city} · {time}",
	"hud.noJob": "Open the De9De9 app for a job",
	"hud.go": "{what} · {place}",
	"hud.dist": "{m} m",
	"stage.delivery.pickup": "Pick up the parcel",
	"stage.delivery.dropoff": "Deliver it to {client}",
	"stage.ride.pickup": "Pick up {client}",
	"stage.ride.dropoff": "Drive {client} there",
	"stage.repair.pickup": "Get the tools",
	"stage.repair.dropoff": "Go to {client}'s home",
	"stage.repair.work": "Hold Fix to repair it",
	"kind.delivery": "Delivery", "kind.ride": "Ride", "kind.repair": "Repair",
	"service.auto": "Auto", "service.travaux": "Travaux",
	"act.enter": "Get in", "act.exit": "Get out", "act.train": "Train", "act.buy": "Buy home",
	"act.sleep": "Sleep", "act.fix": "Fix", "act.jump": "Jump", "act.phone": "De9De9",
	"phone.jobs": "Jobs", "phone.travel": "Travel", "phone.homes": "Homes", "phone.cars": "Cars",
	"phone.jobsIntro": "De9De9 clients need you. Faster pays more; late still pays half.",
	"phone.job": "{kind} for {client}",
	"phone.route": "{from} → {to} · {m} m",
	"phone.accept": "Accept",
	"phone.newJobs": "New jobs",
	"phone.current": "Your job",
	"phone.cancel": "Cancel job",
	"phone.travelIntro": "Take the train between cities from a station (the teal light). Free to a city where you have a home. The cities' maps: © OpenStreetMap contributors.",
	"phone.here": "You are here",
	"phone.train": "Train",
	"phone.free": "Free",
	"phone.atStation": "Go to the station first",
	"phone.homesIntro": "A home is where Nemla sleeps and saves. It makes the train there free and adds 10% to jobs in its city. Buy it at its green light.",
	"phone.owned": "Yours",
	"phone.inCity": "In {city}",
	"phone.goThere": "Go to its green light",
	"phone.carsIntro": "Faster cars finish jobs sooner, and sooner pays more.",
	"phone.drive": "Drive",
	"phone.driving": "Driving",
	"phone.speed": "{n} km/h",
	"home.babeloued": "Studio in Bab El Oued", "home.frontdemer": "Flat on the front de mer",
	"home.rhumel": "House over the Rhumel", "home.gouraya": "Villa under Gouraya", "home.hydra": "Villa in Hydra",
	"car.petite": "Petite citadine", "car.berline": "Berline", "car.suv": "SUV", "car.sport": "Sport",
	"toast.hello": "Salam! Nemla is in Alger.",
	"toast.accepted": "Job accepted: {what}",
	"toast.next": "{what}",
	"toast.paid": "Job done! +{coins} coins",
	"toast.paidLate": "Late, but done: +{coins} coins",
	"toast.bonus": "Time bonus included",
	"toast.cancelled": "Job cancelled.",
	"toast.train": "Welcome to {city}!",
	"toast.boughtHome": "Your new home: {home}!",
	"toast.slept": "Nemla slept well. Game saved.",
	"toast.boughtCar": "Your new car: {car}! It's next to you.",
	"toast.fell": "Oops! Nemla is back on solid ground.",
	"toast.noSave": "This phone can't save the game.",
	"why.coins": "You need {short} more coins.",
	"why.busy": "Finish your job first.",
	"why.here": "You are already here.",
	"why.owned": "You already have it.",
	"why.missing": "That can't be done.",
	"why.locked": "No train to {city} yet: follow the story to open the line.",
	# the story (what its people say is in rules/story_data.gd)
	"act.wait": "Wait",
	"talk.skip": "Skip", "talk.next": "Tap to continue",
	"hud.story": "Story: {what}",
	"phone.story": "Story",
	"phone.storyIntro": "Nemla's story: follow the pink light. Lost? Lina is one call away.",
	"phone.callLina": "Call Lina",
	"phone.locked": "Locked",
	"story.chapter": "Chapter {n} · {city}",
	"story.chapterOf": "Chapter {n} of {total} · {city}",
	"story.now": "Now",
	"story.at": "{place}, {city}",
	"story.train": "Take the train to {city}",
	"story.step": "Step {n} of {total}",
	"story.chapters": "{n} of {total} chapters done",
	"story.fixing": "Fixing... {pct}%",
	"story.done": "Story: +{coins} coins",
	"story.finished": "The Night of Lights is lit! +{coins} coins",
	"story.unlocked": "The train now goes to {city}!",
	"story.why.car": "This is a ride: come back with your car.",
	"story.why.day": "It's still day: stay here, or press Wait.",
	"story.over": "The Night of Lights is lit",
	"story.overText": "Four cities shine in green, white and red, and all of Algeria knocks on De9De9's door. The jobs go on!",
}


static func t(key: String, vars := {}) -> String:
	var text: String = WORDS.get(key, key)
	for k in vars:
		text = text.replace("{%s}" % k, str(vars[k]))
	return text


static func num(n) -> String:
	var digits := str(floori(absf(n)))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out
