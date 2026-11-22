# The story of De9De9 City, as data: who speaks, the chapters, and every
# step. The rules that play it are in story.gd.
#
# Nemla arrives in Algiers with 500 coins and one dream: that everybody in
# Algeria knocks on De9De9's door. To prove it, Lina plans the Night of
# Lights: on one night the monuments of four cities light up in green,
# white and red, every lamp delivered and fixed by De9De9.
#
# A step: { id, chapter, kind, city, objective, hint, reward, ...places }
#   kind "talk":    at         go there, the `before` lines play, done
#   kind "deliver": from, to   pick up at `from` (before), bring to `to` (after)
#   kind "ride":    from, to   the same, but Nemla must come by car
#   kind "repair":  at, seconds  go there (before), hold Fix (after)
#   kind "night":   at         go there (before), be there at night (after)
#   kind "travel":             done on arriving in `city` by train (after)
# `objective` is the line in the HUD; `then` replaces it for the second half
# of a step (the drop-off, the repair, the wait). `hint` is what Lina says
# when Nemla calls her. Lines are [speaker id, text]; places are ids from
# the city's "places" in world/cities.gd, never coordinates.
# reward: { coins, unlock: a city the train now goes to }.
class_name StoryData

# The place of each city where the train leaves: where the story sends
# Nemla when the next step is in another city.
const STATION := "gare"

# Paid on top of the last step's reward when the story is finished.
const FINALE := 5000

const MAX_LINE := 140       # letters in one line of dialogue
const MAX_OBJECTIVE := 44   # letters in an objective: it must fit the HUD

const CHARACTERS := {
	"nemla": {"name": "Nemla", "role": "De9De9", "color": "#63c9a8", "picture": "res://assets/nemla-head.png"},
	"lina": {"name": "Lina", "role": "De9De9 engineer, on the phone", "color": "#8a6fe8"},
	"zohra": {"name": "Khalti Zohra", "role": "Pâtisserie de la Casbah", "color": "#f0823c"},
	"said": {"name": "Ammi Saïd", "role": "Taxi driver, Grande Poste", "color": "#d39a00"},
	"yacine": {"name": "Yacine", "role": "Courier, Oran", "color": "#1f9d55"},
	"hamid": {"name": "Cheikh Hamid", "role": "Keeper of the bridge lights", "color": "#b0683a"},
	"nesrine": {"name": "Nesrine", "role": "The lighthouse keeper's daughter", "color": "#2f8fd6"},
}

# `intro` plays under the chapter's title card. `hour` is the time the
# train gets Nemla there (so that Oran's sunset comes at the right moment).
const CHAPTERS := [
	{"id": "alger", "city": "alger", "title": "Knock knock", "intro": [
		["nemla", "Alger la Blanche! One small bag, 500 coins and one big dream: that all of Algeria knocks on De9De9's door."],
		["lina", "Nemla? It's Lina, from De9De9. I wrote the app, you bring the legs. Deal?"],
		["lina", "First knock: Khalti Zohra, Place des Martyrs, at the foot of the Casbah. Follow the pink light!"],
	]},
	{"id": "oran", "city": "oran", "title": "El Bahia", "hour": 11.0, "intro": [
		["nemla", "Oran, el Bahia! Cream balconies, the sea far below, and raï coming out of every window."],
		["lina", "Careful: Oran already has a star courier. Yacine never stops talking and hates being second."],
		["lina", "You'll find him on the Place du 1er Novembre. Be nice. We need him."],
	]},
	{"id": "constantine", "city": "constantine", "title": "The city of bridges", "hour": 10.0, "intro": [
		["nemla", "Constantine! A whole city sitting on a rock, and bridges thrown across the sky. Don't look down, Nemla."],
		["lina", "The man you need is Cheikh Hamid. He has looked after the lights of the bridges for forty years."],
		["lina", "He's at Pont Sidi M'Cid, the hanging one. Knock gently: he's a craftsman, not a customer."],
	]},
	{"id": "bejaia", "city": "bejaia", "title": "The lighthouse", "hour": 11.0, "intro": [
		["nemla", "Béjaïa! White houses, red roofs, and the Gouraya asleep above the sea like a big green cat."],
		["lina", "Find Nesrine at Bab El Bahr, the old sea gate. Her father kept the Cap Carbon light for thirty years."],
	]},
	{"id": "lights", "city": "alger", "title": "The Night of Lights", "hour": 15.0, "intro": [
		["nemla", "Alger again. The same white city... but this time I know its people. And they know where to knock."],
		["lina", "Welcome home! We have until tonight. Start with Khalti Zohra, Place des Martyrs: she has a surprise."],
	]},
]

const STEPS := [
	# --- 1. Alger: Knock knock --------------------------------------------
	{
		"id": "zohra", "chapter": "alger", "kind": "talk", "city": "alger", "at": "place_martyrs",
		"objective": "Meet Khalti Zohra at Place des Martyrs",
		"hint": "Khalti Zohra's pâtisserie is on Place des Martyrs, at the foot of the Casbah. Look for the pink light!",
		"before": [
			["nemla", "De9De9, knock knock! Khalti Zohra? I'm Nemla. Lina sent me."],
			["zohra", "An ant in a green suit at my door! Ya benti, my delivery boy left for Marseille and my oven never sleeps."],
			["zohra", "Ammi Saïd at the Grande Poste is waiting for his makrout. The box is by my oven, up in the Casbah."],
			["nemla", "Consider it knocked, Khalti!"],
		],
		"reward": {"coins": 50},
	},
	{
		"id": "pastries", "chapter": "alger", "kind": "deliver", "city": "alger", "from": "casbah", "to": "grande_poste",
		"objective": "Fetch the pastry box in the Casbah",
		"then": "Bring the pastries to Ammi Saïd",
		"hint": "The oven is up in the Casbah. Then the Grande Poste is the white palace with three arches, in the middle of town.",
		"before": [
			["nemla", "Mmm... warm makrout, honey and orange blossom. Do not eat the delivery, Nemla. Do NOT."],
			["lina", "I can hear you sniffing! Grande Poste: the big white building with the three arches. Yallah!"],
		],
		"after": [
			["said", "Zohra's makrout, still warm! Saha, little one. I am Ammi Saïd: forty years of taxi in this city."],
			["said", "My knees are done with the clutch. See the small white car by the front de mer? Drive her. She knows every street."],
			["nemla", "Your own car? Ammi Saïd... thank you! I'll bring her back shining."],
			["said", "Bring her back tired: that means you worked. A client is waiting on Rue Didouche Mourad. Go!"],
		],
		"reward": {"coins": 150},
	},
	{
		"id": "first_ride", "chapter": "alger", "kind": "ride", "city": "alger", "from": "didouche", "to": "djamaa",
		"objective": "By car: pick up the client, Rue Didouche",
		"then": "Drive the client to Djamaa El Djazair",
		"hint": "Get in the car with the Get in button and follow the pink light. A ride only counts if you arrive by car.",
		"before": [
			["nemla", "De9De9, knock knock! Your ride is here, madame. Seat belt, please: ants brake late."],
			["lina", "She's going to Djamaa El Djazair, by the sea: look for the tallest minaret. Easy on the corners, that car is older than me."],
		],
		"after": [
			["lina", "Five stars! She wrote: 'Polite, on time, slightly green.' That's our Nemla."],
			["lina", "Next knock: the lamps of the front de mer railing went dark. The new bulbs are waiting at the port."],
		],
		"reward": {"coins": 150},
	},
	{
		"id": "bulbs", "chapter": "alger", "kind": "deliver", "city": "alger", "from": "port", "to": "front_de_mer",
		"objective": "Fetch the box of bulbs at the port",
		"then": "Bring the bulbs to the front de mer",
		"hint": "The Port d'Alger is on the big pier. The railing is up on the promenade, along the sea.",
		"before": [
			["nemla", "Three hundred bulbs: green, white and red. They tinkle like a tea tray. Slowly, Nemla, slowly..."],
			["said", "Buying sardines, and who do I see? Mind the nets with that box, benti. And the cats. Especially the cats."],
		],
		"after": [
			["nemla", "Green, white, red... and half of the railing is asleep. Screwdriver, bulbs, patience. Let's wake it up."],
			["lina", "Hold the Fix button and don't let go until the whole railing shines."],
		],
		"reward": {"coins": 150},
	},
	{
		"id": "railing", "chapter": "alger", "kind": "repair", "city": "alger", "at": "front_de_mer", "seconds": 5.0,
		"objective": "Go to the front de mer railing",
		"then": "Hold Fix to mend the railing lamps",
		"hint": "Stand in the pink light on the front de mer and hold the Fix button until the lamps are mended.",
		"after": [
			["said", "I saw the railing light up from my taxi rank. The whole bay is smiling, benti."],
			["lina", "Nemla, go up to Maqam Echahid tonight, on its hill. I have an idea. A big one."],
		],
		"reward": {"coins": 200},
	},
	{
		"id": "maqam_night", "chapter": "alger", "kind": "night", "city": "alger", "at": "maqam",
		"objective": "Go up to Maqam Echahid",
		"then": "Wait for the night at Maqam Echahid",
		"hint": "Maqam Echahid stands on its hill above the city. If it's still day up there, press Wait to watch the night come.",
		"before": [
			["nemla", "Maqam Echahid... three palm leaves of concrete holding up the sky. You can see all of Algiers from here."],
			["lina", "At night it lights up, all the way to the top. Watch it with me."],
		],
		"after": [
			["lina", "There: green and red, up to the sky. Now imagine four cities lighting up on the same night."],
			["lina", "Alger, Oran, Constantine, Béjaïa. Every lamp delivered and fixed by De9De9. The Night of Lights!"],
			["nemla", "Then everybody will know which door to knock on... Lina, I'm in. Where do we start?"],
			["lina", "In Oran. I've just opened the line for you: the train leaves from the Gare d'Alger. Bsahtek, partner!"],
		],
		"reward": {"coins": 250, "unlock": "oran"},
	},
	{
		"id": "to_oran", "chapter": "alger", "kind": "travel", "city": "oran",
		"objective": "Take the train to Oran",
		"hint": "The Gare d'Alger is by the front de mer, under the teal light. Open the app there and pick Oran.",
		"reward": {"coins": 0},
	},

	# --- 2. Oran: El Bahia ------------------------------------------------
	{
		"id": "yacine", "chapter": "oran", "kind": "talk", "city": "oran", "at": "place_armes",
		"objective": "Find Yacine, Place du 1er Novembre",
		"hint": "Yacine hangs around the Place du 1er Novembre, in front of the Hôtel de Ville. You can't miss the tracksuit.",
		"before": [
			["yacine", "Wesh! So you're the green ant from the capital. Yacine: fastest courier in Oran, white and green from cap to shoes."],
			["nemla", "Salam, Yacine! De9De9 needs people who knock fast. Want to join us?"],
			["yacine", "Join? Ha! First keep up with me. One parcel for le disquaire, one client for the towers. Then we talk."],
			["yacine", "The parcel is at the Hôtel de Ville, between the two lions. Don't keep them waiting: they bite."],
		],
		"reward": {"coins": 50},
	},
	{
		"id": "records", "chapter": "oran", "kind": "deliver", "city": "oran", "from": "hotel_de_ville", "to": "disquaire",
		"objective": "Pick up the parcel at the Hôtel de Ville",
		"then": "Bring the parcel to le disquaire",
		"hint": "The Hôtel de Ville is the big building with the lions. Le disquaire is the old record shop a few streets away.",
		"before": [
			["nemla", "A square parcel, light, marked FRAGILE. It hums when I shake it. I should stop shaking it."],
			["lina", "Le disquaire is the old record shop a few streets away. Half the raï of Oran started in that shop."],
		],
		"after": [
			["yacine", "Whole and on time! Raï records from 1986. Le disquaire has waited for them longer than I've been alive."],
			["yacine", "Round two: a client on the front de mer wants to see the towers. Not one scratch on the car, ya Nemla!"],
		],
		"reward": {"coins": 150},
	},
	{
		"id": "corniche", "chapter": "oran", "kind": "ride", "city": "oran", "from": "front_de_mer", "to": "towers",
		"objective": "By car: pick up the client, front de mer",
		"then": "Drive along the sea to the towers",
		"hint": "Bring the car to the front de mer first: a ride only counts if you arrive by car.",
		"before": [
			["nemla", "De9De9, knock knock! Next stop: the towers. On your left, the sea. On your right, also Oran."],
			["lina", "Yacine does this ride in 58 seconds. Don't race him: clients tip for smooth, not for fast."],
		],
		"after": [
			["lina", "She says it was the prettiest ride of her week. Yacine is pretending not to be impressed."],
			["lina", "Now the big one: lamps for the lions of the Hôtel de Ville. The crate came in by tram this morning."],
		],
		"reward": {"coins": 200},
	},
	{
		"id": "lions", "chapter": "oran", "kind": "deliver", "city": "oran", "from": "tram", "to": "hotel_de_ville",
		"objective": "Fetch the crate at the tram station",
		"then": "Bring the lamps to the Hôtel de Ville",
		"hint": "Follow the tram rails to the station, then carry the crate back to the lions of the Hôtel de Ville.",
		"before": [
			["nemla", "One crate, 'Night of Lights, Oran'. Heavy! What did Lina pack in here, the sun?"],
			["yacine", "Need a hand, capital? No? Suit yourself. I'll walk next to you and comment."],
		],
		"after": [
			["yacine", "The lions in green and red light... My grandmother will cry. OK, that was class. A little."],
			["yacine", "But the palm garlands on the front de mer? Dead for two years. Three electricians gave up. Even you can't."],
		],
		"reward": {"coins": 200},
	},
	{
		"id": "garlands", "chapter": "oran", "kind": "repair", "city": "oran", "at": "front_de_mer", "seconds": 6.0,
		"objective": "Go to the palms of the front de mer",
		"then": "Hold Fix to mend the light garlands",
		"hint": "Stand under the palms of the front de mer, in the pink light, and hold Fix until every garland is back on.",
		"before": [
			["yacine", "See? Salt eats the wires and the wind does the rest. Nobody fixes these."],
			["nemla", "Then they need somebody small, patient and very stubborn. Hold my toolbox, Yacine."],
		],
		"after": [
			["yacine", "They're on. ALL of them! Wallah, the whole seafront... OK, ant. Respect."],
			["yacine", "Come up to Santa Cruz before dark. There's something you have to see. Bring strong legs."],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "santa_cruz", "chapter": "oran", "kind": "night", "city": "oran", "at": "santa_cruz",
		"objective": "Climb to Santa Cruz",
		"then": "Wait for the night at Santa Cruz",
		"hint": "Santa Cruz is the fort high on the Murdjadjo, above the city. If it's still day up there, press Wait for the sunset.",
		"before": [
			["yacine", "Santa Cruz. I come up here when the day went too fast. Sit down. Watch the sea swallow the sun."],
			["nemla", "It's beautiful. You know every street down there, don't you?"],
		],
		"after": [
			["yacine", "Look: your garlands. A string of pearls along the sea. I ran those streets alone for years..."],
			["yacine", "One courier is fast. A team lights a whole city. Tell me: is there a De9De9 jacket in white and green?"],
			["lina", "There is now! Welcome, Yacine: Oran is yours for the Night of Lights."],
			["lina", "Nemla, the line to Constantine is open. Cheikh Hamid is waiting for you. Yallah!"],
		],
		"reward": {"coins": 300, "unlock": "constantine"},
	},
	{
		"id": "to_constantine", "chapter": "oran", "kind": "travel", "city": "constantine",
		"objective": "Take the train to Constantine",
		"hint": "Come back down to the Gare d'Oran, under the teal light. Open the app there and pick Constantine.",
		"reward": {"coins": 0},
	},

	# --- 3. Constantine: The city of bridges ------------------------------
	{
		"id": "hamid", "chapter": "constantine", "kind": "talk", "city": "constantine", "at": "sidi_mcid_w",
		"objective": "Meet Cheikh Hamid at Pont Sidi M'Cid",
		"hint": "Pont Sidi M'Cid is the hanging bridge over the gorge. Cheikh Hamid is waiting at its entrance.",
		"before": [
			["hamid", "Slowly, child. A bridge is crossed with respect. I am Hamid. These lamps and I have grown old together."],
			["nemla", "Cheikh Hamid, De9De9 wants to light the bridges for the Night of Lights. Will you show me how?"],
			["hamid", "My hands shake now, and copper lamps are heavy. Be my hands, and I will be your eyes."],
			["hamid", "The new lamps are waiting at the coppersmiths' in the Souika, across the gorge. Go."],
		],
		"reward": {"coins": 50},
	},
	{
		"id": "copper", "chapter": "constantine", "kind": "deliver", "city": "constantine", "from": "souika", "to": "sidi_mcid_w",
		"objective": "Fetch the copper lamps in the Souika",
		"then": "Carry the lamps across to Sidi M'Cid",
		"hint": "The Souika is the old quarter on the other side of the gorge. Cross by a bridge, there and back: the gorge is deep!",
		"before": [
			["nemla", "Twelve copper lamps, hammered by hand. Heavy as a wedding couscous pot. Antennae up, here we go."],
			["lina", "You have to cross the gorge with them. By the bridge, please. I know you: no shortcuts."],
		],
		"after": [
			["hamid", "Over the gorge without a single dent. My father would have hired you on the spot."],
			["hamid", "Sidi M'Cid will shine. But Sidi Rached, the old stone bridge, has been dark since the storm. Go and see."],
		],
		"reward": {"coins": 200},
	},
	{
		"id": "rached", "chapter": "constantine", "kind": "repair", "city": "constantine", "at": "sidi_rached_e", "seconds": 6.0,
		"objective": "Go to Pont Sidi Rached",
		"then": "Hold Fix to mend the bridge lights",
		"hint": "Pont Sidi Rached is the long stone bridge with the arches. Stand in the pink light and hold Fix.",
		"before": [
			["nemla", "Twenty-seven stone arches and not one lamp alive. The storm chewed the wires."],
			["lina", "Cheikh Hamid says: the third junction box, under the lantern. A stubborn one. Talk to it kindly."],
		],
		"after": [
			["lina", "I sent Cheikh Hamid the picture. He says the old stones are blushing. I think he's crying a little."],
			["lina", "One more thing: the students at the university made green, white and red filters for the lamps. Go and get them!"],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "filters", "chapter": "constantine", "kind": "deliver", "city": "constantine", "from": "universite", "to": "monument",
		"objective": "Fetch the filters at the university",
		"then": "Bring them to the Monument aux morts",
		"hint": "The university is at the edge of the city. The Monument aux morts stands at the edge of the cliff.",
		"before": [
			["nemla", "Green, white and red glass, cut by the students. 'For the Night of Lights, from the electrical engineering class.'"],
			["lina", "Engineers! My people. Cheikh Hamid wants to try the colours at the Monument aux morts, above the cliff."],
		],
		"after": [
			["hamid", "Hold the red one to the lamp... There. The rock itself is wearing the flag. Forty years, and I never saw that."],
			["hamid", "One last road, child: the Emir Abdelkader mosque promised us its esplanade."],
			["hamid", "I must lock my workshop first. Bring the car and fetch me at the Kasbah."],
		],
		"reward": {"coins": 200},
	},
	{
		"id": "emir", "chapter": "constantine", "kind": "ride", "city": "constantine", "from": "kasbah", "to": "emir",
		"objective": "By car: pick up Cheikh Hamid, Kasbah",
		"then": "Drive him to the Emir Abdelkader mosque",
		"hint": "Bring the car to the Kasbah, then drive Cheikh Hamid across the gorge to the big mosque with the two minarets.",
		"before": [
			["hamid", "Ah, a car with manners: it stops where I stand. Drive gently on the bridge, the gorge likes to watch us."],
			["nemla", "Like carrying twelve copper lamps, Cheikh. Seat belt on, and off we go."],
		],
		"after": [
			["hamid", "The minarets in green, the bridges in gold. Constantine is ready. Take my blessing with you, child."],
			["lina", "Three cities! Only Béjaïa is missing: the lighthouse of Cap Carbon has been dark for a month."],
			["lina", "The line is open. Find Nesrine, the keeper's daughter. And Nemla... saha. Really."],
		],
		"reward": {"coins": 300, "unlock": "bejaia"},
	},
	{
		"id": "to_bejaia", "chapter": "constantine", "kind": "travel", "city": "bejaia",
		"objective": "Take the train to Béjaïa",
		"hint": "The Gare de Constantine is under the teal light. Open the app there and pick Béjaïa.",
		"reward": {"coins": 0},
	},

	# --- 4. Béjaïa: The lighthouse ----------------------------------------
	{
		"id": "nesrine", "chapter": "bejaia", "kind": "talk", "city": "bejaia", "at": "bab_el_bahr",
		"objective": "Meet Nesrine at Bab El Bahr",
		"hint": "Bab El Bahr is the old stone gate by the sea. Nesrine is waiting there.",
		"before": [
			["nesrine", "You're the De9De9 ant? I'm Nesrine. Papa kept the lighthouse for thirty years. His back can't climb the stairs any more."],
			["nesrine", "The great lamp burnt out last month. The new one came by boat this morning... and it's still sitting at the port."],
			["nemla", "A lighthouse without a light is just a tall house. Show me that lamp, Nesrine."],
		],
		"reward": {"coins": 50},
	},
	{
		"id": "great_lamp", "chapter": "bejaia", "kind": "deliver", "city": "bejaia", "from": "port", "to": "cap_carbon",
		"objective": "Fetch the great lamp at the port",
		"then": "Carry the lamp up to Cap Carbon",
		"hint": "The port is on the pier. Then climb towards Cap Carbon, on the side of the Gouraya, with the lamp. No hurry.",
		"before": [
			["nemla", "It's as big as me! Glass like a giant drop of water. Gently, gently... no jumping today."],
			["lina", "Cap Carbon is up on the side of the Gouraya. Take your time: that lamp came all the way from Marseille."],
		],
		"after": [
			["nesrine", "You made it, and the lamp too! Papa is watching us from his window with the binoculars."],
			["nesrine", "I'll hold the ladder, you do the wiring. Ready? Hold Fix, and don't look down."],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "lighthouse", "chapter": "bejaia", "kind": "repair", "city": "bejaia", "at": "cap_carbon", "seconds": 8.0,
		"objective": "Go to the Cap Carbon lighthouse",
		"then": "Hold Fix to light the lighthouse",
		"hint": "Stay in the pink light at Cap Carbon and hold Fix until the great lamp turns again.",
		"after": [
			["nesrine", "It turns! Look at the beam on the water! Papa is flashing the kitchen light back at us."],
			["nemla", "Every boat will find its way home tonight. That's a good knock, Nesrine."],
			["nesrine", "One more favour? I want to thank Yemma Gouraya from up there. Pick me up at Place Gueydon with the car?"],
		],
		"reward": {"coins": 300},
	},
	{
		"id": "gouraya", "chapter": "bejaia", "kind": "ride", "city": "bejaia", "from": "gueydon", "to": "yemma_gouraya",
		"objective": "By car: pick up Nesrine, Place Gueydon",
		"then": "Drive Nesrine up to Yemma Gouraya",
		"hint": "Bring the car to Place Gueydon, in the middle of town, then take the mountain road to Yemma Gouraya.",
		"before": [
			["nesrine", "Papa says thank you. He also says ants can't drive. Prove him wrong, please."],
			["nemla", "Tell him this ant has driven in Algiers. After that, a mountain is a holiday."],
		],
		"after": [
			["nesrine", "Yemma Gouraya... From here Papa's light will look like a star that fell into the sea. Thank you, Nemla."],
			["lina", "Stay for the evening: from the beach, the beam passes right over your head. You earned it."],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "beam", "chapter": "bejaia", "kind": "night", "city": "bejaia", "at": "plage",
		"objective": "Go down to the beach",
		"then": "Wait for the night on the beach",
		"hint": "The beach is at the end of the seafront. If it's still day there, press Wait and let the night come.",
		"before": [
			["nemla", "La plage. Sand in my shoes and the sea breathing in and out. All day I ran. Now I just sit."],
			["nesrine", "I brought mint tea. The best seat to watch a lighthouse is the sand."],
		],
		"after": [
			["nesrine", "There! Count: one... two... three... and the beam comes back. Papa taught me that before I could read."],
			["lina", "Four cities, four teams. Everything is ready, Nemla. The Night of Lights is tomorrow: come home to Alger."],
		],
		"reward": {"coins": 300},
	},
	{
		"id": "to_alger", "chapter": "bejaia", "kind": "travel", "city": "alger",
		"objective": "Take the train back to Alger",
		"hint": "The Gare de Béjaïa is under the teal light. Open the app there and pick Alger.",
		"reward": {"coins": 0},
	},

	# --- 5. Alger: The Night of Lights ------------------------------------
	{
		"id": "surprise", "chapter": "lights", "kind": "deliver", "city": "alger", "from": "place_martyrs", "to": "grande_poste",
		"objective": "Pick up Khalti Zohra's surprise",
		"then": "Bring the surprise to the Grande Poste",
		"hint": "Khalti Zohra is at Place des Martyrs, as always. Her surprise goes to Ammi Saïd at the Grande Poste.",
		"before": [
			["zohra", "My little ant! Look: three hundred makrout. Green pistachio, white almond, red rose. For everybody who helps tonight."],
			["nemla", "Khalti, it's the most beautiful box in Algeria. I'll carry it like a lighthouse lamp."],
		],
		"after": [
			["said", "Zohra has outdone herself! And who polished the lanterns of the Grande Poste with his own handkerchief? This old driver."],
			["said", "Tonight the taxis carry lamps for free. But the Jardin d'Essai needs a real fixer. Its lanterns wait on Rue Didouche."],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "lanterns", "chapter": "lights", "kind": "deliver", "city": "alger", "from": "didouche", "to": "jardin_essai",
		"objective": "Fetch the lanterns, Rue Didouche",
		"then": "Bring the lanterns to the Jardin d'Essai",
		"hint": "The lanterns are on Rue Didouche Mourad, the big street with the palms. The Jardin d'Essai is the great park.",
		"before": [
			["nemla", "A hundred paper lanterns, folded by the children of the street. Each one has a wish written inside."],
			["lina", "No peeking at the wishes! ...Fine. One. What does it say?"],
			["nemla", "'I wish Nemla would knock at our door.' Lina, I have something in my eye."],
		],
		"after": [
			["nemla", "The great alley of the Jardin d'Essai: palms like a cathedral, and a hundred lanterns waiting for one spark."],
			["lina", "Hang them, wire them, light them. Hold Fix, partner: last repair before the big one."],
		],
		"reward": {"coins": 250},
	},
	{
		"id": "alley", "chapter": "lights", "kind": "repair", "city": "alger", "at": "jardin_essai", "seconds": 6.0,
		"objective": "Go to the Jardin d'Essai",
		"then": "Hold Fix to light the garden lanterns",
		"hint": "Stand in the pink light at the Jardin d'Essai and hold Fix until every lantern glows.",
		"after": [
			["lina", "The garden is glowing! And guess who just got off the train? Yacine, Cheikh Hamid and Nesrine."],
			["lina", "Pick them up at the Gare d'Alger and drive everybody up to Maqam Echahid. Don't be late to your own party!"],
		],
		"reward": {"coins": 300},
	},
	{
		"id": "friends", "chapter": "lights", "kind": "ride", "city": "alger", "from": "gare", "to": "maqam",
		"objective": "By car: pick up your friends at the Gare",
		"then": "Drive everyone up to Maqam Echahid",
		"hint": "Bring the car to the Gare d'Alger, then drive your friends up the hill to Maqam Echahid.",
		"before": [
			["yacine", "Nemla! Oran sends its love and its loudest speakers. Room for three, and one very big thermos?"],
			["hamid", "A fine white city. Drive gently, child: old bones, new friends."],
			["nesrine", "Papa lit the lighthouse himself tonight. He says it is watching over us."],
		],
		"after": [
			["zohra", "There you are! Tea for everybody, makrout for everybody. Nobody lights a country on an empty stomach."],
			["said", "All of Algiers is on its balconies. Now we wait for the dark, like we wait for the moon of the Eid."],
		],
		"reward": {"coins": 300},
	},
	{
		"id": "night_of_lights", "chapter": "lights", "kind": "night", "city": "alger", "at": "maqam",
		"objective": "Go to Maqam Echahid",
		"then": "Wait for the night at Maqam Echahid",
		"hint": "Everybody is at Maqam Echahid. Stay there until dark, or press Wait: the Night of Lights starts with the night.",
		"after": [
			["lina", "Alger... Oran... Constantine... Béjaïa... Everybody ready? Three, two, one. Knock knock!"],
			["nemla", "Green! White! Red! The bay, the bridges, the lighthouse... It's on. ALL of it!"],
			["yacine", "Wallah, they can see us from the moon! De9De9! De9De9!"],
			["zohra", "My little ant lit a whole country. Now come and eat: you're all antennae."],
			["lina", "Tonight everybody in Algeria knows which door to knock on. Thank you, Nemla. Tomorrow, we answer them all."],
		],
		"reward": {"coins": 500},
	},
]

# What Lina says on the phone when the next step is in another city
# ({city} is its name), and once the story is over.
const HINT_AWAY := "You're needed in {city}! Go to the station, under the teal light, and take the train."
const HINT_DONE := "The Night of Lights was only the beginning. All of Algeria is knocking now: open the Jobs tab, partner!"
