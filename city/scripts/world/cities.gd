# The four cities, described for CityBuilder. Distances in metres; x runs
# east, z runs south (the sea is to the north in Algiers, Oran and Béjaïa).
#   grid: the street grid (top-left corner, blocks across and down, block
#         size, road width); reserved blocks are "plaza", "park" or "skip"
#         (a landmark stands there)
#   styles: facade styles and how often each is used; floors: [min, max]
#   coast: the seafront (where the railing is, how far down the sea is, piers)
#   hills: smooth hills (Nemla and cars can climb them), with houses or trees
#   landmarks, places (where jobs go), markers (station, car dealer, homes)
class_name Cities

const NAMES := {"alger": "Alger", "oran": "Oran", "constantine": "Constantine", "bejaia": "Béjaïa"}


static func get_city(id: String) -> Dictionary:
	match id:
		"oran":
			return ORAN
		"constantine":
			return CONSTANTINE
		"bejaia":
			return BEJAIA
	return ALGER


# Algiers, "la Blanche": white buildings with blue shutters over the bay,
# the arcades of the waterfront, the Grande Poste, the Casbah on its hill,
# Maqam Echahid on the other, and Djamaa El Djazair by the sea.
const ALGER := {
	"id": "alger",
	"grid": {"x0": -250.0, "z0": -150.0, "cols": 8, "rows": 6, "bw": 50.0, "bd": 44.0, "road": 14.0},
	"reserved": {"4,0": "plaza", "4,1": "skip", "1,2": "skip", "1,4": "park", "6,3": "park"},
	"styles": {"alger": 0.85, "oran": 0.15},
	"floors": [4, 7],
	"shops": "light",
	"coast": {"z": -215.0, "x0": -330.0, "x1": 470.0, "drop": 3.0, "piers": [[-150.0, 110.0, 24.0], [-20.0, 140.0, 90.0], [120.0, 100.0, 24.0]]},
	"extra_roads": [{"a": [-330.0, -196.0], "b": [470.0, -196.0], "w": 16.0}],
	"extra_lanes": [[[-250.0, -192.0], [248.0, -192.0], [248.0, -161.0], [-250.0, -161.0]]],
	"boulevards": [{"a": [-1.0, -150.0], "b": [-1.0, 184.0], "offset": 9.0}, {"a": [-320.0, -186.5], "b": [460.0, -186.5], "offset": 0.5, "both": false, "every": 16.0}],
	"hills": [
		{"at": [-440.0, -40.0], "radius": 200.0, "height": 62.0, "houses": 150, "arc": [-1.7, 1.7], "house_style": "casbah", "trees": 25},
		{"at": [230.0, 340.0], "radius": 165.0, "height": 55.0, "trees": 60},
		{"at": [-130.0, 370.0], "radius": 170.0, "height": 48.0, "trees": 50, "houses": 30, "arc": [3.4, 6.0], "house_style": "alger"},
	],
	"extra_bounds": Rect2(-640, -330, 1110, 720),
	"landmarks": [
		{"kind": "grande_poste", "at": [31.0, -70.0]},
		{"kind": "front_row", "at": [-35.0, -176.0], "length": 430.0, "y": 0.0},
		{"kind": "station", "at": [215.0, -176.0], "label": "GARE D'ALGER", "y": 0.0},
		{"kind": "minaret", "at": [-161.0, -12.0]},
		{"kind": "maqam", "at": [230.0, 340.0]},
		{"kind": "djamaa", "at": [360.0, -120.0], "y": 0.0},
		{"kind": "aurassi", "at": [-130.0, 360.0]},
		{"kind": "notre_dame", "at": [-470.0, -20.0]},
		{"kind": "port", "at": [-20.0, -290.0], "y": 0.0},
		# an alley of the Casbah, down the hill's north-west side towards the sea
		{"kind": "casbah_alley", "at": [-513.6, -141.1], "yaw": 0.629, "length": 70.0, "drop": 19.0},
	],
	"places": [
		{"id": "grande_poste", "name": "Grande Poste", "at": [31.0, -100.0]},
		{"id": "front_de_mer", "name": "Front de mer", "at": [-110.0, -208.0]},
		{"id": "port", "name": "Port d'Alger", "at": [-20.0, -250.0]},
		{"id": "casbah", "name": "La Casbah", "at": [-262.0, -60.0]},
		{"id": "bab_el_oued", "name": "Bab El Oued", "at": [-200.0, -140.0]},
		{"id": "didouche", "name": "Rue Didouche Mourad", "at": [-1.0, 70.0]},
		{"id": "maqam", "name": "Maqam Echahid", "at": [230.0, 300.0]},
		{"id": "djamaa", "name": "Djamaa El Djazair", "at": [360.0, -190.0]},
		{"id": "aurassi", "name": "El Aurassi", "at": [-130.0, 330.0]},
		{"id": "notre_dame", "name": "Notre-Dame d'Afrique", "at": [-440.0, -40.0]},
		# places of the story (rules/story_data.gd)
		{"id": "gare", "name": "Gare d'Alger", "at": [215.0, -190.0]},
		{"id": "place_martyrs", "name": "Place des Martyrs", "at": [-257.0, -160.0]},
		{"id": "jardin_essai", "name": "Jardin d'Essai", "at": [159.0, 30.0]},
	],
	"markers": [
		{"kind": "station", "id": "alger", "at": [215.0, -190.0]},
		{"kind": "dealer", "id": "alger", "at": [-90.0, 22.0]},
		{"kind": "house", "id": "babeloued", "at": [-215.0, -102.0]},
		{"kind": "house", "id": "hydra", "at": [-60.0, 335.0]},
	],
	"spawn": [-60.0, -206.0],
	"car": [-52.0, -192.0, -PI / 2],
	"spawn_yaw": PI,
}

# Oran, "el Bahia": cream buildings with balconies, the front de mer high
# above the port with its green, white and red lights, the Hôtel de Ville
# on the Place du 1er Novembre, the tram, the towers, and Santa Cruz up on
# Murdjadjo.
const ORAN := {
	"id": "oran",
	"grid": {"x0": -240.0, "z0": -160.0, "cols": 8, "rows": 6, "bw": 48.0, "bd": 44.0, "road": 16.0},
	"reserved": {"3,1": "plaza", "3,2": "skip", "6,4": "park", "1,4": "park"},
	"styles": {"oran": 0.8, "alger": 0.2},
	"floors": [4, 8],
	"shops": "cream",
	"lamp": Color("#ffcf86"),
	"coast": {"z": -205.0, "x0": -320.0, "x1": 420.0, "drop": 18.0, "promenade": 14.0},
	"extra_roads": [{"a": [-320.0, -184.0], "b": [420.0, -184.0], "w": 16.0}],
	"extra_lanes": [[[-240.0, -180.0], [248.0, -180.0], [248.0, -171.0], [-240.0, -171.0]]],
	"tram": {"a": [184.0, -176.0], "b": [184.0, 200.0]},
	"boulevards": [{"a": [-320.0, -192.5], "b": [420.0, -192.5], "offset": 0.5, "both": false, "every": 14.0}, {"a": [184.0, -160.0], "b": [184.0, 200.0], "offset": 12.0}],
	"hills": [
		{"at": [-560.0, -260.0], "radius": 330.0, "height": 190.0, "ground": "rock", "trees": 40, "rough": 14.0},
		{"at": [-300.0, 260.0], "radius": 120.0, "height": 28.0, "trees": 30, "houses": 40, "house_style": "oran"},
	],
	"extra_bounds": Rect2(-560, -300, 1000, 620),
	"landmarks": [
		{"kind": "hotel_de_ville", "at": [-56.0, -38.0]},
		{"kind": "column", "at": [-56.0, -116.0]},
		{"kind": "towers", "at": [330.0, 60.0], "heights": [96, 80, 70, 62], "y": 0.0},
		{"kind": "station", "at": [330.0, 200.0], "label": "GARE D'ORAN", "y": 0.0},
		{"kind": "santa_cruz", "at": [-560.0, -260.0]},
		{"kind": "minaret", "at": [-208.0, 66.0]},
		# the theatre, west of the grid for now, and the record shop on a corner by the front de mer
		{"kind": "opera", "at": [-290.0, 10.0], "yaw": -PI / 2},
		{"kind": "record_shop", "at": [19.05, -156.95], "yaw": PI / 4, "y": 0.15},
	],
	"places": [
		{"id": "hotel_de_ville", "name": "Hôtel de Ville", "at": [-56.0, -70.0]},
		{"id": "place_armes", "name": "Place du 1er Novembre", "at": [-56.0, -128.0]},
		{"id": "front_de_mer", "name": "Front de mer", "at": [60.0, -198.0]},
		{"id": "tram", "name": "Station de tram", "at": [192.0, 40.0]},
		{"id": "towers", "name": "Les tours", "at": [300.0, 20.0]},
		{"id": "sidi_el_houari", "name": "Sidi El Houari", "at": [-280.0, -120.0]},
		{"id": "murdjadjo", "name": "Murdjadjo", "at": [-380.0, -200.0]},
		{"id": "jardin", "name": "Jardin public", "at": [184.0, 120.0]},
		# places of the story (rules/story_data.gd)
		{"id": "gare", "name": "Gare d'Oran", "at": [330.0, 186.0]},
		{"id": "disquaire", "name": "Le disquaire", "at": [-120.0, 42.0]},
		{"id": "santa_cruz", "name": "Santa Cruz", "at": [-445.0, -225.0]},
	],
	"markers": [
		{"kind": "station", "id": "oran", "at": [330.0, 186.0]},
		{"kind": "dealer", "id": "oran", "at": [100.0, 30.0]},
		{"kind": "house", "id": "frontdemer", "at": [130.0, -170.0]},
	],
	"spawn": [0.0, -196.0],
	"car": [8.0, -180.0, -PI / 2],
	"spawn_yaw": PI,
}

# Constantine, the city of bridges: two plateaus of old stone houses on
# either side of the Rhumel gorge, joined by the Sidi M'Cid suspension
# bridge and the Sidi Rached arches, with the Emir Abdelkader Mosque.
const CONSTANTINE := {
	"id": "constantine",
	"grid": {"x0": -260.0, "z0": -170.0, "cols": 8, "rows": 6, "bw": 52.0, "bd": 46.0, "road": 14.0},
	"gorge": {"x": 0.0, "width": 46.0, "depth": 90.0, "bridges": [-57.0, 123.0]},
	"reserved": {"1,4": "skip", "6,1": "park", "0,0": "park"},
	"styles": {"constantine": 0.8, "oran": 0.2},
	"floors": [3, 6],
	"shops": "cream",
	"ground": "concrete",
	"hills": [
		{"at": [-480.0, 120.0], "radius": 160.0, "height": 70.0, "trees": 50},
		{"at": [460.0, -60.0], "radius": 170.0, "height": 80.0, "trees": 50, "houses": 30, "house_style": "constantine"},
	],
	"extra_bounds": Rect2(-330, -260, 660, 520),
	"landmarks": [
		{"kind": "sidi_mcid", "at": [0.0, -57.0], "y": 0.0},
		{"kind": "sidi_rached", "at": [0.0, 123.0], "y": 0.0},
		{"kind": "emir_mosque", "at": [-161.0, 76.0]},
		{"kind": "monument", "at": [70.0, -215.0], "y": 0.0},
		{"kind": "station", "at": [200.0, 220.0], "label": "GARE DE CONSTANTINE", "y": 0.0},
	],
	"places": [
		{"id": "sidi_mcid_w", "name": "Pont Sidi M'Cid", "at": [-40.0, -57.0]},
		{"id": "sidi_rached_e", "name": "Pont Sidi Rached", "at": [40.0, 123.0]},
		{"id": "emir", "name": "Mosquée Emir Abdelkader", "at": [-161.0, 40.0]},
		{"id": "monument", "name": "Monument aux morts", "at": [70.0, -200.0]},
		{"id": "souika", "name": "Souika", "at": [120.0, 10.0]},
		{"id": "place_martyrs", "name": "Place des Martyrs", "at": [-200.0, -130.0]},
		{"id": "kasbah", "name": "Kasbah", "at": [190.0, -120.0]},
		{"id": "ben_badis", "name": "Rue Ben Badis", "at": [-80.0, 170.0]},
		# places of the story (rules/story_data.gd)
		{"id": "gare", "name": "Gare de Constantine", "at": [200.0, 204.0]},
		{"id": "universite", "name": "Université", "at": [-267.0, 100.0]},
	],
	"markers": [
		{"kind": "station", "id": "constantine", "at": [200.0, 204.0]},
		{"kind": "dealer", "id": "constantine", "at": [-120.0, -120.0]},
		{"kind": "house", "id": "rhumel", "at": [60.0, 30.0]},
	],
	"spawn": [-60.0, -40.0],
	"car": [-56.0, -61.0, -PI / 2],
	"spawn_yaw": -PI / 2,
}

# Béjaïa: white houses with red-tile roofs between the sea and Gouraya, the
# port and the old sea gate, the beach, and the lighthouse at Cap Carbon.
const BEJAIA := {
	"id": "bejaia",
	"grid": {"x0": -230.0, "z0": -150.0, "cols": 7, "rows": 5, "bw": 48.0, "bd": 44.0, "road": 14.0},
	"reserved": {"3,1": "plaza", "5,3": "park"},
	"styles": {"bejaia": 0.8, "alger": 0.2},
	"floors": [3, 6],
	"tiles": true,
	"shops": "light",
	"coast": {"z": -195.0, "x0": -300.0, "x1": 250.0, "drop": 3.0, "piers": [[0.0, 120.0, 30.0], [90.0, 90.0, 22.0]]},
	"extra_roads": [{"a": [-300.0, -176.0], "b": [420.0, -176.0], "w": 16.0}],
	"extra_lanes": [[[-230.0, -172.0], [208.0, -172.0], [208.0, -161.0], [-230.0, -161.0]]],
	"boulevards": [{"a": [-300.0, -184.5], "b": [420.0, -184.5], "offset": 0.5, "both": false, "every": 15.0}],
	"hills": [
		{"at": [-470.0, -340.0], "radius": 340.0, "height": 280.0, "ground": "grass", "trees": 90, "rough": 18.0},
		{"at": [60.0, 280.0], "radius": 160.0, "height": 45.0, "trees": 50, "houses": 60, "house_style": "bejaia"},
	],
	"extra_bounds": Rect2(-330, -260, 780, 520),
	"landmarks": [
		{"kind": "gate", "at": [140.0, -166.0], "y": 0.0},
		{"kind": "beach", "at": [340.0, -195.0], "length": 160.0, "y": 0.0},
		{"kind": "lighthouse", "at": [-640.0, -520.0], "y": 0.0},
		{"kind": "minaret", "at": [-182.0, 60.0]},
		{"kind": "station", "at": [300.0, 120.0], "label": "GARE DE BÉJAÏA", "y": 0.0},
	],
	"places": [
		{"id": "bab_el_bahr", "name": "Bab El Bahr", "at": [140.0, -180.0]},
		{"id": "port", "name": "Port de Béjaïa", "at": [0.0, -260.0]},
		{"id": "plage", "name": "La plage", "at": [340.0, -186.0]},
		{"id": "gueydon", "name": "Place Gueydon", "at": [-14.0, -76.0]},
		{"id": "gouraya", "name": "Route de Gouraya", "at": [-260.0, -170.0]},
		{"id": "hauts", "name": "Les hauts de la ville", "at": [60.0, 230.0]},
		{"id": "marche", "name": "Marché", "at": [-120.0, 40.0]},
		# places of the story (rules/story_data.gd)
		{"id": "gare", "name": "Gare de Béjaïa", "at": [300.0, 106.0]},
		{"id": "cap_carbon", "name": "Cap Carbon", "at": [-318.0, -250.0]},
		{"id": "yemma_gouraya", "name": "Yemma Gouraya", "at": [-322.0, -95.0]},
	],
	"markers": [
		{"kind": "station", "id": "bejaia", "at": [300.0, 106.0]},
		{"kind": "dealer", "id": "bejaia", "at": [-60.0, 120.0]},
		{"kind": "house", "id": "gouraya", "at": [-200.0, -165.0]},
	],
	"spawn": [-40.0, -186.0],
	"car": [-32.0, -172.0, -PI / 2],
	"spawn_yaw": PI,
}
