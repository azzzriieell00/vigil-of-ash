class_name EnemyAI
extends Node
## Perception-driven state machine for regular enemies.
##
## IDLE -> PATROL -> (sees player) ALERT -> CHASE -> ENGAGE <-> RECOVER
##   ENGAGE: spacing/strafing, attack selection by range + weight, reactive block/dodge,
##           low-health RETREAT, attack tokens shared with other enemies.
## Noise -> INVESTIGATE;  lost sight -> SEARCH -> RETURN (heal + reset at post);
## leash distance exceeded -> RETURN.

enum S { IDLE, PATROL, INVESTIGATE, ALERT, CHASE, ENGAGE, RECOVER, RETREAT, SEARCH, RETURN, DORMANT }

var enemy: Enemy
var state: S = S.IDLE
var state_time := 0.0
var player: Node3D
var last_known := Vector3.INF
var noise_point := Vector3.INF
var _sense_timer := 0.0
var _decide_timer := 0.0
var _strafe_dir := 1.0
var _strafe_switch := 2.0
var _recover_len := 0.5
var _sees := false
var _unseen_time := 0.0
var _patrol_idx := 0
var _retreated := false
var _last_attack: StringName = &""
var _reacted_to := -1
var _rng := RandomNumberGenerator.new()
## Debug/test visibility
var transitions: Array[String] = []


func setup(e: Enemy) -> void:
	enemy = e
	_rng.seed = hash(String(e.spawn_id) + str(e.home.origin))
	EventBus.noise_emitted.connect(_on_noise)
	if e.data.ambush:
		state = S.DORMANT


func reset() -> void:
	_go(S.DORMANT if enemy.data.ambush else S.IDLE)
	last_known = Vector3.INF
	noise_point = Vector3.INF
	_retreated = false
	AICoordinator.release(enemy)


func _go(s: S) -> void:
	if s == state:
		return
	transitions.append("%s->%s" % [S.keys()[state], S.keys()[s]])
	if transitions.size() > 40:
		transitions.pop_front()
	state = s
	state_time = 0.0


func _player() -> Node3D:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as Node3D
	return player


func target_position() -> Vector3:
	var p := _player()
	return p.global_position if p else Vector3.INF


func player_dist() -> float:
	var p := _player()
	return enemy.global_position.distance_to(p.global_position) if p else INF


# ------------------------------------------------------------------ perception
func can_see_player() -> bool:
	var p := _player()
	if p == null or (p.has_method("is_dead") and p.is_dead()):
		return false
	var s := enemy.data.model_scale
	var eye := enemy.global_position + Vector3.UP * 1.6 * s
	var tgt := p.global_position + Vector3.UP * 1.2
	var to := tgt - eye
	var d := to.length()
	if d > enemy.data.sight_range:
		return false
	var flat := Vector3(to.x, 0, to.z).normalized()
	var angle := rad_to_deg(acos(clampf(enemy.forward().dot(flat), -1.0, 1.0)))
	# close-range awareness ignores the vision cone (you can hear armour clank)
	if d > 2.5 and angle > enemy.data.sight_half_angle:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, tgt, Layers.WORLD)
	return enemy.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _on_noise(pos: Vector3, radius: float, source: Node) -> void:
	if enemy == null or enemy.health.is_dead or source == enemy:
		return
	if state in [S.CHASE, S.ENGAGE, S.RECOVER, S.ALERT, S.RETREAT]:
		return
	if state == S.DORMANT:
		if enemy.global_position.distance_to(pos) <= minf(radius, enemy.data.ambush_wake_range):
			_go(S.ALERT)
		return
	if enemy.global_position.distance_to(pos) <= radius * enemy.data.hearing_mult:
		noise_point = pos
		_go(S.INVESTIGATE)


# ------------------------------------------------------------------ main
func think(delta: float) -> void:
	state_time += delta
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = 0.2
		_sees = can_see_player()
		if _sees:
			last_known = _player().global_position
			_unseen_time = 0.0
	if not _sees:
		_unseen_time += delta
	var p := _player()
	if p and p.has_method("is_dead") and p.is_dead() and state in [S.CHASE, S.ENGAGE, S.RECOVER, S.ALERT]:
		_go(S.RETURN)
	match state:
		S.DORMANT: _dormant(delta)
		S.IDLE: _idle(delta)
		S.PATROL: _patrol(delta)
		S.INVESTIGATE: _investigate(delta)
		S.ALERT: _alert(delta)
		S.CHASE: _chase(delta)
		S.ENGAGE: _engage(delta)
		S.RECOVER: _recover(delta)
		S.RETREAT: _retreat(delta)
		S.SEARCH: _search(delta)
		S.RETURN: _return(delta)


func _detect_check() -> bool:
	if _sees:
		_go(S.ALERT)
		return true
	return false


## Lies curled among the graves; no vision cone. Wakes when the player comes close (with line
## of sight), makes noise nearby, or strikes it.
func _dormant(_delta: float) -> void:
	enemy.desire_move(Vector3.ZERO, 0)
	if enemy.rig.current_state() != &"dormant" and enemy.rig.states.has(&"dormant"):
		enemy.rig.play(&"dormant")
	var p := _player()
	if p and _sees_raw() and player_dist() <= enemy.data.ambush_wake_range:
		_go(S.ALERT)


func _sees_raw() -> bool:
	var p := _player()
	if p == null or (p.has_method("is_dead") and p.is_dead()):
		return false
	var q := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP * 0.8, p.global_position + Vector3.UP * 1.2, Layers.WORLD)
	return enemy.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _idle(_delta: float) -> void:
	enemy.desire_move(Vector3.ZERO, 0)
	if _detect_check():
		return
	if not enemy.patrol_points.is_empty() and state_time > 2.5:
		_go(S.PATROL)


func _patrol(delta: float) -> void:
	if _detect_check():
		return
	var pt := enemy.patrol_points[_patrol_idx % enemy.patrol_points.size()]
	enemy.face_point(enemy.global_position + Vector3(enemy.velocity.x, 0, enemy.velocity.z), delta)
	if enemy.move_to(pt, enemy.data.walk_speed):
		_patrol_idx += 1
		_go(S.IDLE)


func _investigate(delta: float) -> void:
	if _detect_check():
		return
	if noise_point == Vector3.INF:
		_go(S.RETURN)
		return
	if enemy.move_to(noise_point, enemy.data.walk_speed * 1.4):
		enemy.model.rotation.y += delta * 1.2  # look around
		if state_time > 5.0:
			noise_point = Vector3.INF
			_go(S.RETURN)
	else:
		enemy.face_point(noise_point, delta)
		if state_time > 12.0:
			_go(S.RETURN)


func _alert(delta: float) -> void:
	enemy.desire_move(Vector3.ZERO, 0)
	enemy.face_point(target_position(), delta, 10.0)
	if state_time == delta or state_time < delta * 1.5:
		AudioManager.play_3d(enemy.data.vocal_alert, enemy.global_position + Vector3.UP * 1.2, 0.0)
		EventBus.noise_emitted.emit(enemy.global_position, 10.0, enemy)  # rally nearby allies
		GameState.record_sighting(enemy.data.id)
		if enemy.rig.states.has(&"howl") and enemy.data.ambush:
			enemy.rig.play(&"howl", true)
	if state_time > 0.45 and enemy.rig.current_state() == &"howl" and state_time < 1.2:
		return
	if state_time > 0.45:
		_go(S.CHASE)


func _leashed() -> bool:
	return enemy.global_position.distance_to(enemy.home.origin) > enemy.data.leash_range


func _chase(delta: float) -> void:
	if enemy.rig.current_state() in [&"dormant", &"howl"]:
		enemy.rig.play(&"loco")
	if _leashed():
		_go(S.RETURN)
		return
	if _unseen_time > 4.0:
		_go(S.SEARCH)
		return
	var goal := target_position() if _sees else last_known
	enemy.face_point(goal, delta)
	enemy.move_to(goal, enemy.data.run_speed)
	if _sees and player_dist() <= enemy.data.preferred_range + 1.0:
		_go(S.ENGAGE)
		_decide_timer = _rng.randf_range(0.2, 0.6)


func _engage(delta: float) -> void:
	if _leashed():
		_go(S.RETURN)
		return
	if _unseen_time > 3.0:
		_go(S.SEARCH)
		return
	var d := player_dist()
	var tp := target_position()
	enemy.face_point(tp, delta)
	if d > enemy.data.preferred_range + 3.5:
		_go(S.CHASE)
		return
	if not _retreated and enemy.health.ratio() < enemy.data.retreat_health_ratio:
		_retreated = true
		_go(S.RETREAT)
		return
	if _try_react():
		return
	# spacing: approach, back off, or circle
	var to := tp - enemy.global_position
	to.y = 0
	var side := to.normalized().cross(Vector3.UP) * _strafe_dir
	_strafe_switch -= delta
	if _strafe_switch <= 0.0:
		_strafe_switch = _rng.randf_range(1.5, 3.0)
		_strafe_dir = -_strafe_dir
	if d > enemy.data.preferred_range + 0.6:
		enemy.desire_move(to.normalized() + side * 0.3, enemy.data.walk_speed * 1.3)
	elif d < 1.3:
		enemy.desire_move(-to.normalized(), enemy.data.walk_speed)
	else:
		enemy.desire_move(side, enemy.data.walk_speed * 0.8)
	_decide_timer -= delta
	if _decide_timer <= 0.0:
		_decide_timer = lerpf(1.0, 0.35, enemy.data.aggression) + _rng.randf_range(0.0, 0.3)
		var a := choose_attack(d)
		if a and _sees and AICoordinator.request(enemy):
			_last_attack = a.id
			enemy.start_attack(a)


## Reactive defence: if the player is winding up an attack at us, maybe block or step back.
func _try_react() -> bool:
	var p := _player()
	if p == null or not ("state" in p) or p.state != Player.State.ATTACK or p.current_attack == null:
		return false
	if _reacted_to == p.attack_serial or player_dist() > 3.2:
		return false
	if p.state_time > p.current_attack.startup * 0.7:
		return false
	_reacted_to = p.attack_serial
	var roll := _rng.randf()
	if roll < enemy.data.dodge_chance:
		enemy.start_dodge(enemy.global_position - p.global_position)
		return true
	if roll < enemy.data.dodge_chance + enemy.data.block_chance:
		enemy.start_block(p.current_attack.startup + p.current_attack.active + 0.15)
		return true
	return false


func choose_attack(dist: float, phase: int = 1) -> AttackData:
	var total := 0.0
	var pool: Array = []
	for a in enemy.all_attacks():
		if a.ai_weight <= 0.0 or a.phase_min > phase:
			continue
		if dist < a.range_min or dist > a.range_max:
			continue
		var w := a.ai_weight * (0.35 if a.id == _last_attack else 1.0)
		pool.append([a, w])
		total += w
	if pool.is_empty():
		return null
	var r := _rng.randf() * total
	for entry in pool:
		r -= entry[1]
		if r <= 0.0:
			return entry[0]
	return pool[-1][0]


func should_chain(next: AttackData) -> bool:
	var d := player_dist()
	return d <= next.range_max + 1.0


func on_attack_finished(_a: AttackData) -> void:
	AICoordinator.release(enemy)
	_recover_len = lerpf(0.9, 0.25, enemy.data.aggression) + _rng.randf_range(0.0, 0.3)
	_go(S.RECOVER)


func on_damaged(_info: DamageInfo) -> void:
	if state in [S.IDLE, S.PATROL, S.INVESTIGATE, S.SEARCH, S.RETURN, S.DORMANT]:
		last_known = target_position()
		_go(S.ALERT)


func _recover(delta: float) -> void:
	enemy.desire_move(Vector3.ZERO, 0)
	enemy.face_point(target_position(), delta, 3.0)
	if state_time >= _recover_len:
		_go(S.ENGAGE)


func _retreat(delta: float) -> void:
	var to := target_position() - enemy.global_position
	to.y = 0
	enemy.face_point(target_position(), delta)
	enemy.desire_move(-to.normalized(), enemy.data.walk_speed * 1.2)
	if enemy.body_state == Enemy.Body.FREE and state_time > 0.3:
		enemy.start_block(0.8)
	if state_time > 3.0:
		_go(S.ENGAGE)


func _search(delta: float) -> void:
	if _detect_check():
		return
	if last_known == Vector3.INF or enemy.move_to(last_known, enemy.data.walk_speed * 1.3):
		enemy.model.rotation.y += delta * 1.5
		if state_time > 4.0:
			_go(S.RETURN)
	elif state_time > 10.0:
		_go(S.RETURN)


func _return(delta: float) -> void:
	if not _leashed() and _sees and state_time > 1.0:
		_go(S.ALERT)
		return
	enemy.face_point(enemy.global_position + Vector3(enemy.velocity.x, 0, enemy.velocity.z), delta)
	if enemy.move_to(enemy.home.origin, enemy.data.walk_speed * 1.5):
		enemy.health.heal(enemy.data.max_health)
		enemy.model.rotation.y = enemy.home.basis.get_euler().y
		_retreated = false
		_go(S.DORMANT if enemy.data.ambush else S.IDLE)
