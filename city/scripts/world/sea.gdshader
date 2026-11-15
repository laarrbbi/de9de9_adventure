// The Mediterranean: deep blue, lighter near the light, with small moving
// waves made in the normals (the surface itself stays flat and cheap).
shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 deep : source_color = vec4(0.04, 0.24, 0.42, 1.0);
uniform vec4 shallow : source_color = vec4(0.12, 0.48, 0.62, 1.0);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	vec2 g = vec2(
		cos(wp.x * 0.35 + t * 1.6) * 0.07 + cos((wp.x + wp.z) * 0.9 + t * 2.4) * 0.04 + cos(wp.x * 2.3 - t * 3.1) * 0.015,
		sin(wp.z * 0.45 + t * 1.2) * 0.07 + sin((wp.x - wp.z) * 0.7 + t * 1.9) * 0.04 + sin(wp.z * 2.1 + t * 2.7) * 0.015);
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep.rgb, shallow.rgb, 0.35 + 0.3 * fres);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	METALLIC = 0.0;
}
