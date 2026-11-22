// The ground of a real city. Its height comes from the mesh; what covers it
// is read from the city's "paint" (made from OpenStreetMap by
// tools/osm_city.py): asphalt where the streets are, a pale kerb along them,
// worn centre lines, stone setts on walkways and squares, steps on the
// Casbah's stairs, paving in town, grass in parks, dry earth, scrub and rock
// on the hills. Past the coastline the ground is cut away: a quay wall and
// the sea take over.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D paint : filter_linear, repeat_disable;       // R road, G centre line, B walkway, A coast
uniform sampler2D cover : filter_linear, repeat_disable;       // R park, G built-up, B stairs, A old quarter
uniform vec2 map_size = vec2(3328.0, 6656.0);
uniform sampler2D asphalt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D setts_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D setts_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint : source_color = vec3(0.74, 0.98, 0.58);
uniform vec3 earth_tint : source_color = vec3(0.86, 0.78, 0.62);
uniform vec3 paving_tint : source_color = vec3(0.86, 0.88, 0.9);
uniform float setts_in_town = 0.0;  // 1: the streets themselves are stone setts (old Oran)
global uniform float night;

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 muv = (wpos.xz + map_size * 0.5) / map_size;
	vec4 p = texture(paint, muv);
	vec4 c = texture(cover, muv);
	float old = max(setts_in_town, c.a);
	float sd_land = (p.a - 0.50196) * 24.0945;
	if (sd_land > 0.4) {
		discard;
	}
	float sd_road = (p.r - 0.50196) * 24.0945;   // metres from the kerb, negative on the road
	float d_centre = p.g * 8.0;
	float sd_walk = (p.b - 0.50196) * 24.0945;
	float aa = clamp(length(vec2(dFdx(wpos.x), dFdy(wpos.x))) + length(vec2(dFdx(wpos.z), dFdy(wpos.z))), 0.02, 2.0);
	float on_road = 1.0 - smoothstep(-aa, aa, sd_road);
	float on_walk = (1.0 - smoothstep(-aa, aa, sd_walk)) * (1.0 - on_road);
	vec3 n = normalize(wnor);
	float slope = 1.0 - n.y;

	vec2 uv = wpos.xz;
	vec3 asphalt = texture(asphalt_tex, uv / 3.5).rgb * 0.92;
	vec3 paving = texture(paving_tex, uv / 2.6).rgb * paving_tint;
	vec3 setts = texture(setts_tex, uv / 2.2).rgb;
	vec3 grass = texture(grass_tex, uv / 3.0).rgb * grass_tint;
	vec3 earth = texture(earth_tex, uv / 4.0).rgb * earth_tint;
	float blot = texture(earth_tex, uv / 47.0).g;
	// the land itself: grass and scrub, dry earth, rock where it is steep
	vec3 wild = mix(earth, grass * vec3(0.82, 0.86, 0.7), clamp(0.35 + (blot - 0.45) * 2.4, 0.0, 1.0));
	// bare rock where it is steep (the gorge of Constantine, the capes): laid
	// on the slope's side so it does not stretch
	vec3 rock = mix(texture(rock_tex, wpos.xy / 9.0).rgb, texture(rock_tex, wpos.zy / 9.0).rgb, step(abs(n.z), abs(n.x)));
	wild = mix(wild, rock * vec3(0.95, 0.88, 0.8), smoothstep(0.1, 0.24, slope));
	float town = smoothstep(0.22, 0.5, c.g);
	vec3 col = mix(wild, paving, town * (1.0 - smoothstep(0.2, 0.36, slope)));
	col = mix(col, grass, smoothstep(0.35, 0.65, c.r) * (1.0 - on_road) * (1.0 - on_walk));
	float bump = town * (1.0 - smoothstep(0.35, 0.65, c.r));  // how much of the paving's normal map shows
	vec2 nxy = (texture(paving_nor, uv / 2.6).xy * 2.0 - 1.0) * bump;
	float rough = mix(0.95, 0.8, town);
	// walkways, squares and stairs: stone setts
	vec3 walk_col = setts * (0.9 + 0.2 * blot);
	float stairs = smoothstep(0.3, 0.6, c.b) * smoothstep(0.012, 0.04, slope);
	float riser = smoothstep(0.75, 0.95, fract(wpos.y / 0.17)) * stairs;
	walk_col = mix(walk_col, walk_col * 0.45, riser);
	col = mix(col, walk_col, on_walk);
	nxy = mix(nxy, texture(setts_nor, uv / 2.2).xy * 2.0 - 1.0, on_walk);
	rough = mix(rough, 0.7, on_walk);
	// the street
	vec3 road_col = mix(asphalt, setts * 0.9, old);
	vec2 road_n = mix(texture(asphalt_nor, uv / 3.5).xy, texture(setts_nor, uv / 2.2).xy, old) * 2.0 - 1.0;
	float line = (1.0 - smoothstep(0.07, 0.07 + aa, d_centre)) * step(sd_road, -2.0) * (1.0 - old);
	float worn = 0.35 + 0.65 * smoothstep(0.3, 0.6, texture(asphalt_tex, uv / 9.0).r * 1.6);
	road_col = mix(road_col, vec3(0.86, 0.85, 0.8), line * worn);
	// darker in the gutters, tyre-polished in the middle of each lane
	road_col *= 0.9 + 0.1 * smoothstep(0.0, 1.2, -sd_road);
	col = mix(col, road_col, on_road);
	nxy = mix(nxy, road_n, on_road);
	rough = mix(rough, 0.82, on_road);
	// the kerb: a pale stone band, lit as if it stood 12 cm high
	float kerb = smoothstep(-aa, 0.0, sd_road) * (1.0 - smoothstep(0.18, 0.18 + aa, sd_road)) * town * (1.0 - on_walk) * (1.0 - old);
	col = mix(col, vec3(0.3, 0.295, 0.28) * (0.9 + 0.2 * blot), kerb * 0.7);
	col *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.35, abs(sd_road + 0.1))) * town;

	vec3 t = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	vec3 bt = cross(t, n);
	vec3 nw = normalize(t * nxy.x + bt * nxy.y + n * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
