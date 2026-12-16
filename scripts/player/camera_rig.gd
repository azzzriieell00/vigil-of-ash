class_name CameraRig
extends Node3D
## Third-person orbit camera with spring-arm collision, lock-on targeting,
## target switching, trauma-based shake and a cinematic override.

signal target_changed(target: Node3D)

@export var distance := 3.7
@export var height := 1.55
@export var follow_sharpness := 14.0
@export var lock_range := 18.0
@export var lock_break_range := 26.0

var player: Node3D
var camera: Camera3D
var spring: SpringArm3D
var yaw_node: Node3D
var pitch_node: Node3D
var lock_target: Node3D
var yaw := 0.0
var pitch := deg_to_rad(-12.0)
var cinematic := false
var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _t := 0.0
var _los_lost_time := 0.0
var _switch_cooldown := 0.0
var _mouse_switch_accum := 0.0


func setup(p: Node3D) -> void:
	player = p
	top_level = true
	name = "CameraRig"
	yaw_node = Node3D.new()
	add_child(yaw_node)
	pitch_node = Node3D.new()
	yaw_node.add_child(pitch_node)
	spring = SpringArm3D.new()
	spring.spring_length = distance
	spring.margin = 0.2
	spring.collision_mask = Layers.WORLD
	var sphere := SphereShape3D.new()
	sphere.radius = 0.22
	spring.shape = sphere
	spring.position = Vector3(0.35, 0, 0)
	spring.add_excluded_object(p.get_rid())
	pitch_node.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.08
	camera.far = 400.0
	camera.current = true
	spring.add_child(camera)
	_noise.frequency = 2.5
	EventBus.camera_shake.connect(add_trauma)
	EventBus.cinematic_mode.connect(_on_cinematic)
	global_position = p.global_position + Vector3.UP * height


func _on_cinematic(on: bool) -> void:
	cinematic = on


func snap_behind(model_yaw: float) -> void:
	yaw = model_yaw
	pitch = deg_to_rad(-12.0)
	global_position = player.global_position + Vector3.UP * height
	_apply_rotation()


func add_trauma(amount: float) -> void:
	if not Settings.values.get("camera_shake", true):
		return
	_trauma = minf(_trauma + amount, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if cinematic or get_tree().paused:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = Settings.values.get("mouse_sensitivity", 0.25) * 0.01
		var inv := -1.0 if Settings.values.get("invert_y", false) else 1.0
		if lock_target:
			_mouse_switch_accum += event.relative.x
			if absf(_mouse_switch_accum) > 120.0 and _switch_cooldown <= 0.0:
				switch_target(signf(_mouse_switch_accum))
				_mouse_switch_accum = 0.0
		else:
			yaw -= event.relative.x * sens
			pitch = clampf(pitch - event.relative.y * sens * inv, deg_to_rad(-70), deg_to_rad(45))


func _process(delta: float) -> void:
	if player == null or cinematic:
		return
	_t += delta
	_switch_cooldown -= delta
	_mouse_switch_accum = move_toward(_mouse_switch_accum, 0.0, 400.0 * delta)
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	var csens: float = Settings.values.get("controller_sensitivity", 3.0)
	if lock_target:
		if absf(look.x) > 0.8 and _switch_cooldown <= 0.0:
			switch_target(signf(look.x))
		_update_lock(delta)
	else:
		var inv := -1.0 if Settings.values.get("invert_y", false) else 1.0
		yaw -= look.x * csens * delta
		pitch = clampf(pitch - look.y * csens * delta * inv, deg_to_rad(-70), deg_to_rad(45))
	var target_pos := player.global_position + Vector3.UP * height
	global_position = global_position.lerp(target_pos, 1.0 - exp(-follow_sharpness * delta))
	_apply_rotation()
	_apply_shake(delta)


func _apply_rotation() -> void:
	yaw_node.rotation.y = yaw
	pitch_node.rotation.x = pitch


func _apply_shake(delta: float) -> void:
	_trauma = maxf(_trauma - delta * 1.6, 0.0)
	var s := _trauma * _trauma
	camera.h_offset = _noise.get_noise_2d(_t * 60.0, 0.0) * 0.25 * s
	camera.v_offset = _noise.get_noise_2d(0.0, _t * 60.0) * 0.25 * s
	camera.rotation.z = _noise.get_noise_2d(_t * 40.0, 99.0) * 0.05 * s


func _update_lock(delta: float) -> void:
	if not _target_valid(lock_target):
		set_lock(null)
		return
	var tp := _lock_point(lock_target)
	var to := tp - global_position
	if to.length() > lock_break_range:
		set_lock(null)
		return
	if not _has_los(global_position, tp):
		_los_lost_time += delta
		if _los_lost_time > 2.0:
			set_lock(null)
			return
	else:
		_los_lost_time = 0.0
	var desired_yaw := atan2(-to.x, -to.z)
	yaw = lerp_angle(yaw, desired_yaw, 1.0 - exp(-8.0 * delta))
	var flat := Vector2(to.x, to.z).length()
	var desired_pitch := clampf(atan2(to.y - 0.6, flat) - 0.12, deg_to_rad(-45), deg_to_rad(20))
	pitch = lerpf(pitch, desired_pitch, 1.0 - exp(-5.0 * delta))


func toggle_lock() -> void:
	if lock_target:
		set_lock(null)
	else:
		var t := find_best_target()
		if t:
			set_lock(t)
		else:
			# no target: recentre behind the character, like most action games
			if player.has_method("model_yaw"):
				yaw = player.model_yaw()


func set_lock(t: Node3D) -> void:
	lock_target = t
	_los_lost_time = 0.0
	target_changed.emit(t)
	EventBus.lock_on_changed.emit(t)


func find_best_target(exclude: Node3D = null, side: float = 0.0) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var cam_fwd := -camera.global_basis.z
	var cam_right := camera.global_basis.x
	for n in get_tree().get_nodes_in_group(&"lockable"):
		var node := n as Node3D
		if node == exclude or not _target_valid(node):
			continue
		var tp := _lock_point(node)
		var to := tp - player.global_position
		var d := to.length()
		if d > lock_range:
			continue
		var dir := (tp - camera.global_position).normalized()
		var ang := acos(clampf(dir.dot(cam_fwd), -1.0, 1.0))
		if side == 0.0 and ang > deg_to_rad(70):
			continue
		if side != 0.0 and signf(dir.dot(cam_right)) != side:
			continue
		if not _has_los(camera.global_position, tp):
			continue
		var score := ang * 6.0 + d * 0.15 if side == 0.0 else absf(dir.dot(cam_right)) + d * 0.05
		if score < best_score:
			best_score = score
			best = node
	return best


func switch_target(side: float) -> void:
	_switch_cooldown = 0.35
	var t := find_best_target(lock_target, side)
	if t:
		set_lock(t)


func _target_valid(t: Node3D) -> bool:
	return t != null and is_instance_valid(t) and t.is_inside_tree() and t.is_in_group(&"lockable") \
		and not (t.has_method("is_dead") and t.is_dead())


func _lock_point(t: Node3D) -> Vector3:
	if t.has_method("lock_point"):
		return t.lock_point()
	return t.global_position + Vector3.UP * 1.3


func _has_los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Flattened camera basis for camera-relative movement.
func move_basis() -> Basis:
	return Basis(Vector3.UP, yaw)
