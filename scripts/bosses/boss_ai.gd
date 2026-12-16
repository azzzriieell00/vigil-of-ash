class_name BossAI
extends EnemyAI
## Boss decision-making: no perception gating once the fight starts. Chooses
## attacks by range, phase and weight (with anti-repetition), closes distance,
## circles between attacks, and gives the player recovery windows after combos.

var active := false


func think(delta: float) -> void:
	state_time += delta
	if not active:
		enemy.desire_move(Vector3.ZERO, 0)
		return
	var p := _player()
	if p == null or (p.has_method("is_dead") and p.is_dead()):
		enemy.desire_move(Vector3.ZERO, 0)
		return
	if state == S.RECOVER:
		_recover(delta)
		return
	var boss := enemy as Boss
	var d := player_dist()
	var tp := target_position()
	enemy.face_point(tp, delta)
	var to := tp - enemy.global_position
	to.y = 0
	if d > 7.0:
		enemy.desire_move(to, enemy.data.run_speed if d > 12.0 else enemy.data.walk_speed * 1.4)
	elif d < 3.0:
		enemy.desire_move(-to, enemy.data.walk_speed * 0.8)
	else:
		_strafe_switch -= delta
		if _strafe_switch <= 0.0:
			_strafe_switch = _rng.randf_range(2.0, 3.5)
			_strafe_dir = -_strafe_dir
		enemy.desire_move(to.normalized().cross(Vector3.UP) * _strafe_dir, enemy.data.walk_speed * 0.7)
	_decide_timer -= delta
	if _decide_timer <= 0.0:
		var a := choose_attack(d, boss.phase)
		if a:
			_last_attack = a.id
			enemy.start_attack(a)
			_go(S.ENGAGE)
		_decide_timer = _rng.randf_range(0.5, 1.1) if boss.phase == 1 else _rng.randf_range(0.3, 0.8)


func on_attack_finished(_a: AttackData) -> void:
	var boss := enemy as Boss
	_recover_len = _rng.randf_range(0.6, 1.1) if boss.phase == 1 else _rng.randf_range(0.35, 0.8)
	_go(S.RECOVER)


func on_damaged(_info: DamageInfo) -> void:
	pass


func should_chain(next: AttackData) -> bool:
	return player_dist() <= next.range_max + 2.0


func _on_noise(_pos: Vector3, _radius: float, _source: Node) -> void:
	pass
