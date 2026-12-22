// The painted facade shared by building.gdshader (instanced boxes) and
// shell.gdshader (the real cities' baked buildings). From where a point is
// on a wall (u metres along it, v metres up, on a wall `len` long of a
// building `height` high) it finds the bay and the floor, and paints that
// cell with a piece modelled and baked in Blender (tools/blender/
// facade_kit.py): a window in its stone surround with its shutters open,
// half open or closed, a shop front, a roller shutter, a street door, the
// cornice under the roof. A hash of the building, wall, bay and floor
// chooses which (facades.gd uses the same hash, Facades.chance, so the
// balconies it builds close up agree with this paint), whether a curtain is
// drawn and whether the light is on at night. The baked depth shifts what
// is seen with the angle of view (parallax), so openings look sunk in the
// wall and mouldings stand out, with no geometry at all.
uniform sampler2D wall_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
// the Blender-baked pieces: colour (a = wall), normal xy + nook shadow + depth, and what is what
uniform sampler2D kit_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D kit_detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D kit_mask : filter_linear_mipmap, repeat_disable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D signs_lit : source_color, filter_linear_mipmap;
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
uniform float top_kind = 0.0;    // the cornice: 0 dentils, 1 brackets and balusters, 2 plain coping, 3 shed

// The atlas: tiles 1/4 wide; rows start at ROW_Y and are ROW_H high (of the whole picture).
const float ROW_Y[4] = float[](0.0, 0.25, 0.5, 0.875);
const float ROW_H[4] = float[](0.25, 0.25, 0.375, 0.125);
const float KIT_FRONT = 0.25;  // the depth map runs from 25 cm in front of the wall
const float KIT_DEPTH = 0.75;  // to 50 cm behind it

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

// Where in the atlas the point p (metres from the tile's bottom-left) of the
// tile (column, row), `size` metres across, is.
vec2 kit_uv(float column, int row, vec2 p, vec2 size) {
	vec2 t = clamp(p / size, vec2(0.003), vec2(0.997));
	return vec2((column + t.x) * 0.25, ROW_Y[row] + (1.0 - t.y) * ROW_H[row]);
}

// `par`: how far (metres along u and v) what lies 1 m behind the wall's face
// appears shifted from where we look (0, 0 for no parallax).
void facade(float u, float v, float len, float height, uint b, uint face, bool roof, vec2 roof_xz, vec3 tintc, vec3 shutter_color, float gh, bool shop, vec2 par,
		out vec3 col, out float rough, out float spec, out float metal, out vec3 emit, out float flat_n, out vec2 nxy, out float ao) {
	// the wall: plaster, a little dirtier low down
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
	flat_n = 0.0;
	if (roof) {
		// the roof: bare concrete, or tiles
		col = mix(wall * 0.72, vec3(0.5, 0.2, 0.13) * (0.8 + 0.2 * sin(roof_xz.x * 9.0) + 0.1 * blot), roof_tiles);
		rough = 0.95;
		return;
	}
	wall *= mix(0.8, 1.0, smoothstep(0.0, 1.2, v));  // splashes near the pavement
	col = wall;
	float nb = max(1.0, floor(len / bay + 0.5));
	float bw = len / nb;
	int bi = int(floor(u / bw));
	float x = u - (float(bi) + 0.5) * bw;   // from the middle of the bay
	float tx = x + bay * 0.5;               // in a tile centred on the bay
	// --- which piece of the kit, and where in it
	float column = -1.0;
	int row = 0;
	vec2 p = vec2(tx, v);
	vec2 size = vec2(bay, floor_h);
	int fi = -1;
	float y = v;
	bool window = false;
	bool sign_here = false;
	float state = 1.0;
	float flip = 1.0;
	if (v > height - 0.4) {
		// the cornice under the roof line and the parapet above it
		column = top_kind;
		row = 3;
		p = vec2(mod(u, bay), v - (height - 0.4));
		size = vec2(bay, 1.3);
	} else if (v < gh) {
		row = 2;
		size = vec2(bay, ground_h);
		if (tx > 0.0 && tx < bay) {
			float kind = chance(b, face, bi, -1, 11u);
			column = (!shop || bw < 2.2) ? 3.0 : (kind < 0.18 ? 2.0 : (kind < 0.42 ? 1.0 : 0.0));
			sign_here = column < 1.5;
			if (column < 0.5 && chance(b, face, bi, -1, 15u) < 0.5) {
				// every other shop is the mirror of the first: its door on the other side
				flip = -1.0;
				p.x = bay - p.x;
			}
		}
	} else {
		float above = v - gh;
		fi = int(floor(above / floor_h));
		y = above - float(fi) * floor_h;
		p = vec2(tx, y);
		bool real_floor = float(fi) < floor((height - gh) / floor_h + 0.02);
		if (real_floor && tx > 0.0 && tx < bay) {
			if (small > 0.5) {
				if (chance(b, face, bi, fi, 9u) < 0.45) {
					column = 3.0;
					row = 1;
				}
			} else if (modern > 0.5) {
				if (bw > 2.3) {
					column = 3.0;
				}
			} else if (bw >= win_w + 0.5) {
				state = chance(b, face, bi, fi, 1u);  // < .38 open, < .58 half, else closed
				column = shutters < 0.5 ? 0.0 : (state < 0.38 ? 0.0 : (state < 0.58 ? 1.0 : 2.0));
				row = arch > 0.5 ? 1 : 0;
				window = true;
			}
		}
	}
	if (column < 0.0) {
		// a plain stretch of wall, with the line of the floor above
		if (fi >= 0 && (y > floor_h - 0.14 || y < 0.04)) {
			col *= 0.92;
		}
		return;
	}
	// --- the piece, seen with its depth
	vec2 scale = vec2(0.25, ROW_H[row]) / size;
	vec2 gx = dFdx(vec2(u, v)) * scale;
	vec2 gy = dFdy(vec2(u, v)) * scale;
	vec2 shift = par * step(0.001, recess) * vec2(flip, 1.0);
	float len2 = dot(shift, shift);
	if (len2 > 2.25) {
		shift *= 1.5 / sqrt(len2);
	}
	float d0 = textureGrad(kit_detail, kit_uv(column, row, p, size), gx, gy).a * KIT_DEPTH - KIT_FRONT;
	float d1 = textureGrad(kit_detail, kit_uv(column, row, p + shift * d0 * 0.6, size), gx, gy).a * KIT_DEPTH - KIT_FRONT;
	vec2 q = p + shift * mix(d0, d1, 0.6);
	vec2 kuv = kit_uv(column, row, q, size);
	vec4 alb = textureGrad(kit_albedo, kuv, gx, gy);
	vec4 det = textureGrad(kit_detail, kuv, gx, gy);
	vec4 msk = textureGrad(kit_mask, kuv, gx, gy);
	// colours: the wall's own plaster where it is wall (stone trim a little lighter, the plinth darker),
	// the style's joinery and shutter colours, the baked colour for the rest
	vec3 kit = mix(alb.rgb, alb.rgb * frame_color.rgb * 1.08, msk.a);
	kit = mix(kit, alb.rgb * shutter_color * 1.16, msk.r);
	col = mix(kit, wall * alb.rgb * 1.11, alb.a);
	rough = mix(mix(0.55, 0.62, msk.r), arm.g, alb.a);
	ao = det.b * mix(1.0, arm.r, alb.a);
	nxy = (det.rg * 2.0 - 1.0) * vec2(flip, 1.0) * 1.15 + nxy * alb.a * 0.7;
	float qx = (q.x - bay * 0.5) * flip;
	if (msk.g > 0.5 && row == 2 && column < 0.5) {
		// a shop's window: its goods behind the glass, each shop's in its own
		// colours; lit from inside at night (tools/bake_lamps.py puts the
		// same shops' light on the pavement), but for the few that are shut
		float goods = chance(b, face, bi, -1, 16u);
		vec3 inside = goods < 0.34 ? alb.rgb : mix(alb.rgb, goods < 0.67 ? alb.gbr : alb.brg, 0.75);
		float open = chance(b, face, bi, -1, 14u);
		col = inside * mix(1.0, 0.3, night);
		rough = 0.08;
		spec = 0.6;
		nxy = vec2(0.0);
		emit = (inside * 1.5 + 0.1) * vec3(1.0, 0.88, 0.7) * night * (open < 0.15 ? 0.0 : 0.55 + 0.45 * open) * night_glow;
	} else if (msk.g > 0.5) {
		// glass: dark, reflecting the sky; a curtain in some, a light on in some at night
		float curtain = chance(b, face, bi, fi, 3u);
		bool behind = window && curtain < 0.5 && qx < -win_w * 0.5 + win_w * (0.3 + curtain);
		col = behind ? vec3(0.42, 0.38, 0.32) * (0.85 + 0.15 * sin(qx * 40.0)) : alb.rgb;
		rough = behind ? 0.35 : 0.07;
		spec = behind ? 0.5 : 0.65;
		nxy = vec2(0.0);
		if (chance(b, face, bi, fi, 2u) < 0.4) {
			emit = (behind ? vec3(1.0, 0.68, 0.4) * 1.25 : vec3(1.0, 0.76, 0.48) * 0.8) * night * 1.4 * night_glow * det.b;
		}
	} else if (msk.b > 0.5) {
		// inside a shop, behind its window: dim by day, lit at night; each shop's goods in its own colours
		float goods = chance(b, face, bi, -1, 16u);
		alb.rgb = goods < 0.34 ? alb.rgb : mix(alb.rgb, goods < 0.67 ? alb.gbr : alb.brg, 0.75);
		col = alb.rgb * 0.22;
		rough = 0.08;
		spec = 0.6;
		nxy = vec2(0.0);
		emit = (alb.rgb * 1.9 + 0.1) * vec3(1.0, 0.86, 0.66) * night * (0.6 + 0.4 * chance(b, face, bi, -1, 14u)) * night_glow;
	} else if (sign_here && abs(qx) < 1.25 && q.y > ground_h - 1.05 && q.y < ground_h - 0.3) {
		// the shop's sign on its fascia
		float si = floor(chance(b, face, bi, -1, 12u) * 16.0);
		vec2 cell = vec2(mod(si, 4.0), floor(si / 4.0));
		vec2 suv = (cell + vec2(qx / 2.5 + 0.5, 1.0 - (q.y - (ground_h - 1.05)) / 0.75)) / 4.0;
		col = textureGrad(signs, suv, dFdx(vec2(u, v)) / vec2(10.0, 3.0), dFdy(vec2(u, v)) / vec2(10.0, 3.0)).rgb;
		emit = texture(signs_lit, suv).rgb * night * 2.2;
		rough = 0.45;
	} else if (window && alb.a > 0.5 && y < sill && abs(x) < win_w * 0.5 + 0.15) {
		// rain streaks under the sill
		col *= 1.0 - 0.1 * smoothstep(sill - 1.3, sill, y);
	}
}
