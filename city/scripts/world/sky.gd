# The sky, the sun and the time of day. One game hour lasts a real minute.
# The sky is made of photographed skies (Poly Haven, one for each moment of
# the day), faded into each other; the sun follows its path over the city
# and gives the light, its colour and strength set for each moment. At night
# the sun's light becomes the moon's, and the city's windows, lamps and
# monuments light up (every material in Kit.night, and the `night` value
# all the city's shaders share).
class_name DaySky
extends Node3D

const HOUR_SECONDS := 60.0

var hour := 17.5
var running := true
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var _night := -1.0
# How dark it is now (0 day, 1 night), for anything that lights up at night.
static var dark := 0.0
var _shown := {}  # what the sky shows now, to update it only when it changes
var _textures := {}

# The moments of the day: hour, photo sky, sun height (degrees), light
# colour and strength. Between two moments everything is mixed. Below the
# horizon the light is the moon's.
const MOMENTS := [
	[0.0, "night", -40.0, Color("#9db4ff"), 0.24],
	[5.2, "night", -18.0, Color("#9db4ff"), 0.24],
	[6.4, "dusk", -3.0, Color("#b08aa0"), 0.0],
	[7.3, "sunset", 6.0, Color("#ff9a55"), 1.3],
	[8.7, "morning", 20.0, Color("#ffdcb4"), 2.6],
	[11.8, "noon", 48.0, Color("#fff4e6"), 3.2],
	[14.4, "afternoon", 38.0, Color("#ffeedd"), 3.0],
	[16.6, "late", 19.0, Color("#ffd29c"), 2.6],
	[18.2, "sunset", 6.0, Color("#ff9a55"), 1.4],
	[19.1, "dusk", -3.0, Color("#b08aa0"), 0.0],
	[20.3, "night", -18.0, Color("#9db4ff"), 0.24],
	[24.0, "night", -40.0, Color("#9db4ff"), 0.24],
]
# Where the moon shines from (towards the moon): low in the east-south-east,
# where the night photo's moon was.
const MOON_DIR := Vector3(0.84, 0.242, 0.485)
const NIGHT_SKY := 0.5


func _ready() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://scripts/world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 12.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0012
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.05
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	for level in 7:
		env.set_glow_level(level, 1.0 if level in [1, 2, 3, 4] else 0.0)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	add_child(sun)
	apply()


func _process(delta: float) -> void:
	if running:
		hour = fposmod(hour + delta / HOUR_SECONDS, 24.0)
		apply()


# How dark it is, from 0 (day) to 1 (night).
func darkness() -> float:
	if hour >= 7.4 and hour <= 18.2:
		return 0.0
	if hour > 18.2 and hour < 20.4:
		return smoothstep(18.2, 20.4, hour)
	if hour >= 5.2 and hour < 7.4:
		return 1.0 - smoothstep(5.2, 7.4, hour)
	return 1.0


# The two moments around `hour` and how far between them we are.
func _moment() -> Array:
	for i in MOMENTS.size() - 1:
		var a: Array = MOMENTS[i]
		var b: Array = MOMENTS[i + 1]
		if hour >= a[0] and hour <= b[0]:
			return [a, b, smoothstep(0.0, 1.0, (hour - a[0]) / (b[0] - a[0]))]
	return [MOMENTS[0], MOMENTS[0], 0.0]


# The direction towards the sun: it rises in the east (+x) at about 6:30,
# crosses the south (+z) and sets over the west (-x) at about 19:00.
static func sun_direction(elevation_deg: float, h: float) -> Vector3:
	var compass := deg_to_rad(lerpf(105.0, 255.0, clampf((h - 6.5) / 12.5, 0.0, 1.0)))
	var el := deg_to_rad(elevation_deg)
	return Vector3(sin(compass) * cos(el), sin(el), -cos(compass) * cos(el)).normalized()


func apply() -> void:
	var m := _moment()
	var a: Array = m[0]
	var b: Array = m[1]
	var t: float = m[2]
	var elevation := lerpf(a[2], b[2], t)
	var color: Color = (a[3] as Color).lerp(b[3], t)
	var energy := lerpf(a[4], b[4], t)
	var to_sun := sun_direction(elevation, hour)
	var by_moon := elevation < -2.0
	var to_light := MOON_DIR.normalized() if by_moon else to_sun
	if not by_moon:
		to_light.y = maxf(to_light.y, 0.05)
	sun.global_basis = Basis.looking_at(-to_light.normalized(), Vector3.UP)
	sun.light_color = color
	sun.light_energy = energy
	sun.shadow_enabled = energy > 0.05
	RenderingServer.global_shader_parameter_set("sun_dir", to_light.normalized())
	var d := darkness()
	dark = d
	_show_sky(a[1], b[1], t, to_sun)
	var horizon: Color = (SkyPhotos.SKIES[a[1]].horizon as Color).lerp(SkyPhotos.SKIES[b[1]].horizon, t)
	env.fog_light_color = Color(horizon.r, horizon.g, horizon.b) * 0.35
	env.fog_light_energy = 1.0
	env.fog_density = lerpf(0.00038, 0.0006, d)
	env.tonemap_exposure = lerpf(0.78, 1.3, d)
	if absf(d - _night) > 0.005:
		_night = d
		RenderingServer.global_shader_parameter_set("night", d)
		for mat in Kit.night:
			mat.emission_energy_multiplier = Kit.night[mat] * d
		for mat in Kit.pools:
			mat.albedo_color = Kit.pools[mat] * d
		for mat in Kit.walls:
			mat.set_shader_parameter("night", d)


# Fades between the two photo skies, turned so their sun glow sits on our
# sun. Only updates the sky when it has changed enough to see: each change
# makes the engine redo the sky's reflections.
func _show_sky(from: String, to: String, t: float, to_sun: Vector3) -> void:
	var sun_phi := snappedf(atan2(to_sun.x, -to_sun.z), 0.02)
	var moon_phi := atan2(MOON_DIR.x, -MOON_DIR.z)
	var want := {"a": from, "b": to, "t": snappedf(t, 0.02), "phi": sun_phi}
	if want == _shown:
		return
	_shown = want
	var sa: Dictionary = SkyPhotos.SKIES[from]
	var sb: Dictionary = SkyPhotos.SKIES[to]
	sky_mat.set_shader_parameter("sky_a", _texture(from))
	sky_mat.set_shader_parameter("sky_b", _texture(to))
	# the night photo is a bright moonlit sky: a city's night is darker,
	# its light comes from the lamps
	sky_mat.set_shader_parameter("energy_a", sa.energy * (NIGHT_SKY if from == "night" else 1.0))
	sky_mat.set_shader_parameter("energy_b", sb.energy * (NIGHT_SKY if to == "night" else 1.0))
	sky_mat.set_shader_parameter("blend", want.t)
	# each photo turned so its sun (or the night's moon) is where ours is
	sky_mat.set_shader_parameter("turn_a", sa.sun_phi - (moon_phi if from == "night" else sun_phi))
	sky_mat.set_shader_parameter("turn_b", sb.sun_phi - (moon_phi if to == "night" else sun_phi))
	var horizon: Color = (sa.horizon as Color).lerp(sb.horizon, t)
	sky_mat.set_shader_parameter("ground", Color(horizon.r, horizon.g, horizon.b) * 0.25)


func _texture(name: String) -> Texture2D:
	if not _textures.has(name):
		_textures[name] = load("res://assets/real/sky_%s.png" % name)
	return _textures[name]
