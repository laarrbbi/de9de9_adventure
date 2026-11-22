// A glass tower's curtain wall, worked out from the UVs the Mason gives a
// wall (metres along it, metres up): panes between thin mullions, a darker
// band at each floor, glass that mirrors the sky (blue by day, orange at
// sunset), and after dark some panes lit from inside. Vertex colours tint
// the glass, so each tower has its own blue.
shader_type spatial;
render_mode specular_schlick_ggx;

uniform float pane = 1.7;
uniform float floor_h = 3.4;
uniform vec3 glass : source_color = vec3(0.13, 0.33, 0.6);
uniform vec3 frame : source_color = vec3(0.82, 0.85, 0.88);
global uniform float night;

varying vec3 wnorm;
varying vec3 tint;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	if (abs(wnorm.y) > 0.5) {
		// roofs and undersides
		ALBEDO = frame * 0.8;
		ROUGHNESS = 0.8;
	} else {
		vec2 st = vec2(UV.x / pane, -UV.y / floor_h);
		vec2 cell = floor(st);
		vec2 f = fract(st);
		vec2 fw = fwidth(st);
		float far = smoothstep(0.25, 0.7, max(fw.x, fw.y));
		float edge = min(f.x, 1.0 - f.x);
		float mull = 1.0 - smoothstep(0.035 - fw.x, 0.035 + fw.x, edge);
		float sill = 1.0 - smoothstep(0.045 - fw.y, 0.045 + fw.y, min(f.y, 1.0 - f.y));
		float line = mix(max(mull, sill), 0.1, far);
		float band = mix(1.0 - smoothstep(0.2 - fw.y, 0.2 + fw.y, f.y), 0.2, far);
		float side = floor(wnorm.x * 2.5) * 3.0 + floor(wnorm.z * 2.5) * 7.0;
		float h1 = hash(cell + vec2(side, 3.0));
		vec3 col = glass * tint * (0.8 + 0.4 * h1) * mix(1.0, 0.55, band);
		ALBEDO = mix(col, frame, line);
		ROUGHNESS = mix(mix(0.07, 0.3, band), 0.6, line);
		METALLIC = mix(0.8, 0.0, line);
		SPECULAR = 0.6;
		float h2 = hash(cell * 1.7 + vec2(side + 11.0, 5.0));
		float lit = step(0.7, h2) * (1.0 - line) * (1.0 - band);
		vec3 lamp = mix(vec3(1.0, 0.8, 0.5), vec3(0.75, 0.88, 1.0), step(0.5, h1));
		EMISSION = lamp * lit * night * mix(1.3, 0.45, far);
	}
}
