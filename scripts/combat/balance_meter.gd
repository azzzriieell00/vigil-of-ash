class_name BalanceMeter
extends Node
## Generic fill/deplete meter used for poise (hits until stagger) and posture
## (pressure until guard break). `breaks_when_full` selects which.

signal broken
signal changed(value: float, maximum: float)

@export var maximum: float = 40.0
@export var recover_delay: float = 2.5
@export var recover_per_sec: float = 30.0
## false: poise -- starts full, damage depletes it, break at 0.
## true: posture -- starts empty, pressure fills it, break when full.
@export var breaks_when_full: bool = false
var value: float = 0.0
var _since_hit: float = 999.0


func _ready() -> void:
	reset()


func setup(max_value: float, fill_mode: bool) -> void:
	maximum = max_value
	breaks_when_full = fill_mode
	reset()


func reset() -> void:
	value = 0.0 if breaks_when_full else maximum
	changed.emit(value, maximum)


## Returns true when this hit broke the meter.
func apply(amount: float) -> bool:
	if maximum <= 0.0 or amount <= 0.0:
		return false
	_since_hit = 0.0
	if breaks_when_full:
		value = minf(value + amount, maximum)
	else:
		value = maxf(value - amount, 0.0)
	changed.emit(value, maximum)
	var is_broken := value >= maximum if breaks_when_full else value <= 0.0
	if is_broken:
		broken.emit()
		reset()
		return true
	return false


func tick(delta: float, recover_mult: float = 1.0) -> void:
	_since_hit += delta
	if _since_hit < recover_delay:
		return
	var target := 0.0 if breaks_when_full else maximum
	value = move_toward(value, target, recover_per_sec * recover_mult * delta)
	changed.emit(value, maximum)


func fill_ratio() -> float:
	return value / maximum if maximum > 0.0 else 0.0
