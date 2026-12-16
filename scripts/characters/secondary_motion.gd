class_name SecondaryMotion
extends Node3D
## Spring-damper "bone" for cloth and dangling parts (cloaks, tabards, straps, chains).
## Reads the motion of its anchor in the character's local space and swings opposite to
## acceleration: forward running sweeps the cloak back, stopping throws it forward, falling
## lifts it, strafing swings it sideways. Chain several for a multi-segment cloak; each
## child segment lags its parent. Rigid armour never uses this -- only soft attachments.

@export var stiffness := 38.0
@export var damping := 7.5
@export var drag := 0.16          ## rad per (m/s) of forward speed
@export var lateral := 0.12
@export var lift := 0.06          ## rad per (m/s) of downward speed
@export var max_angle := 1.35
@export var rest := Vector3.ZERO  ## rest rotation (radians)

var model: Node3D
var _last_pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _ang := Vector2.ZERO          ## x = pitch, y = roll
var _ang_vel := Vector2.ZERO
var _initialized := false


func _ready() -> void:
	rotation = rest


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not is_inside_tree():
		return
	var p := global_position
	if not _initialized:
		_last_pos = p
		_initialized = true
		return
	var v := (p - _last_pos) / delta
	_last_pos = p
	_vel = _vel.lerp(v, clampf(delta * 12.0, 0.0, 1.0))
	var basis_ref := model.global_basis if model else global_basis
	var local := basis_ref.inverse() * _vel
	var forward_speed := -local.z
	var target := Vector2(
		clampf(-forward_speed * drag + minf(_vel.y, 0.0) * lift, -max_angle, max_angle * 0.4),
		clampf(local.x * lateral, -max_angle * 0.6, max_angle * 0.6))
	var acc := (target - _ang) * stiffness - _ang_vel * damping
	_ang_vel += acc * delta
	_ang += _ang_vel * delta
	_ang.x = clampf(_ang.x, -max_angle, max_angle * 0.5)
	_ang.y = clampf(_ang.y, -max_angle * 0.7, max_angle * 0.7)
	rotation = rest + Vector3(_ang.x, 0.0, _ang.y)


func current_angle() -> Vector2:
	return _ang
