class_name HealthComponent
extends Node
## Tracks health. Death fires exactly once until revive().

signal changed(current: float, maximum: float)
signal damaged(amount: float)
signal died

@export var max_health: float = 100.0
var current: float = 100.0
var is_dead: bool = false


func _ready() -> void:
	current = max_health


func setup(maximum: float, fill: bool = true) -> void:
	max_health = maxf(maximum, 1.0)
	if fill:
		current = max_health
	else:
		current = minf(current, max_health)
	changed.emit(current, max_health)


func apply_damage(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var dealt := minf(amount, current)
	current -= dealt
	damaged.emit(dealt)
	changed.emit(current, max_health)
	if current <= 0.0:
		current = 0.0
		is_dead = true
		died.emit()
	return dealt


func heal(amount: float) -> void:
	if is_dead:
		return
	current = minf(current + amount, max_health)
	changed.emit(current, max_health)


func revive(ratio: float = 1.0) -> void:
	is_dead = false
	current = max_health * clampf(ratio, 0.01, 1.0)
	changed.emit(current, max_health)


func ratio() -> float:
	return current / max_health
