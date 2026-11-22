# Made by tools/prepare_assets.py: for each photo sky, how bright it is,
# where its sun was (radians around the horizon) and its haze colour.
class_name SkyPhotos

const SKIES := {
	"morning": {"energy": 15.1147, "sun_phi": 0.6305, "horizon": Color(3.7952, 3.8514, 3.6201)},
	"noon": {"energy": 9.4975, "sun_phi": 0.5967, "horizon": Color(1.2747, 1.368, 1.6579)},
	"afternoon": {"energy": 22.0377, "sun_phi": 0.6274, "horizon": Color(1.8797, 2.0312, 2.1461)},
	"late": {"energy": 14.4476, "sun_phi": 0.6305, "horizon": Color(2.8228, 2.7467, 2.5064)},
	"sunset": {"energy": 11.7331, "sun_phi": 0.6274, "horizon": Color(3.1718, 2.3759, 1.5991)},
	"dusk": {"energy": 2.3307, "sun_phi": 0.6673, "horizon": Color(0.4177, 0.2747, 0.3315)},
	"night": {"energy": 1.0077, "sun_phi": 0.6305, "horizon": Color(0.2554, 0.2811, 0.281)},
}
