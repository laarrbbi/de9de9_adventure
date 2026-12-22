// The buildings of the real cities: meshes baked from OpenStreetMap
// footprints by tools/osm_city.py, a whole district in one draw. Each
// vertex carries what the facade paint needs: UV = metres along the wall
// and up from the building's foot, UV2 = the wall's length and the
// building's height, CUSTOM0 = the building's number, its wall tint and
// shutter colour (tint + 8 x shutter), the wall's number, and flags
// (1: shops on this wall, 8: roof, 16: the building has a ground floor).
shader_type spatial;
render_mode specular_schlick_ggx;

#include "facade.gdshaderinc"

uniform vec3 tints[5] : source_color;
// the street lamps' light at night (tools/bake_lamps.py), as on the ground
uniform sampler2D lamps : hint_default_black, filter_linear, repeat_disable;
uniform vec2 map_size = vec2(3328.0, 6656.0);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.79, 0.5);
uniform float lamp_gain = 2.6;

varying vec2 wall;
varying vec2 dims;
varying vec4 data;
varying vec3 wtan;
varying vec3 wbit;
varying vec3 wnor;
varying vec3 wpos;

void vertex() {
	wall = UV;
	dims = UV2;
	data = CUSTOM0;
	wnor = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// u grows to the right of someone looking at the wall
	wtan = abs(NORMAL.y) > 0.5 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(wnor.z, 0.0, -wnor.x));
	wbit = cross(wnor, wtan);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	uint b = uint(data.x + 0.5);
	int pk = int(data.y + 0.5);
	int flags = int(data.w + 0.5);
	int shutter_i = pk / 8;
	vec3 shutter_color = shutter_i == 0 ? shutter_a.rgb : (shutter_i == 1 ? shutter_b.rgb : shutter_c.rgb);
	bool roof = (flags & 8) != 0;
	vec3 col;
	float rough;
	float spec;
	float metal;
	vec3 emit;
	float flat_n;
	vec2 nxy;
	float ao;
	// how what lies behind the wall's face shifts, per metre of depth
	vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
	vec2 par = -vec2(dot(eye, wtan), dot(eye, wbit)) / max(dot(eye, wnor), 0.18);
	facade(wall.x, wall.y, dims.x, dims.y, b, uint(data.z + 0.5), roof, wpos.xz, tints[pk % 8], shutter_color,
			(flags & 16) != 0 ? ground_h : 0.0, (flags & 1) != 0, par, col, rough, spec, metal, emit, flat_n, nxy, ao);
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
	// The lamps: read a step out from the wall (inside the building the
	// map is dark), strongest on walls that face the lamp, fading above
	// the lamp's height.
	vec3 lm = texture(lamps, (wpos.xz + wnor.xz * 1.7 + map_size * 0.5) / map_size).rgb;
	vec2 lxz = lm.gb * 2.0 - 1.0;
	float facing = clamp(dot(nw.xz, lxz) * 1.5 + 0.3, 0.0, 1.0);
	float low = 1.0 - smoothstep(3.5, 15.0, wall.y);
	float lit = lm.r * lm.r * facing * low * night * (roof ? 0.0 : 1.0);
	EMISSION = emit + col * lamp_color * (lit * lamp_gain + 0.04 * night * low);  // + the town's own faint glow
}
