// Photo materials (Poly Haven, CC0) laid in world space: colour, normal and
// AO/roughness/metal maps, one repeat every `tile` metres. Each face takes
// the texture from the side it faces, so walls, floors and slopes all get it
// at the same size, whatever the shape is scaled to. A slow variation of the
// colour hides the repeats on big surfaces. Instance colours (MultiMesh) and
// `tint` colour it.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile = 3.0;
uniform float normal_strength = 1.0;
uniform float rough_scale = 1.0;
uniform float vary = 0.18;
uniform float grime = 0.0;  // walls: darker towards the ground and under ledges

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 icolor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	icolor = COLOR;
}

void fragment() {
	vec3 n = normalize(wnorm);
	vec3 a = abs(n);
	vec2 st;
	vec3 t;
	if (a.y >= a.x && a.y >= a.z) {
		st = vec2(wpos.x, wpos.z * sign(n.y));
		t = vec3(1.0, 0.0, 0.0);
	} else if (a.z >= a.x) {
		st = vec2(wpos.x * sign(n.z), -wpos.y);
		t = vec3(sign(n.z), 0.0, 0.0);
	} else {
		st = vec2(-wpos.z * sign(n.x), -wpos.y);
		t = vec3(0.0, 0.0, -sign(n.x));
	}
	vec2 uv = st / tile;
	t = normalize(t - n * dot(n, t));
	vec3 b = cross(n, t);
	vec3 col = texture(albedo_tex, uv).rgb;
	// large, slow patches of lighter and darker
	float blot = texture(albedo_tex, st / (tile * 11.3) + vec2(0.37, 0.71)).g;
	float blot2 = texture(albedo_tex, st / (tile * 4.1) + vec2(0.13, 0.29)).r;
	col *= 1.0 + vary * ((blot - 0.5) * 1.6 + (blot2 - 0.5) * 0.8);
	vec3 arm = texture(arm_tex, uv).rgb;
	vec2 nxy = texture(normal_tex, uv).xy * 2.0 - 1.0;
	nxy *= normal_strength;
	vec3 nm = vec3(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	vec3 nw = normalize(t * nm.x + b * nm.y + n * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float dirt = 1.0;
	if (grime > 0.0 && a.y < 0.5) {
		float h = fract(wpos.y / 3.2);
		dirt = mix(1.0, 0.86 + 0.14 * smoothstep(0.0, 0.5, h), grime);
	}
	ALBEDO = col * tint.rgb * icolor.rgb * dirt;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(arm.g * rough_scale, 0.04, 1.0);
	METALLIC = arm.b;
}
