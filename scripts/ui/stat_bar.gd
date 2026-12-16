class_name StatBar
extends Control
## Resource bar with a delayed "chip" trail that shows recent loss.

@export var fill_color := Color(0.62, 0.1, 0.08)
@export var trail_color := Color(0.85, 0.65, 0.3)
@export var px_per_point := 0.55
@export var max_width := 760.0
@export var fixed_width := 0.0
var maximum := 100.0
var value := 100.0
var trail := 100.0
var _trail_wait := 0.0


func set_values(v: float, m: float) -> void:
	if v < value:
		_trail_wait = 0.6
	else:
		trail = maxf(trail, v)
	value = v
	maximum = maxf(m, 1.0)
	var w := fixed_width if fixed_width > 0.0 else minf(maximum * px_per_point, max_width)
	custom_minimum_size = Vector2(w, custom_minimum_size.y if custom_minimum_size.y > 0.0 else 14.0)
	size.x = w
	queue_redraw()


func _process(delta: float) -> void:
	if trail > value:
		_trail_wait -= delta
		if _trail_wait <= 0.0:
			trail = move_toward(trail, value, maximum * 0.6 * delta)
			queue_redraw()
	elif trail < value:
		trail = value


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.02, 0.02, 0.02, 0.75))
	var inner := r.grow(-2)
	var tw := inner.size.x * clampf(trail / maximum, 0, 1)
	var fw := inner.size.x * clampf(value / maximum, 0, 1)
	draw_rect(Rect2(inner.position, Vector2(tw, inner.size.y)), trail_color)
	draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y)), fill_color)
	draw_rect(Rect2(inner.position, Vector2(fw, inner.size.y * 0.35)), Color(1, 1, 1, 0.08))
	draw_rect(r, Color(0.55, 0.47, 0.35, 0.9), false, 1.0)
