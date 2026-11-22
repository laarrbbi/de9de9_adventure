# Keeps a monument's few real lights: off by day, on after dark. It follows
# the sky through a material the sky already drives (Kit.glow), so the sky
# need not know about it.
class_name NightLights
extends Node3D

var lights := []  # [light, its energy at full night]
var _probe: StandardMaterial3D
var _shown := -1.0


func _ready() -> void:
	_probe = Kit.glow(Color.WHITE, 1.0)


func _process(_delta: float) -> void:
	var d := _probe.emission_energy_multiplier
	if absf(d - _shown) < 0.01:
		return
	_shown = d
	for l in lights:
		var light: Light3D = l[0]
		light.light_energy = (l[1] as float) * d
		light.visible = d > 0.02
