// A building as one instanced box (the hand-built cities and the buildings
// of set pieces). The facade is painted by facade.gdshaderinc. Close up,
// the piers, sills, lintels, balconies and open shutters are real geometry
// (facades.gd), set in front of this body by `recess` metres.
//
// Instance data: COLOR tints the walls; INSTANCE_CUSTOM.x is the building's
// number (0..2047), .y which of the three shutter colours it has.
shader_type spatial;
render_mode specular_schlick_ggx;

#include "facade.gdshaderinc"

varying vec3 lpos;
varying vec3 size;
varying vec3 lnorm;
varying vec3 wtan;
varying vec3 wbit;
varying vec3 wnor;
varying vec4 icolor;
varying float bid;
varying float shutter_i;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lpos = VERTEX * size;
	lnorm = NORMAL;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 t_obj;
	if (abs(NORMAL.y) > 0.5) t_obj = vec3(1.0, 0.0, 0.0);
	else if (abs(NORMAL.z) > 0.5) t_obj = vec3(sign(NORMAL.z), 0.0, 0.0);
	else t_obj = vec3(0.0, 0.0, -sign(NORMAL.x));
	wtan = normalize((MODEL_MATRIX * vec4(t_obj, 0.0)).xyz);
	wbit = cross(wnor, wtan);
	icolor = COLOR;
	bid = INSTANCE_CUSTOM.x;
	shutter_i = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec3 n = normalize(lnorm);
	uint face;
	float u;
	float len;
	if (abs(n.y) > 0.5) {
		face = 4u;
		u = lpos.x + size.x * 0.5;
		len = size.x;
	} else if (abs(n.z) > abs(n.x)) {
		face = n.z > 0.0 ? 0u : 1u;
		u = n.z > 0.0 ? lpos.x + size.x * 0.5 : size.x * 0.5 - lpos.x;
		len = size.x;
	} else {
		face = n.x > 0.0 ? 2u : 3u;
		u = n.x > 0.0 ? size.z * 0.5 - lpos.z : lpos.z + size.z * 0.5;
		len = size.z;
	}
	float v = lpos.y + size.y * 0.5;
	uint b = uint(bid + 0.5);
	vec3 shutter_color = shutter_i < 0.5 ? shutter_a.rgb : (shutter_i < 1.5 ? shutter_b.rgb : shutter_c.rgb);
	vec3 col;
	float rough;
	float spec;
	float metal;
	vec3 emit;
	float flat_n;
	vec2 nxy;
	float ao;
	facade(u, v, len, size.y, b, face, face == 4u, lpos.xz, icolor.rgb, shutter_color, shops > 0.5 ? ground_h : 0.0, true, vec2(0.0), col, rough, spec, metal, emit, flat_n, nxy, ao);
	vec3 nm = vec3(nxy * (1.0 - flat_n), 1.0);
	nm.z = sqrt(max(0.0, 1.0 - dot(nm.xy, nm.xy)));
	vec3 nw = normalize(wtan * nm.x + wbit * nm.y + wnor * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	AO = mix(ao, 1.0, flat_n);
	AO_LIGHT_AFFECT = 0.2;
	EMISSION = emit;
}
