"""The four cities of De9De9 City, as tools/osm_city.py builds them from
OpenStreetMap: where each map is centred and how big it is, how the city
builds (floors, facade styles), and where the game's places, landmarks,
stations and homes really are. Positions are [latitude, longitude], or
"osm:Name" for something named in the map data.
"""

# Facade styles, numbered as in scripts/world/facades.gd.
STYLE_IDS = {"alger": 0, "oran": 1, "constantine": 2, "bejaia": 3, "casbah": 4, "glass": 5, "hotel": 6, "depot": 7}

CITIES = {
    "alger": {
        "name": "Alger", "plate": "16",
        "centre": [36.7730, 3.0590],
        "chunks": [13, 26],  # 3.3 km east-west, 6.7 km north-south
        "floors": (4, 7),
        "styles": {"alger": 0.86, "oran": 0.14},
        "districts": [{"osm": "Casbah d'Alger", "style": "casbah", "floors": (2, 4), "grow": 30.0, "setts": True}],
        "palm_streets": ["zighoud", "zighout", "che guevara", "khemisti", "amirouche", "anp", "front de mer", "ben m'hidi"],
        "light_palms": ["zighoud", "zighout", "che guevara", "khemisti"],
        "wild_trees": 2500,
        "landmarks": [
            {"kind": "grande_poste", "at": "osm:La Grande Poste d'Alger", "face": "open", "pad": 45.0},
            {"kind": "maqam", "at": "osm:Mémorial du martyr", "pad": 70.0, "clear": 60.0},
            {"kind": "notre_dame", "at": "osm:Cathédrale Notre-Dame d'Afrique", "face": 20.0, "pad": 40.0, "clear": 30.0},
            {"kind": "aurassi", "at": "osm:Hôtel El Aurassi", "face": 60.0, "pad": 80.0, "clear": 70.0},
            {"kind": "station", "at": "osm:Gare d'Alger", "face": "open", "label": "GARE D'ALGER"},
            {"kind": "djamaa", "at": {"xz": [2650.0, 1250.0]}, "yaw_deg": 0.0, "far": True},
            # a stepped alley of the upper Casbah, going down towards the sea
            {"kind": "casbah_alley", "at": [36.7868, 3.0592], "face": 80.0, "ramp": 70.0, "clear": 34.0},
        ],
        "places": [
            {"id": "gare", "name": "Gare d'Alger", "at": "osm:Gare d'Alger"},
            {"id": "grande_poste", "name": "Grande Poste", "at": "osm:La Grande Poste d'Alger"},
            {"id": "front_de_mer", "name": "Front de mer", "at": [36.7790, 3.0625]},
            {"id": "port", "name": "Port d'Alger", "at": "osm:Gare maritime d'Alger"},
            {"id": "casbah", "name": "La Casbah", "at": [36.7850, 3.0600]},
            {"id": "place_martyrs", "name": "Place des Martyrs", "at": "osm:Place des Martyrs"},
            {"id": "bab_el_oued", "name": "Bab El Oued", "at": [36.7915, 3.0515]},
            {"id": "didouche", "name": "Rue Didouche Mourad", "at": [36.7690, 3.0545]},
            {"id": "maqam", "name": "Maqam Echahid", "at": "osm:Mémorial du martyr"},
            {"id": "jardin_essai", "name": "Jardin d'Essai", "at": [36.7478, 3.0745]},
            {"id": "aurassi", "name": "El Aurassi", "at": "osm:Hôtel El Aurassi"},
            {"id": "notre_dame", "name": "Notre-Dame d'Afrique", "at": "osm:Cathédrale Notre-Dame d'Afrique"},
            {"id": "djamaa", "name": "Vue sur Djamaa El Djazair", "at": [36.7570, 3.0705]},
        ],
        "markers": [
            {"kind": "station", "id": "alger", "at": "osm:Gare d'Alger"},
            {"kind": "dealer", "id": "alger", "at": [36.7650, 3.0570]},
            {"kind": "house", "id": "babeloued", "at": [36.7900, 3.0530]},
            {"kind": "house", "id": "hydra", "at": [36.7470, 3.0440]},
        ],
        "spawn": "osm:Gare d'Alger",
    },
    "oran": {
        "name": "Oran", "plate": "31", "lamp": "#ffcf86",
        "centre": [35.7040, -0.6450],
        "chunks": [19, 11],  # 4.9 km east-west, 2.8 km north-south
        "floors": (4, 8),
        "styles": {"oran": 0.8, "alger": 0.2},
        "districts": [
            # the old Spanish and Ottoman quarter under the mountain
            {"polygon": [[35.7072, -0.6585], [35.7072, -0.6518], [35.7022, -0.6518], [35.7022, -0.6585]], "style": "constantine", "floors": (2, 4), "setts": True},
            # the centre's streets are stone setts, as in the film
            {"polygon": [[35.7068, -0.6518], [35.7078, -0.6365], [35.6992, -0.6372], [35.6985, -0.6505]], "setts": True},
        ],
        "palm_streets": ["aln", "front de mer", "emir abdelkader", "ben m'hidi", "khemisti", "soummam", "1er novembre"],
        "light_palms": ["aln", "front de mer", "1er novembre"],
        "wild_trees": 1800,
        "landmarks": [
            {"kind": "hotel_de_ville", "at": "osm:Hôtel de ville", "face": "open", "pad": 30.0},
            {"kind": "opera", "at": "osm:Théâtre Régional Abdelkader Alloula", "face": "open", "pad": 25.0},
            {"kind": "column", "at": [35.70339, -0.64874]},
            {"kind": "santa_cruz", "at": [35.70922, -0.66505], "yaw_deg": 0.0, "chapel": [145.0, -58.0], "search": 50.0, "clear": 170.0},
            {"kind": "towers", "at": "osm:Bahia Towers (Mobilart)", "face": "open", "pad": 60.0, "clear": 60.0},
            {"kind": "station", "at": "osm:Gare d'Oran", "face": "open", "label": "GARE D'ORAN"},
            {"kind": "record_shop", "at": [35.70214, -0.64736], "corner": True},
        ],
        "places": [
            {"id": "gare", "name": "Gare d'Oran", "at": "osm:Gare d'Oran"},
            {"id": "hotel_de_ville", "name": "Hôtel de Ville", "at": "osm:Hôtel de ville"},
            {"id": "place_armes", "name": "Place du 1er Novembre", "at": [35.70339, -0.64874]},
            {"id": "front_de_mer", "name": "Front de mer", "at": [35.70600, -0.64100]},
            {"id": "tram", "name": "Station de tram", "at": [35.70035, -0.64527]},
            {"id": "towers", "name": "Les tours", "at": [35.71098, -0.62617]},
            {"id": "sidi_el_houari", "name": "Sidi El Houari", "at": [35.70378, -0.65349]},
            {"id": "murdjadjo", "name": "Murdjadjo", "at": [35.7068, -0.6602]},
            {"id": "jardin", "name": "Jardin public", "at": [35.70577, -0.64576]},
            {"id": "disquaire", "name": "Le disquaire", "at": [35.70214, -0.64736]},
            {"id": "santa_cruz", "name": "Santa Cruz", "at": [35.70974, -0.66345]},
        ],
        "markers": [
            {"kind": "station", "id": "oran", "at": "osm:Gare d'Oran"},
            {"kind": "dealer", "id": "oran", "at": [35.6990, -0.6300]},
            {"kind": "house", "id": "frontdemer", "at": [35.70560, -0.63900]},
        ],
        "spawn": "osm:Gare d'Oran",
    },
    "constantine": {
        "name": "Constantine", "plate": "25",
        "centre": [36.3583, 6.6150],
        "chunks": [12, 17],  # 3.1 km east-west, 4.4 km north-south
        "floors": (3, 6),
        "styles": {"constantine": 0.75, "oran": 0.25},
        "districts": [
            # the old town on its rock
            {"polygon": [[36.3702, 6.6085], [36.3702, 6.6152], [36.3640, 6.6162], [36.3630, 6.6095]], "style": "constantine", "floors": (2, 4), "setts": True},
        ],
        "gorge": {"osm": "Gorges du Rhumel", "depth": 70.0, "half": 34.0},
        "palm_streets": ["belouizdad", "zighoud"],
        "street_trees": 0.4,
        "wild_trees": 3500,
        "landmarks": [
            {"kind": "sidi_mcid", "bridge": "Pont Sidi-M'Cid"},
            {"kind": "sidi_rached", "bridge": "Pont de Sidi Rached"},
            {"kind": "emir_mosque", "at": "osm:Mosquée Emir Abdelkader", "face": "open", "pad": 70.0},
            {"kind": "monument", "at": "osm:Monument aux morts", "face": 200.0, "pad": 25.0},
            {"kind": "station", "at": [36.36739, 6.61869], "face": 270.0, "clear": 30.0, "label": "GARE DE CONSTANTINE"},
        ],
        "places": [
            {"id": "gare", "name": "Gare de Constantine", "at": [36.36739, 6.61869]},
            {"id": "sidi_mcid_w", "name": "Pont Sidi M'Cid", "at": [36.37270, 6.61440]},
            {"id": "sidi_rached_e", "name": "Pont Sidi Rached", "at": [36.36330, 6.61330]},
            {"id": "emir", "name": "Mosquée Emir Abdelkader", "at": [36.34654, 6.60250]},
            {"id": "monument", "name": "Monument aux morts", "at": "osm:Monument aux morts"},
            {"id": "souika", "name": "Souika", "at": [36.3652, 6.6128]},
            {"id": "place_martyrs", "name": "Place des Martyrs", "at": [36.36419, 6.60852]},
            {"id": "kasbah", "name": "Kasbah", "at": [36.3690, 6.6108]},
            {"id": "ben_badis", "name": "Rue Ben Badis", "at": [36.3668, 6.6118]},
            {"id": "universite", "name": "Université", "at": [36.34364, 6.61735]},
        ],
        "markers": [
            {"kind": "station", "id": "constantine", "at": [36.36739, 6.61869]},
            {"kind": "dealer", "id": "constantine", "at": [36.3560, 6.6100]},
            {"kind": "house", "id": "rhumel", "at": [36.3662, 6.6148]},
        ],
        "spawn": [36.36739, 6.61869],
    },
    "bejaia": {
        "name": "Béjaïa", "plate": "06", "tiles": True,
        "centre": [36.7640, 5.0830],
        "chunks": [16, 14],  # 4.1 km east-west, 3.6 km north-south
        "floors": (3, 6),
        "styles": {"bejaia": 0.8, "alger": 0.2},
        "districts": [
            {"polygon": [[36.7575, 5.0810], [36.7575, 5.0895], [36.7518, 5.0895], [36.7518, 5.0810]], "floors": (2, 4), "setts": True},
        ],
        "palm_streets": ["aln", "amirouche", "soummam", "liberté", "brise"],
        "street_trees": 0.45,
        "wild_trees": 6000,
        "smooth": 16.0,
        "landmarks": [
            {"kind": "lighthouse", "at": [36.77612, 5.10246], "pad": 16.0},
            {"kind": "gate", "at": [36.75336, 5.08732], "face": 135.0, "clear": 14.0},
            {"kind": "station", "at": [36.75100, 5.08214], "face": 180.0, "clear": 30.0, "label": "GARE DE BÉJAÏA"},
        ],
        "places": [
            {"id": "gare", "name": "Gare de Béjaïa", "at": [36.75100, 5.08214]},
            {"id": "bab_el_bahr", "name": "Bab El Bahr", "at": [36.75336, 5.08732]},
            {"id": "port", "name": "Port de Béjaïa", "at": [36.75322, 5.08831]},
            {"id": "plage", "name": "Brise de Mer", "at": [36.75707, 5.09370]},
            {"id": "gueydon", "name": "Place Gueydon", "at": [36.75259, 5.08537]},
            {"id": "gouraya", "name": "Route de Gouraya", "at": [36.7640, 5.0800]},
            {"id": "hauts", "name": "Les hauts de la ville", "at": [36.7590, 5.0790]},
            {"id": "marche", "name": "Marché", "at": [36.75252, 5.07294]},
            {"id": "cap_carbon", "name": "Cap Carbon", "at": [36.7745, 5.1010]},
            {"id": "yemma_gouraya", "name": "Yemma Gouraya", "at": [36.77065, 5.08128]},
        ],
        "markers": [
            {"kind": "station", "id": "bejaia", "at": [36.75100, 5.08214]},
            {"kind": "dealer", "id": "bejaia", "at": [36.7520, 5.0660]},
            {"kind": "house", "id": "gouraya", "at": [36.7600, 5.0850]},
        ],
        "spawn": [36.75100, 5.08214],
    },
}
