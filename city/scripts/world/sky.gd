# The sky, the sun and the time of day. One game hour lasts a real minute.
# At night the city's windows, lamps and monuments light up (every material
# registered in Kit.night).
class_name DaySky
extends Node3D

const HOUR_SECONDS := 60.0

var hour := 17.5
var running := true
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var moon: MeshInstance3D
var _night := -1.0

# Sky colours at four moments: [top, horizon, light colour, light energy].
const DAY := [Color("#4f8fd6"), Color("#bfe2f2"), Color("#fff4e2"), 1.3]
const SUNSET := [Color("#3d5a9a"), Color("#ffa05a"), Color("#ffb36b"), 1.0]
const DUSK := [Color("#1d2a55"), Color("#c26a6a"), Color("#8f7aa8"), 0.35]
const NIGHT := [Color("#070b1e"), Color("#1d2b4f"), Color("#7f93c8"), 0.18]


func _ready() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 25.0
	sky_mat.sun_curve = 0.1
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.25
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	for level in 7:
		env.set_glow_level(level, 1.0 if level in [1, 2, 3] else 0.0)
	env.ambient_light_color = Color("#3c4d7e")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 90.0
	sun.shadow_blur = 1.5
	add_child(sun)
	moon = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 30
	s.height = 60
	moon.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#f4f1d6")
	moon.material_override = m
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon)
	apply()


func _process(delta: float) -> void:
	if running:
		hour = fposmod(hour + delta / HOUR_SECONDS, 24.0)
		apply()


# How dark it is, from 0 (day) to 1 (night).
func darkness() -> float:
	if hour >= 7.0 and hour <= 18.0:
		return 0.0
	if hour > 18.0 and hour < 20.5:
		return (hour - 18.0) / 2.5
	if hour >= 5.0 and hour < 7.0:
		return 1.0 - (hour - 5.0) / 2.0
	return 1.0


func apply() -> void:
	# The sun rises at 6 in the east and sets at 19 in the west (over the sea).
	var day_share := clampf((hour - 6.0) / 13.0, 0.0, 1.0)
	var elevation := sin(day_share * PI) * 65.0
	var azimuth := lerpf(100.0, 260.0, day_share)
	if hour < 6.0 or hour > 19.0:
		elevation = -20.0
	sun.rotation_degrees = Vector3(-maxf(elevation, 4.0), azimuth, 0)
	var d := darkness()
	var low := 1.0 - clampf(elevation / 25.0, 0.0, 1.0)  # how low the sun is
	var c: Array = _mix(_mix(DAY, SUNSET, low if d == 0.0 else 1.0), _mix(DUSK, NIGHT, clampf(d * 1.6 - 0.6, 0.0, 1.0)), clampf(d * 1.6, 0.0, 1.0))
	sky_mat.sky_top_color = c[0]
	sky_mat.sky_horizon_color = c[1]
	sky_mat.ground_horizon_color = c[1]
	sky_mat.ground_bottom_color = c[0].darkened(0.3)
	sun.light_color = c[2]
	sun.light_energy = c[3]
	sun.shadow_enabled = d < 0.85
	# moonlight: a blue ambient light that takes over as the sky goes dark
	env.ambient_light_sky_contribution = lerpf(1.0, 0.25, d)
	env.ambient_light_energy = lerpf(0.55, 1.2, d)
	env.fog_light_color = c[1].darkened(0.1)
	env.fog_density = lerpf(0.0014, 0.0022, d)
	var moon_dir := Vector3(0.4, 0.45, -1.0).normalized()
	moon.position = moon_dir * 1500.0
	moon.visible = d > 0.3
	if absf(d - _night) > 0.01:
		_night = d
		for mat in Kit.night:
			mat.emission_energy_multiplier = Kit.night[mat] * d
		for mat in Kit.pools:
			mat.albedo_color = Kit.pools[mat] * d
		for mat in Kit.walls:
			mat.set_shader_parameter("night", d)


static func _mix(a: Array, b: Array, t: float) -> Array:
	return [a[0].lerp(b[0], t), a[1].lerp(b[1], t), a[2].lerp(b[2], t), lerpf(a[3], b[3], t)]
