// The Mediterranean (and the Rhumel): a flat surface whose ripples are three
// layers of noise normal maps drifting different ways, calmer far away. It
// is mostly a mirror: low roughness and water's weak reflectance, so the sky
// photo and the sun glitter on it; underneath, deep blue-green water.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D waves : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 deep : source_color = vec4(0.02, 0.15, 0.27, 1.0);
uniform vec4 shallow : source_color = vec4(0.05, 0.33, 0.42, 1.0);
uniform float strength = 0.55;
uniform float speed = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME * speed;
	vec2 n1 = texture(waves, p / 21.0 + vec2(t * 0.011, t * 0.006)).xy * 2.0 - 1.0;
	vec2 n2 = texture(waves, p / 7.3 + vec2(-t * 0.021, t * 0.017)).xy * 2.0 - 1.0;
	vec2 n3 = texture(waves, p / 83.0 + vec2(t * 0.003, -t * 0.005)).xy * 2.0 - 1.0;
	vec2 nxy = (n1 * 0.55 + n2 * 0.3 + n3 * 0.7) * strength;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	nxy *= mix(1.0, 0.3, clamp(dist / 500.0, 0.0, 1.0));
	vec3 n = normalize(vec3(nxy.x, 1.0, nxy.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(deep.rgb, shallow.rgb, facing * 0.6 + n3.x * 0.1);
	ROUGHNESS = 0.03;
	SPECULAR = 0.3;
	METALLIC = 0.0;
}
