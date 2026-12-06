// Leaves (palm fronds and fans, the crowns of trees): pictures of leaves
// modelled in Blender (tools/blender/foliage.py), see-through around the
// leaflets, each leaflet catching the sun by its own slope (the normal
// map), both sides lit, light passing through them against the sun, and a
// slow sway in the wind that grows towards the tips (each plant sways on
// its own beat).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform float relief = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.12;
uniform vec3 crown = vec3(0.0, 8.0, 0.0);  // where the fronds start, in the mesh

varying float shade;

void vertex() {
	vec3 from_top = VERTEX - crown;
	float reach = length(from_top.xz);
	vec3 world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float beat = TIME * 1.3 + world.x * 0.21 + world.z * 0.17;
	float bend = sway * reach * reach * 0.06;
	VERTEX.y += sin(beat + reach * 0.6) * bend;
	VERTEX.xz += normalize(from_top.xz + vec2(0.001)) * sin(beat * 0.7) * bend * 0.4;
	shade = 0.75 + 0.25 * clamp(from_top.y * 0.4 + 0.5, 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(leaf, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c.rgb * tint.rgb * shade * COLOR.rgb;
	NORMAL_MAP = texture(leaf_nor, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.55;
	SPECULAR = 0.3;
	BACKLIGHT = c.rgb * 0.3;
}
