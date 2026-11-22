// Coloured lights that come on at night (strings of bulbs, the lights
// wrapped round the seafront's palm trunks): each copy glows in its own
// colour (the MultiMesh's instance colour).
shader_type spatial;

global uniform float night;
uniform float strength = 3.0;

void fragment() {
	ALBEDO = COLOR.rgb * 0.3;
	ROUGHNESS = 0.5;
	EMISSION = COLOR.rgb * night * strength;
}
