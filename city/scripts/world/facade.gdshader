// Building walls: a texture laid in world space (so windows line up floor
// by floor across buildings), with its night mask lighting some windows
// after dark. `night` goes from 0 (day) to 1 (night).
shader_type spatial;

uniform sampler2D day : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lit : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tile = vec3(6.0, 6.4, 6.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float night = 0.0;
uniform float glow = 1.3;
uniform float roughness = 0.9;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 uv;
	if (n.y > 0.7) {
		uv = wpos.xz / tile.xz;
	} else if (n.x > n.z) {
		uv = vec2(wpos.z * -sign(wnorm.x) / tile.z, -wpos.y / tile.y);
	} else {
		uv = vec2(wpos.x * sign(wnorm.z) / tile.x, -wpos.y / tile.y);
	}
	ALBEDO = texture(day, uv).rgb * tint.rgb;
	ROUGHNESS = roughness;
	EMISSION = texture(lit, uv).rgb * night * glow;
}
