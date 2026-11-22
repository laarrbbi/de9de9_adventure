// A monument's stone: the photo material of surface.gdshader, and after dark
// the glow of the floodlights on it. The floodlight's colour goes with the
// height (flood_low at flood_y0, flood_mid half way, flood_high at flood_y1),
// so the Maqam can be green at its foot and red at its top. It is brighter
// under ledges and arches than on top of things, as light thrown from the
// ground is. Vertex colours tint the stone; their alpha is how much of the
// floodlight a part takes.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tile = 3.0;
uniform float vary = 0.16;
uniform float grime = 0.0;
uniform vec3 flood_low : source_color = vec3(1.0, 0.8, 0.55);
uniform vec3 flood_mid : source_color = vec3(1.0, 0.8, 0.55);
uniform vec3 flood_high : source_color = vec3(1.0, 0.8, 0.55);
uniform float flood_y0 = 0.0;
uniform float flood_y1 = 20.0;
uniform float flood = 1.0;
uniform vec3 flood_from = vec3(0.0);
uniform float flood_fall = 0.7;
uniform float flood_beam = 0.22;  // the projectors' pools of light along the foot of walls
global uniform float night;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 icolor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// the mason's colours are picked by eye (sRGB)
	icolor = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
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
	float blot = texture(albedo_tex, st / (tile * 11.3) + vec2(0.37, 0.71)).g;
	float blot2 = texture(albedo_tex, st / (tile * 4.1) + vec2(0.13, 0.29)).r;
	col *= 1.0 + vary * ((blot - 0.5) * 1.6 + (blot2 - 0.5) * 0.8);
	vec3 arm = texture(arm_tex, uv).rgb;
	vec2 nxy = texture(normal_tex, uv).xy * 2.0 - 1.0;
	vec3 nm = vec3(nxy, sqrt(max(0.0, 1.0 - dot(nxy, nxy))));
	vec3 nw = normalize(t * nm.x + b * nm.y + n * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float dirt = 1.0;
	if (grime > 0.0 && a.y < 0.5) {
		float h = fract(wpos.y / 3.2);
		dirt = mix(1.0, 0.86 + 0.14 * smoothstep(0.0, 0.5, h), grime);
	}
	vec3 albedo = col * tint.rgb * icolor.rgb * dirt;
	ALBEDO = albedo;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = clamp(arm.g, 0.04, 1.0);
	METALLIC = arm.b;
	if (night > 0.01) {
		float k = clamp((wpos.y - flood_y0) / max(0.01, flood_y1 - flood_y0), 0.0, 1.0);
		vec3 fc = k < 0.5 ? mix(flood_low, flood_mid, smoothstep(0.1, 0.9, k * 2.0)) : mix(flood_mid, flood_high, smoothstep(0.1, 0.9, k * 2.0 - 1.0));
		float shade = clamp(0.72 - 0.55 * nw.y, 0.1, 1.3) * (0.7 + 0.3 * arm.r) * mix(1.0, flood_fall, k);
		if (a.y < 0.5) {
			shade *= mix(1.0, 1.0 - flood_beam + 2.0 * flood_beam * (0.5 + 0.5 * cos(st.x * 0.9)), 1.0 - k);
		}
		if (dot(flood_from, flood_from) > 0.01) {
			shade *= mix(0.35, 1.0, smoothstep(-0.25, 0.7, dot(nw, normalize(flood_from))));
		}
		EMISSION = albedo * fc * (flood * night * shade * icolor.a);
	}
}
