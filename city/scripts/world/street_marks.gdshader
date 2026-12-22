// What is painted on a real city's streets or set into them (built by
// street_dress.gd as thin meshes lying on the ground): zebra crossings, worn
// by the tyres, manhole covers, gutter grates and patches of new tarmac
// (pieces of street_marks.png), and the tram's steel rails in their bed.
// UV2.x says which: 0 stripes (UV.x in metres across the street, UV.y 0..1
// along the crossing), 1 a piece of the picture, 2 a rail, 3 the tram's bed
// (UV.y in metres along it).
// Lifted a hair towards the eye so it never flickers against the ground,
// and lit at night by the city's lamp map like the ground under it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, specular_schlick_ggx;

uniform sampler2D marks : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D lamps : hint_default_black, filter_linear, repeat_disable;
uniform vec2 map_size = vec2(3328.0, 6656.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.79, 0.5);
uniform float lamp_gain = 2.4;
global uniform float night;

varying vec3 wpos;
varying float kind;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Soft blotches about `size` metres across, 0..1.
float blotch(vec2 p, float size) {
	vec2 q = p / size;
	vec2 i = floor(q);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(q));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	kind = UV2.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - wpos;
	float d = length(to_eye);
	VERTEX += to_eye / d * min(0.035 + d * 0.004, 0.6);
}

void fragment() {
	vec3 col;
	float alpha;
	float rough = 0.75;
	float metal = 0.0;
	if (kind < 0.5) {
		// white stripes half a metre wide, worn away where the wheels pass
		float fw = fwidth(UV.x);
		float stripe = 1.0 - smoothstep(0.25 - fw, 0.25 + fw, abs(fract(UV.x) - 0.5));
		float ends = smoothstep(0.0, 0.05, UV.y) * smoothstep(0.0, 0.05, 1.0 - UV.y);
		float worn = 0.45 * blotch(wpos.xz, 0.9) + 0.55 * blotch(wpos.xz, 0.11);
		col = vec3(0.62, 0.61, 0.58);
		alpha = stripe * ends * (0.35 + 0.6 * smoothstep(0.25, 0.6, worn));
	} else if (kind < 1.5) {
		vec4 t = texture(marks, UV);
		col = t.rgb;
		alpha = t.a;
		rough = 0.6;
		metal = 0.3 * step(0.9, t.a);
	} else if (kind < 2.5) {
		// a rail: dark steel, its top polished by the wheels
		float top = 1.0 - smoothstep(0.2, 0.45, abs(UV.x - 0.5));
		col = mix(vec3(0.16, 0.15, 0.14), vec3(0.5, 0.5, 0.52), top);
		alpha = 1.0;
		rough = mix(0.7, 0.28, top);
		metal = 0.8;
	} else {
		// the tram's bed: concrete slabs between the lanes
		float joint = 1.0 - smoothstep(0.0, 0.03 + fwidth(UV.y), abs(fract(UV.y / 2.5) - 0.5) * 2.5);
		col = vec3(0.33, 0.325, 0.31) * (0.85 + 0.3 * blotch(wpos.xz, 1.6)) * (1.0 - 0.4 * joint);
		alpha = 0.9 * smoothstep(0.0, 0.06, UV.x) * smoothstep(0.0, 0.06, 1.0 - UV.x);
		rough = 0.85;
	}
	vec3 lm = texture(lamps, (wpos.xz + map_size * 0.5) / map_size).rgb;
	vec2 lxz = lm.gb * 2.0 - 1.0;
	float lit = lm.r * lm.r * night * sqrt(max(0.06, 1.0 - dot(lxz, lxz)));
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = col * lamp_color * (lit * lamp_gain);
}
