// The ground of a real city. Its height comes from the mesh; what covers it
// is read from the city's "paint" (made from OpenStreetMap by
// tools/osm_city.py): asphalt where the streets are, a worn centre line,
// stone setts on walkways and squares, steps on the Casbah's stairs, paving
// slabs in town, grass in parks, dry earth, scrub and rock on the hills,
// and stone-pitched banks where the town climbs a slope. Past the coastline
// the ground is cut away: a quay wall and the sea take over.
//
// The pavements stand a kerb's height above the street. The mesh is far too
// coarse for that (a height every 8 m), so the step is drawn by parallax:
// what is off the street is looked up where the eye's ray is KERB metres
// above the ground, and where that ray came through the kerb's side, the
// kerb's face is drawn. Near to, pavements hide the gutter behind their
// edge and show their kerbstones, as a real step would.
//
// At night the street lamps' light comes from the city's lamp map
// (tools/bake_lamps.py): how much reaches each spot and from where, so the
// setts keep their relief in it and shine a little towards the lamp.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D paint : filter_linear, repeat_disable;       // R road, G centre line, B walkway, A coast
uniform sampler2D cover : filter_linear, repeat_disable;       // R park, G built-up, B stairs, A old quarter
uniform sampler2D lamps : hint_default_black, filter_linear, repeat_disable;  // R light, GB the way to the lamp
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
uniform sampler2D bank_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grass_tint : source_color = vec3(0.74, 0.98, 0.58);
uniform vec3 earth_tint : source_color = vec3(0.86, 0.78, 0.62);
uniform vec3 paving_tint : source_color = vec3(0.86, 0.88, 0.9);
uniform vec3 asphalt_tint : source_color = vec3(0.7, 0.7, 0.7);
uniform vec3 kerb_stone : source_color = vec3(0.56, 0.55, 0.52);
uniform vec3 kerb_red : source_color = vec3(0.56, 0.09, 0.07);
uniform vec3 kerb_white : source_color = vec3(0.8, 0.8, 0.77);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.79, 0.5);
uniform float paving_scale = 2.4;   // metres one photo of the paving covers
uniform float setts_scale = 1.35;
uniform float painted_kerbs = 0.3;  // how much of the kerbs is painted red and white
uniform float lamp_gain = 2.4;
uniform float setts_in_town = 0.0;  // 1: the streets themselves are stone setts (old Oran)
global uniform float night;

const float KERB = 0.14;   // the pavement's height above the street
const float PI8 = 0.3926991;

varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float metres(float code) {
	return (code - 0.50196) * 24.0945;
}

float cell_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 muv = (wpos.xz + map_size * 0.5) / map_size;
	vec4 p0 = texture(paint, muv);
	if (metres(p0.a) > 0.4) {
		discard;
	}
	vec4 c = texture(cover, muv);
	vec3 n = normalize(wnor);
	float slope = 1.0 - n.y;
	vec3 to_eye = CAMERA_POSITION_WORLD - wpos;
	float eye_dist = length(to_eye);
	vec3 eye = to_eye / eye_dist;
	float aa = clamp(length(vec2(dFdx(wpos.x), dFdy(wpos.x))) + length(vec2(dFdx(wpos.z), dFdy(wpos.z))), 0.02, 2.0);
	float town = smoothstep(0.22, 0.5, c.g);
	float old = max(setts_in_town, c.a);

	// --- the step of the kerb -------------------------------------------------
	// `slide` is how far towards the eye its ray is one kerb above the ground
	float lift = KERB * town * (1.0 - smoothstep(55.0, 85.0, eye_dist));
	float up = dot(eye, n);
	vec3 slide = (eye - n * up) / max(up, 0.16) * lift;
	vec3 q = wpos + slide;            // where the ray meets the pavement's level
	vec4 p1 = texture(paint, (q.xz + map_size * 0.5) / map_size);
	float sd0 = metres(p0.r);         // metres from the kerb, negative on the street
	float sd1 = metres(p1.r);
	float in0 = smoothstep(-aa, aa, sd0);
	float in1 = smoothstep(-aa, aa, sd1);
	float stepped = smoothstep(0.0, 0.03, lift);
	// which way the kerb runs here: towards where the street is nearer
	float gx = metres(texture(paint, muv + vec2(1.2 / map_size.x, 0.0)).r) - sd0;
	float gz = metres(texture(paint, muv + vec2(0.0, 1.2 / map_size.y)).r) - sd0;
	vec2 grad = normalize(vec2(gx, gz) + vec2(1e-4, 0.0));
	// kerbstones a metre long; their run is kept to one of 16 headings so
	// the joints stay put from pixel to pixel
	float heading = floor(atan(grad.y, grad.x) / PI8 + 0.5) * PI8;
	float along = dot(q.xz, vec2(-sin(heading), cos(heading)));
	float joint = (1.0 - smoothstep(0.012, 0.012 + aa * 0.6, abs(fract(along) - 0.5))) * (1.0 - smoothstep(0.05, 0.25, aa));
	float painted = step(1.0 - painted_kerbs, cell_hash(floor(wpos.xz / 46.0))) * (1.0 - c.a);
	vec3 kerb_col = mix(kerb_stone, mod(floor(along), 2.0) < 0.5 ? kerb_red : kerb_white, painted * 0.92) * (1.0 - 0.45 * joint);

	// --- what is off the street (looked up at q) ---------------------------------
	vec2 uv = q.xz;
	vec3 paving = texture(paving_tex, uv / paving_scale).rgb * paving_tint;
	vec3 setts = texture(setts_tex, uv / setts_scale).rgb;
	vec3 grass = texture(grass_tex, uv / 3.0).rgb * grass_tint;
	vec3 earth = texture(earth_tex, uv / 4.0).rgb * earth_tint;
	float blot = texture(earth_tex, uv / 47.0).g;
	// the land itself: grass and scrub, dry earth, rock where it is steep
	vec3 wild = mix(earth, grass * vec3(0.82, 0.86, 0.7), clamp(0.35 + (blot - 0.45) * 2.4, 0.0, 1.0));
	// steep ground is laid on its side so nothing stretches: bare rock in
	// the wild (the gorge of Constantine, the capes), and in town a bank
	// pitched with stone, as under the boulevards of Alger and Oran
	bool by_x = abs(n.x) > abs(n.z);
	vec2 side = vec2(by_x ? wpos.z : wpos.x, wpos.y * 1.5);
	vec3 rock = texture(rock_tex, side / 9.0).rgb * vec3(0.95, 0.88, 0.8);
	vec3 bank = texture(bank_tex, side / 4.2).rgb;
	bank = bank * bank * vec3(1.5, 1.4, 1.26) * (0.8 + 0.4 * blot);  // squared: its joints and shadows show from afar
	wild = mix(wild, rock, smoothstep(0.1, 0.24, slope));
	vec3 land = mix(wild, paving, town * (1.0 - smoothstep(0.1, 0.2, slope)));
	land = mix(land, bank, town * smoothstep(0.12, 0.22, slope));
	float park = smoothstep(0.35, 0.65, c.r);
	land = mix(land, grass, park * (1.0 - smoothstep(0.3, 0.5, slope)));
	float bump = town * (1.0 - park) * (1.0 - smoothstep(0.1, 0.2, slope));  // how much of the paving's relief shows
	vec2 land_n = (texture(paving_nor, uv / paving_scale).xy * 2.0 - 1.0) * bump;
	float land_rough = mix(0.95, 0.78, town);
	// walkways, squares and stairs: stone setts
	float on_walk = 1.0 - smoothstep(-aa, aa, metres(p1.b));
	vec3 walk_col = setts * (0.86 + 0.28 * blot);
	float stairs = smoothstep(0.3, 0.6, c.b) * smoothstep(0.012, 0.04, slope);
	float riser = smoothstep(0.75, 0.95, fract(wpos.y / 0.17)) * stairs;
	walk_col = mix(walk_col, walk_col * 0.45, riser);
	vec2 setts_n = texture(setts_nor, uv / setts_scale).xy * 2.0 - 1.0;
	land = mix(land, walk_col, on_walk);
	land_n = mix(land_n, setts_n, on_walk);
	land_rough = mix(land_rough, 0.7, on_walk);
	// the kerbstones along the pavement's edge
	float edge = (1.0 - smoothstep(0.17, 0.17 + aa, sd1)) * stepped * (1.0 - on_walk * c.a);
	land = mix(land, kerb_col * (0.92 + 0.16 * blot), edge);
	land_n *= 1.0 - edge;

	// --- the street (looked up where the ground really is) ------------------------
	vec2 ruv = wpos.xz;
	float macro = texture(earth_tex, ruv / 47.0).g;
	vec3 asphalt = texture(asphalt_tex, ruv / 4.0).rgb * asphalt_tint;
	vec3 road_setts = texture(setts_tex, ruv / setts_scale).rgb * 0.92;
	vec3 road = mix(asphalt, road_setts, old) * (0.86 + 0.28 * macro);
	vec2 road_n = mix(texture(asphalt_nor, ruv / 4.0).xy, texture(setts_nor, ruv / setts_scale).xy, old) * 2.0 - 1.0;
	float line = (1.0 - smoothstep(0.07, 0.07 + aa, p0.g * 8.0)) * step(sd0, -2.0) * (1.0 - old);
	float worn = 0.3 + 0.7 * smoothstep(0.35, 0.6, macro);
	road = mix(road, vec3(0.8, 0.79, 0.74), line * worn);
	// dust and shade gather in the gutter
	road *= 0.74 + 0.26 * smoothstep(0.0, 0.5, -sd0);
	float road_rough = mix(0.86, 0.72, old);

	// --- the kerb's face, where the ray came in through the pavement's side ------
	float face_y = clamp(sd0 / max(sd0 - sd1, 0.001), 0.0, 1.0);
	vec3 face = kerb_col * (0.5 + 0.4 * face_y);
	float on_face = in0 * (1.0 - in1) * stepped;

	vec3 col = mix(mix(road, face, in0 * stepped), land, in1);
	vec2 nxy = mix(road_n * (1.0 - in0 * stepped), land_n, in1);
	float rough = mix(mix(road_rough, 0.8, in0 * stepped), land_rough, in1);

	vec3 t = normalize(vec3(1.0, 0.0, 0.0) - n * n.x);
	vec3 bt = cross(t, n);
	vec3 nw = normalize(t * nxy.x + bt * nxy.y + n * sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	// the face looks across the street
	nw = normalize(mix(nw, vec3(-grad.x, 0.7, -grad.y), on_face));

	// --- the street lamps at night -----------------------------------------------
	vec3 lm = texture(lamps, muv).rgb;
	float lit = lm.r * lm.r * night;
	vec2 lxz = lm.gb * 2.0 - 1.0;
	vec3 to_lamp = normalize(vec3(lxz.x, sqrt(max(0.06, 1.0 - dot(lxz, lxz))), lxz.y));
	float facing = max(dot(nw, to_lamp), 0.0);
	float glint = pow(max(dot(nw, normalize(to_lamp + eye)), 0.0), 28.0) * (1.0 - rough) * 1.6;

	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
	// and away from any lamp, the faint glow a town at night throws back on itself
	float glow = 0.045 * night * town;
	EMISSION = lamp_color * (lit * lamp_gain * (col * facing + glint) + col * glow);
}
