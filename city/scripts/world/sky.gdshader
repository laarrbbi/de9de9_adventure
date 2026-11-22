// The sky: two photographed skies (Poly Haven), faded one into the next as
// the hours pass, each turned so the glow of its sun sits where the game's
// sun is. The photos have their suns taken out; the sun (or the moon at
// night) is drawn here, only on screen: the light it gives comes from the
// DirectionalLight, so it is not counted twice in the reflections.
shader_type sky;

uniform sampler2D sky_a : source_color, filter_linear, repeat_enable;
uniform sampler2D sky_b : source_color, filter_linear, repeat_enable;
uniform float energy_a = 1.0;
uniform float energy_b = 1.0;
uniform float blend = 0.0;
uniform float turn_a = 0.0;  // radians added around the horizon
uniform float turn_b = 0.0;
uniform float disk_size = 0.0125;  // the sun's radius, in radians
uniform float disk_energy = 30.0;
uniform vec3 ground : source_color = vec3(0.2);

vec3 pano(sampler2D t, vec3 d, float turn) {
	float phi = atan(d.x, -d.z) + turn;
	vec2 uv = vec2(phi / TAU + 0.5, 0.5 - asin(clamp(d.y, -1.0, 1.0)) / PI);
	return texture(t, uv).rgb;
}

void sky() {
	vec3 d = EYEDIR;
	// below the horizon the photos have no ground: keep the horizon's light
	// and fade it to the colour of the land far away
	vec3 above = normalize(vec3(d.x, max(d.y, 0.003), d.z));
	vec3 c = mix(pano(sky_a, above, turn_a) * energy_a, pano(sky_b, above, turn_b) * energy_b, blend);
	c = mix(c, ground, smoothstep(0.0, -0.2, d.y));
	if (!AT_CUBEMAP_PASS) {
		// what the eye sees of the sky is graded like a photo: bright clouds
		// and haze held back so the blue keeps its colour (the light and
		// reflections still come from the full sky)
		float peak = max(c.r, max(c.g, c.b));
		c *= 1.0 / (1.0 + peak * 0.16);
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = max(vec3(0.0), mix(vec3(luma), c, 1.25));
	}
	if (!AT_CUBEMAP_PASS && LIGHT0_ENABLED) {
		float a = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
		float disk = 1.0 - smoothstep(disk_size * 0.75, disk_size, a);
		float halo = exp(-a * 40.0) * 0.15;
		c += LIGHT0_COLOR * LIGHT0_ENERGY * (disk * disk_energy + halo) * step(-0.01, d.y);
	}
	COLOR = c;
}
