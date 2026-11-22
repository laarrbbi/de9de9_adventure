// A flag on its pole: the cloth (vertex colour alpha 1, UV.x from the hoist
// to the free edge) waves; the pole (alpha 0) keeps still and takes its
// vertex colour. Each flag waves in its own time.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D flag_tex : source_color, filter_linear_mipmap;
uniform float speed = 2.4;
uniform float reach = 0.16;
global uniform float night;

varying float cloth;

void vertex() {
	cloth = COLOR.a;
	float k = cloth * UV.x;
	float ph = TIME * speed - (MODEL_MATRIX[3].x + MODEL_MATRIX[3].z) * 0.37;
	float wave = sin(UV.x * 6.5 - ph) + 0.4 * sin(UV.x * 11.0 + UV.y * 3.0 - ph * 1.7);
	VERTEX += NORMAL * wave * reach * k;
	VERTEX.y -= k * UV.x * 0.12 * (1.0 + 0.3 * sin(ph * 0.6));
}

void fragment() {
	vec3 col = mix(COLOR.rgb, texture(flag_tex, UV).rgb, cloth);
	ALBEDO = col;
	ROUGHNESS = mix(0.4, 0.9, cloth);
	METALLIC = mix(0.5, 0.0, cloth);
	EMISSION = col * cloth * night * 0.35;
}
