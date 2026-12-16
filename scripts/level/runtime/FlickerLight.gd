class_name FlickerLight
extends OmniLight3D
# Sodium lamp: a slow, low-amplitude flicker around base_energy.

var base_energy: float = 3.2
var phase: float = 0.0
var flicker: bool = true
var _t: float = 0.0

func _process(delta: float) -> void:
	if not flicker:
		return
	_t += delta
	light_energy = base_energy * (0.95 + 0.035 * sin(_t * 1.3 + phase) + 0.02 * sin(_t * 3.7 + phase * 2.1))
