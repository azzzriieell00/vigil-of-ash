class_name StatusComponent
extends Node
## Status build-up. Currently implements Burning ("Emberblight"):
## buildup decays over time; when it fills, the target burns for a fixed duration.

signal buildup_changed(status: StringName, value: float, maximum: float)
signal proc_started(status: StringName)
signal proc_ended(status: StringName)

const BURN := &"burn"

@export var burn_threshold: float = 100.0
@export var burn_decay: float = 9.0
@export var burn_duration: float = 5.0
@export var burn_dps: float = 14.0
var burn_buildup: float = 0.0
var burn_time_left: float = 0.0
var resistance: float = 0.0
## Damage callback: func(amount: float)
var damage_callback: Callable


func add_buildup(status: StringName, amount: float) -> bool:
	if status != BURN or amount <= 0.0 or burn_time_left > 0.0:
		return false
	burn_buildup += amount * (1.0 - clampf(resistance, 0.0, 0.9))
	if burn_buildup >= burn_threshold:
		burn_buildup = 0.0
		burn_time_left = burn_duration
		proc_started.emit(BURN)
		buildup_changed.emit(BURN, burn_threshold, burn_threshold)
		return true
	buildup_changed.emit(BURN, burn_buildup, burn_threshold)
	return false


func is_burning() -> bool:
	return burn_time_left > 0.0


func tick(delta: float) -> void:
	if burn_time_left > 0.0:
		var step := minf(delta, burn_time_left)  # never burn longer than the remaining time
		burn_time_left -= step
		if damage_callback.is_valid():
			damage_callback.call(burn_dps * step)
		if burn_time_left < 0.0001:
			burn_time_left = 0.0
		if burn_time_left <= 0.0:
			burn_time_left = 0.0
			proc_ended.emit(BURN)
			buildup_changed.emit(BURN, 0.0, burn_threshold)
	elif burn_buildup > 0.0:
		burn_buildup = maxf(burn_buildup - burn_decay * delta, 0.0)
		buildup_changed.emit(BURN, burn_buildup, burn_threshold)


func clear() -> void:
	burn_buildup = 0.0
	burn_time_left = 0.0
	buildup_changed.emit(BURN, 0.0, burn_threshold)
