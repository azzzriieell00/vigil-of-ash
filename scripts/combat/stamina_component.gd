class_name StaminaComponent
extends Node
## Souls-style stamina: any action may start while stamina > 0 (it can dip to 0),
## regen pauses briefly after spending and is slower while guarding.

signal changed(current: float, maximum: float)
signal exhausted

@export var max_stamina: float = 100.0
@export var regen_per_sec: float = 48.0
@export var regen_delay: float = 0.65
@export var guard_regen_mult: float = 0.35
var current: float = 100.0
var guarding: bool = false
var _delay_left: float = 0.0


func _ready() -> void:
	current = max_stamina


func setup(maximum: float) -> void:
	max_stamina = maximum
	current = maximum
	changed.emit(current, max_stamina)


func can_act() -> bool:
	return current > 0.0


func spend(cost: float) -> bool:
	if current <= 0.0:
		return false
	current = maxf(current - cost, 0.0)
	_delay_left = regen_delay
	changed.emit(current, max_stamina)
	if current <= 0.0:
		exhausted.emit()
	return true


## Continuous drain (sprinting). Returns false once empty.
func drain(per_sec: float, delta: float) -> bool:
	if current <= 0.0:
		return false
	current = maxf(current - per_sec * delta, 0.0)
	_delay_left = regen_delay * 0.5
	changed.emit(current, max_stamina)
	return current > 0.0


func tick(delta: float) -> void:
	if _delay_left > 0.0:
		_delay_left -= delta
		return
	if current < max_stamina:
		var rate := regen_per_sec * (guard_regen_mult if guarding else 1.0)
		current = minf(current + rate * delta, max_stamina)
		changed.emit(current, max_stamina)


func restore(amount: float) -> void:
	current = clampf(current + amount, 0.0, max_stamina)
	changed.emit(current, max_stamina)


func refill() -> void:
	current = max_stamina
	changed.emit(current, max_stamina)
