// The painted facade shared by building.gdshader (instanced boxes) and
// shell.gdshader (the real cities' baked buildings): from where a point is
// on a wall (u metres along it, v metres up, on a wall `len` long of a
// building `height` high), which bay and floor it is in and, from a hash of
// the building, wall, bay and floor, whether that window's shutters are
// open, half or closed, whether a curtain is drawn and whether its light is
// on at night. The ground floor (gh metres high, 0 for none) has shops
// (signs in French and Arabic), roller shutters and doors when `shop`.
// facades.gd uses the same hash (Facades.chance), so the close-up geometry
// agrees with this paint on every window.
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

uniform float roof_tiles = 0.0;  // 1: red tiled roofs (Béjaïa)
uniform float recess = 0.0;      // metres the windows sit back, drawn by parallax (0: real geometry does it)
uniform float night_glow = 1.0;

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

// `par`: how far (metres along u and v) what lies 1 m behind the wall's face
// appears shifted from where we look; windows and shop fronts are drawn that
// far back, so openings have depth without any geometry (0, 0 for none).
void facade(float u, float v, float len, float height, uint b, uint face, bool roof, vec2 roof_xz, vec3 tintc, vec3 shutter_color, float gh, bool shop, vec2 par,
		out vec3 col, out float rough, out float spec, out float metal, out vec3 emit, out float flat_n, out vec2 nxy, out float ao) {
	// the wall: plaster, a little dirtier low down and under each floor's ledge
	vec2 wuv = roof ? roof_xz / wall_tile : vec2(u, -v) / wall_tile;
	vec3 wall = texture(wall_albedo, wuv).rgb * tintc;
	float blot = texture(wall_albedo, wuv * 0.09 + vec2(0.3, 0.7) + float(b) * 0.137).g;
	wall *= 0.92 + 0.16 * blot;
	vec3 arm = texture(wall_arm, wuv).rgb;
	nxy = texture(wall_normal, wuv).xy * 2.0 - 1.0;
	rough = arm.g;
	ao = arm.r;
	spec = 0.5;
	metal = 0.0;
	emit = vec3(0.0);
	col = wall;
	flat_n = 0.0;  // 1: ignore the plaster's normal map (glass, signs)

	if (!roof) {
		col *= mix(0.8, 1.0, smoothstep(0.0, 1.2, v));  // splashes near the pavement
		float nb = max(1.0, floor(len / bay + 0.5));
		float bw = len / nb;
		int bi = int(floor(u / bw));
		float x = u - (float(bi) + 0.5) * bw;
		if (v < gh) {
			// --- the ground floor: shops, doors, roller shutters ---
			float kind = chance(b, face, bi, -1, 11u);
			float ow = bw - 0.6;
			if (shop && bw > 1.8 && abs(x) < ow * 0.5 && v < gh - 0.3) {
				flat_n = 1.0;
				// the sign is on the wall; the door, shutter or window sit 30 cm back
				float xs = x + par.x * 0.3;
				float vs = v + par.y * 0.3;
				if (v > gh - 1.05) {
					// the shop's sign
					float si = floor(chance(b, face, bi, -1, 12u) * 16.0);
					vec2 cell = vec2(mod(si, 4.0), floor(si / 4.0));
					vec2 suv = (cell + vec2(x / ow + 0.5, 1.0 - (v - (gh - 1.05)) / 0.75)) / 4.0;
					col = texture(signs, suv).rgb;
					emit = texture(signs_lit, suv).rgb * night * 2.2;
					rough = 0.45;
				} else if (abs(xs) > ow * 0.5 || vs > gh - 1.05 || vs < 0.0) {
					// the side or top of the opening
					col = wall * (vs > gh - 1.05 ? 0.45 : 0.62);
				} else if (kind < 0.18) {
					// a building's door
					vec2 duv = vec2((xs / ow) + 0.5, 1.0 - vs / (gh - 1.05));
					col = texture(door_tex, duv).rgb;
					rough = 0.6;
				} else if (kind < 0.42) {
					// pulled-down roller shutter
					float slat = fract(vs * 9.0);
					col = vec3(0.42, 0.43, 0.42) * (0.75 + 0.3 * smoothstep(0.1, 0.5, slat) - 0.25 * smoothstep(0.85, 1.0, slat));
					rough = 0.55;
					metal = 0.3;
				} else {
					// shop window: shelves and goods in the dark behind glass, lit at night
					float row = floor(vs * 1.6);
					float shelf = step(0.86, fract(vs * 1.6)) * step(abs(xs), ow * 0.44);
					float cell = floor(xs * 3.0 + row * 1.7);
					float h1 = fract(sin(cell * 12.9898 + row * 78.233 + float(b)) * 43758.5453);
					float h2 = fract(sin(cell * 39.346 + row * 11.135 + float(b)) * 24634.6345);
					float goods = step(0.35, fract(vs * 1.6)) * step(0.3, h1) * step(abs(xs), ow * 0.44);
					vec3 tone = mix(vec3(0.26, 0.23, 0.2), vec3(0.45 * h2, 0.32 + 0.1 * h1, 0.22 + 0.2 * (1.0 - h2)), 0.45);
					vec3 inside = mix(vec3(0.035, 0.035, 0.04), vec3(0.2, 0.18, 0.15), shelf);
					inside = mix(inside, tone * (0.5 + 0.3 * h1), goods * 0.75);
					col = inside;
					rough = 0.07;
					spec = 0.55;
					emit = (vec3(1.0, 0.8, 0.55) * 0.05 + inside * 0.75) * night * (0.5 + 0.5 * chance(b, face, bi, -1, 14u)) * night_glow;
					if (abs(abs(xs) - ow * 0.5) < 0.05 || vs < 0.45) {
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
			float top_floor = floor((height - gh) / floor_h + 0.02);
			bool real_floor = float(fi) < top_floor;
			float ww = modern > 0.5 ? bw - 0.5 : win_w;
			float wb = modern > 0.5 ? 0.9 : sill;
			float wt = modern > 0.5 ? floor_h - 0.35 : win_top;
			bool has_window = real_floor && bw >= ww + 0.5;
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
				// what shows through the opening is `recess` behind the wall's face
				float xg = x + par.x * recess;
				float yg = y + par.y * recess;
				float top_g = arch > 0.5 ? wt - ww * 0.5 + sqrt(max(0.0, ww * ww * 0.25 - xg * xg)) : wt;
				bool shut = shutters > 0.5 && (state >= 0.58 || (state >= 0.38 && xg < 0.0));
				float fw = 0.055;
				bool frame = abs(xg) > ww * 0.5 - fw || yg < wb + fw || yg > top_g - fw || abs(xg) < fw * 0.5 || abs(yg - (wb + (wt - wb) * 0.74)) < fw * 0.5;
				if (abs(xg) > ww * 0.5 || yg < wb || yg > top_g) {
					// the side, top or sill of the opening
					col = wall * (yg > top_g ? 0.5 : (yg < wb ? 0.96 : 0.66));
				} else if (shut) {
					float lx = (xg < 0.0 ? xg + ww * 0.5 : xg) / (ww * 0.5);
					vec3 sh = texture(shutter_tex, vec2(lx, 1.0 - (yg - wb) / (wt - wb))).rgb;
					col = sh * shutter_color;
					rough = 0.6;
				} else if (frame) {
					col = frame_color.rgb;
					rough = 0.5;
				} else {
					// glass: dark, reflecting the sky; a curtain in some
					float curtain = chance(b, face, bi, fi, 3u);
					float c_edge = curtain < 0.5 ? -ww * 0.5 + ww * (0.3 + curtain) : ww * 0.5;
					bool behind = xg < c_edge && curtain < 0.5;
					col = behind ? vec3(0.42, 0.38, 0.32) * (0.85 + 0.15 * sin(xg * 40.0)) : vec3(0.03, 0.035, 0.045);
					rough = behind ? 0.35 : 0.08;
					spec = behind ? 0.5 : 0.6;
					if (chance(b, face, bi, fi, 2u) < 0.4) {
						emit = (behind ? vec3(1.0, 0.68, 0.4) * 1.1 : vec3(1.0, 0.76, 0.48) * 0.55) * night * 1.4 * night_glow;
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
		// the roof: bare concrete, or tiles
		col = mix(wall * 0.72, vec3(0.5, 0.2, 0.13) * (0.8 + 0.2 * sin(roof_xz.x * 9.0) + 0.1 * blot), roof_tiles);
		rough = 0.95;
	}
}
