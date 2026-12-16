class_name FlickerLight
extends OmniLight3D
## Fire-light flicker from layered sines (cheap, deterministic, no per-frame alloc).

@export var base_energy := 1.5
@export var amount := 0.18
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_phase = fmod(global_position.x * 1.7 + global_position.z * 0.9, TAU)
	omni_attenuation = 1.6
	light_energy = base_energy


func _process(delta: float) -> void:
	_t += delta
	var f := sin(_t * 7.3 + _phase) * 0.5 + sin(_t * 17.1 + _phase * 2.0) * 0.3 + sin(_t * 31.0) * 0.2
	light_energy = base_energy * (1.0 + f * amount)
