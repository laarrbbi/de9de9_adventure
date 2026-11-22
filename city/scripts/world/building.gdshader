// A building's body. The facade is worked out here from where a point is on
// the wall: which bay, which floor, and from a hash of the building, face,
// bay and floor, whether that window's shutters are open, half or closed,
// whether a curtain is drawn and whether its light is on at night. The
// ground floor has shops (signs in French and Arabic), roller shutters and
// doors.
//
// Far away this painted facade is all there is. Close up, the piers, sills,
// lintels, balconies and open shutters are real geometry (facades.gd), set
// in front of this body by `recess` metres: what shows through the openings
// is this shader's glass, closed shutters, shops and signs. facades.gd uses
// the same hash (Facades.chance), so both agree on every window.
//
// Instance data: COLOR tints the walls; INSTANCE_CUSTOM.x is the building's
// number (0..2047), .y which of the three shutter colours it has.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shutter_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D signs_lit : source_color, filter_linear_mipmap;
uniform sampler2D door_tex : source_color, filter_linear_mipmap;
uniform float wall_tile = 3.0;
uniform vec4 shutter_a : source_color = vec4(0.18, 0.43, 0.69, 1.0);
uniform vec4 shutter_b : source_color = vec4(0.18, 0.43, 0.69, 1.0);
uniform vec4 shutter_c : source_color = vec4(0.18, 0.43, 0.69, 1.0);
uniform vec4 frame_color : source_color = vec4(0.95, 0.95, 0.93, 1.0);
uniform float bay = 3.1;
uniform float floor_h = 3.2;
uniform float ground_h = 4.2;
uniform float win_w = 1.2;
uniform float sill = 0.25;
uniform float win_top = 2.55;
uniform float shutter_w = 0.62;
uniform float arch = 0.0;      // 1: round-topped windows (Oran, Constantine)
uniform float shutters = 1.0;  // 0: no shutters (modern, casbah)
uniform float shops = 1.0;     // 0: houses all the way down
uniform float modern = 0.0;    // 1: wide glass bands
uniform float small = 0.0;     // 1: the Casbah's small, few windows
global uniform float night;

varying vec3 lpos;
varying vec3 size;
varying vec3 lnorm;
varying vec3 wtan;
varying vec3 wbit;
varying vec3 wnor;
varying vec4 icolor;
varying float bid;
varying float shutter_i;

uint mixu(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

// Same as Facades.chance(): a number in [0, 1) for this window and purpose.
float chance(uint b, uint face, int bay_i, int floor_i, uint salt) {
	uint k = b * 73856093u ^ face * 19349663u ^ uint(bay_i + 64) * 83492791u ^ uint(floor_i + 8) * 2654435761u ^ salt * 97531u;
	return float(mixu(k) & 0xFFFFFFu) / 16777216.0;
}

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

	// the wall: plaster, a little dirtier low down and under each floor's ledge
	vec2 wuv = vec2(u, -v) / wall_tile;
	if (face == 4u) wuv = vec2(lpos.x, lpos.z) / wall_tile;
	vec3 wall = texture(wall_albedo, wuv).rgb * icolor.rgb;
	float blot = texture(wall_albedo, wuv * 0.09 + vec2(0.3, 0.7) + float(b) * 0.137).g;
	wall *= 0.92 + 0.16 * blot;
	vec3 arm = texture(wall_arm, wuv).rgb;
	vec2 nxy = texture(wall_normal, wuv).xy * 2.0 - 1.0;
	float rough = arm.g;
	float spec = 0.5;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	vec3 col = wall;
	float flat_n = 0.0;  // 1: ignore the plaster's normal map (glass, signs)

	if (face != 4u) {
		col *= mix(0.8, 1.0, smoothstep(0.0, 1.2, v));  // splashes near the pavement
		float nb = max(1.0, floor(len / bay + 0.5));
		float bw = len / nb;
		int bi = int(floor(u / bw));
		float x = u - (float(bi) + 0.5) * bw;
		float gh = shops > 0.5 ? ground_h : 0.0;
		if (v < gh) {
			// --- the ground floor: shops, doors, roller shutters ---
			float kind = chance(b, face, bi, -1, 11u);
			float ow = bw - 0.6;
			if (abs(x) < ow * 0.5 && v < gh - 0.3) {
				flat_n = 1.0;
				if (kind < 0.18 && v < gh - 1.1) {
					// a building's door
					vec2 duv = vec2((x / ow) + 0.5, 1.0 - v / (gh - 1.1));
					col = texture(door_tex, duv).rgb;
					rough = 0.6;
				} else if (v > gh - 1.05) {
					// the shop's sign
					float si = floor(chance(b, face, bi, -1, 12u) * 16.0);
					vec2 cell = vec2(mod(si, 4.0), floor(si / 4.0));
					vec2 suv = (cell + vec2(x / ow + 0.5, 1.0 - (v - (gh - 1.05)) / 0.75)) / 4.0;
					col = texture(signs, suv).rgb;
					emit = texture(signs_lit, suv).rgb * night * 2.2;
					rough = 0.45;
				} else if (kind < 0.42) {
					// pulled-down roller shutter
					float slat = fract(v * 9.0);
					col = vec3(0.42, 0.43, 0.42) * (0.75 + 0.3 * smoothstep(0.1, 0.5, slat) - 0.25 * smoothstep(0.85, 1.0, slat));
					rough = 0.55;
					metal = 0.3;
				} else {
					// shop window: dark glass, shelves inside, lit at night
					// inside: shelves and goods in the dark, seen through glass
					float row = floor(v * 1.6);
					float shelf = step(0.86, fract(v * 1.6)) * step(abs(x), ow * 0.44);
					float cell = floor(x * 3.0 + row * 1.7);
					float h1 = fract(sin(cell * 12.9898 + row * 78.233 + float(b)) * 43758.5453);
					float h2 = fract(sin(cell * 39.346 + row * 11.135 + float(b)) * 24634.6345);
					float goods = step(0.35, fract(v * 1.6)) * step(0.3, h1) * step(abs(x), ow * 0.44);
					vec3 tone = mix(vec3(0.26, 0.23, 0.2), vec3(0.45 * h2, 0.32 + 0.1 * h1, 0.22 + 0.2 * (1.0 - h2)), 0.45);
					vec3 inside = mix(vec3(0.035, 0.035, 0.04), vec3(0.2, 0.18, 0.15), shelf);
					inside = mix(inside, tone * (0.5 + 0.3 * h1), goods * 0.75);
					col = inside;
					rough = 0.07;
					spec = 0.55;
					emit = (vec3(1.0, 0.85, 0.65) * 0.12 + inside * 1.3) * night * (0.6 + 0.4 * chance(b, face, bi, -1, 14u));
					if (abs(abs(x) - ow * 0.5) < 0.05 || v < 0.45) {
						col = frame_color.rgb * 0.5;
						rough = 0.4;
						emit = vec3(0.0);
					}
				}
			} else {
				col *= 0.88;  // the stone base around the shops
			}
		} else {
			// --- the floors above ---
			float above = v - gh;
			int fi = int(floor(above / floor_h));
			float y = above - float(fi) * floor_h;
			float top_floor = floor((size.y - gh) / floor_h);
			bool real_floor = float(fi) < top_floor;
			float ww = modern > 0.5 ? bw - 0.5 : win_w;
			float wb = modern > 0.5 ? 0.9 : sill;
			float wt = modern > 0.5 ? floor_h - 0.35 : win_top;
			bool has_window = real_floor;
			if (small > 0.5) {
				ww = 0.7;
				wb = 1.1;
				wt = 2.1;
				has_window = real_floor && chance(b, face, bi, fi, 9u) < 0.45;
			}
			// round tops: the window ends in a half circle
			float inside_top = wt;
			if (arch > 0.5) inside_top = wt - ww * 0.5 + sqrt(max(0.0, ww * ww * 0.25 - x * x));
			bool in_win = has_window && abs(x) < ww * 0.5 && y > wb && y < inside_top;
			float state = chance(b, face, bi, fi, 1u);  // < .38 open, < .58 half, else closed
			if (in_win) {
				flat_n = 1.0;
				bool shut = shutters > 0.5 && (state >= 0.58 || (state >= 0.38 && x < 0.0));
				float fw = 0.055;
				bool frame = abs(x) > ww * 0.5 - fw || y < wb + fw || y > inside_top - fw || abs(x) < fw * 0.5 || abs(y - (wb + (wt - wb) * 0.74)) < fw * 0.5;
				if (shut) {
					float lx = (x < 0.0 ? x + ww * 0.5 : x) / (ww * 0.5);
					vec3 sh = texture(shutter_tex, vec2(lx, 1.0 - (y - wb) / (wt - wb))).rgb;
					col = sh * shutter_color;
					rough = 0.6;
				} else if (frame) {
					col = frame_color.rgb;
					rough = 0.5;
				} else {
					// glass: dark, reflecting the sky; a curtain in some
					float curtain = chance(b, face, bi, fi, 3u);
					float c_edge = curtain < 0.5 ? -ww * 0.5 + ww * (0.3 + curtain) : ww * 0.5;
					bool behind = x < c_edge && curtain < 0.5;
					col = behind ? vec3(0.42, 0.38, 0.32) * (0.85 + 0.15 * sin(x * 40.0)) : vec3(0.03, 0.035, 0.045);
					rough = behind ? 0.35 : 0.08;
					spec = behind ? 0.5 : 0.6;
					if (chance(b, face, bi, fi, 2u) < 0.4) {
						emit = (behind ? vec3(1.0, 0.68, 0.4) * 1.1 : vec3(1.0, 0.76, 0.48) * 0.55) * night * 1.4;
					}
				}
			} else if (has_window && shutters > 0.5 && y > wb && y < wt && abs(x) > ww * 0.5 && abs(x) < ww * 0.5 + shutter_w
					&& (state < 0.38 || (state < 0.58 && x > 0.0))) {
				// an open leaf, folded back against the wall
				float lx = (abs(x) - ww * 0.5) / shutter_w;
				col = texture(shutter_tex, vec2(lx, 1.0 - (y - wb) / (wt - wb))).rgb * shutter_color;
				rough = 0.6;
				flat_n = 1.0;
			} else if (has_window && abs(x) < ww * 0.5 + 0.12 && y < wb + 0.02 && y > wb - 1.6) {
				// rain streaks under the sill
				col *= 1.0 - 0.12 * (1.0 - (wb - y) / 1.6) * (1.0 - abs(x) / (ww * 0.5 + 0.12));
			} else if (y > floor_h - 0.14 || y < 0.06) {
				col *= 0.9;  // the ledge line between floors
			}
		}
	} else {
		col *= 0.8;  // the roof
	}
	vec3 nm = vec3(nxy * (1.0 - flat_n), 1.0);
	nm.z = sqrt(max(0.0, 1.0 - dot(nm.xy, nm.xy)));
	vec3 nw = normalize(wtan * nm.x + wbit * nm.y + wnor * nm.z);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = metal;
	AO = mix(arm.r, 1.0, flat_n);
	AO_LIGHT_AFFECT = 0.2;
	EMISSION = emit;
}
