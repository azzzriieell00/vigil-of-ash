class_name Enemy
extends CharacterBody3D
## Enemy body: movement, attack execution, defence, damage resolution and death.
## Decisions are made by an EnemyAI child (see enemy_ai.gd); this class only
## carries them out, so the same body serves regular enemies and bosses.

signal died(enemy: Enemy)

enum Body { FREE, ATTACK, BLOCK, DODGE, HIT, STAGGER, BROKEN, CRITICAL, DEAD, BUSY }

const GRAVITY := 24.0
const BROKEN_TIME := 2.4
const BROKEN_TIME_PARRY := 1.7

var data: EnemyData
var body_state: Body = Body.FREE
var state_time := 0.0
var rig: KnightRig
var model: Node3D
var health: HealthComponent
var poise: BalanceMeter
var posture: BalanceMeter
var status: StatusComponent
var hitbox: Hitbox
var hurtbox: Hurtbox
var nav: NavigationAgent3D
var ai: EnemyAI
var home: Transform3D
var patrol_points: Array[Vector3] = []
var spawn_id: StringName = &""
var speed_mult := 1.0
var current_attack: AttackData
var _effect_fired := false
var _chained := false
var _desired_velocity := Vector3.ZERO
var _knockback := Vector3.ZERO
var _block_time := 0.0
var _dodge_dir := Vector3.ZERO
var _stagger_len := 0.45
var _broken_len := BROKEN_TIME
var _attack_lookup: Dictionary = {}
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var arena_center := Vector3.INF
var arena_radius := 0.0


func setup(enemy_data: EnemyData, xform: Transform3D, patrol: Array[Vector3] = [], id: StringName = &"") -> void:
	data = enemy_data
	home = xform
	patrol_points = patrol
	spawn_id = id


func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"lockable")
	global_transform = home
	collision_layer = Layers.ENEMY_BODY
	collision_mask = Layers.WORLD | Layers.PLAYER_BODY | Layers.ENEMY_BODY
	floor_snap_length = 0.4
	var s := data.model_scale
	var quad := data.body_shape == &"quadruped"
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38 * s if s < 1.5 else 0.38 * s * 0.75
	cap.height = 1.8 * s
	if quad:  # long horizontal body; the physics capsule stays upright and short for stable stepping
		cap.radius = 0.42 * s
		cap.height = 1.0 * s
	col.shape = cap
	col.position = Vector3(0, cap.height * 0.5, 0)
	add_child(col)
	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	model.rotation.y = home.basis.get_euler().y
	rotation = Vector3.ZERO
	rig = CreatureRig.new() if quad else KnightRig.new()
	model.add_child(rig)
	rig.build(data.rig_style, data.weapon.mesh_style if data.weapon else &"")
	rig.scale = Vector3.ONE * s
	var attacks := all_attacks()
	for a in attacks:
		_attack_lookup[a.id] = a
	rig.setup_animations(attacks)

	health = HealthComponent.new()
	add_child(health)
	health.setup(data.max_health)
	health.died.connect(_on_died)
	poise = BalanceMeter.new()
	add_child(poise)
	poise.setup(data.max_poise, false)
	posture = BalanceMeter.new()
	add_child(posture)
	posture.setup(data.max_posture, true)
	posture.recover_delay = 2.0
	posture.recover_per_sec = data.max_posture * 0.12
	status = StatusComponent.new()
	add_child(status)
	status.damage_callback = func(a: float): health.apply_damage(a)

	hurtbox = Hurtbox.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.42 * s if s < 1.5 else 0.42 * s * 0.8
	hcap.height = 1.8 * s
	if quad:
		hcap.radius = 0.4 * s
		hcap.height = 2.2 * s
		hurtbox.setup(self, Layers.Team.ENEMY, hcap, Vector3(0, 0.8 * s, -0.1))
		(hurtbox.get_child(0) as CollisionShape3D).rotation_degrees.x = 90.0
		model.add_child(hurtbox)  # horizontal body turns with the model
	else:
		hurtbox.setup(self, Layers.Team.ENEMY, hcap, Vector3(0, 0.9 * s, 0))
		add_child(hurtbox)

	hitbox = Hitbox.new()
	hitbox.name = "WeaponHitbox"
	hitbox.setup(self, Layers.Team.ENEMY)
	var blade := data.weapon.blade_length if data.weapon else 0.9
	var hcap2 := CapsuleShape3D.new()
	hcap2.radius = (data.weapon.hitbox_radius if data.weapon else 0.12) + 0.04
	hcap2.height = blade + 0.1
	hitbox.add_shape(hcap2, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90)), Vector3(0, 0, -0.12 - blade * 0.5)))
	rig.grip.add_child(hitbox)

	nav = NavigationAgent3D.new()
	nav.path_desired_distance = 0.6
	nav.target_desired_distance = 0.8
	nav.agent_height_offset = 0.0
	nav.radius = 0.45 * s
	add_child(nav)
	_make_ai()


func _make_ai() -> void:
	ai = EnemyAI.new()
	ai.name = "AI"
	add_child(ai)
	ai.setup(self)


func all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = []
	out.append_array(data.attacks)
	return out


func attack_by_id(id: StringName) -> AttackData:
	return _attack_lookup.get(id)


# ------------------------------------------------------------------ loop
func _physics_process(delta: float) -> void:
	state_time += delta * (speed_mult if body_state == Body.ATTACK else 1.0)
	if body_state != Body.DEAD:
		poise.tick(delta)
		posture.tick(delta, 0.35 if body_state == Body.BLOCK else 1.0)
		status.tick(delta)
	match body_state:
		Body.FREE: _free(delta)
		Body.ATTACK: _attack(delta)
		Body.BLOCK: _block(delta)
		Body.DODGE: _dodge(delta)
		Body.HIT: _timed(delta, _stagger_len)
		Body.STAGGER: _timed(delta, _stagger_len)
		Body.BROKEN: _timed(delta, _broken_len)
		Body.CRITICAL: _timed(delta, 1.7)
		Body.DEAD, Body.BUSY: _slow(delta)
	if ai and body_state in [Body.FREE, Body.BLOCK] and not health.is_dead:
		ai.think(delta)
	if body_state != Body.ATTACK or current_attack == null or current_attack.spawn_effect != &"leap_shockwave":
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()


func _set_body(s: Body) -> void:
	body_state = s
	state_time = 0.0
	if s != Body.ATTACK:
		hitbox.deactivate()
		VFX.trail_off(rig)
		if current_attack:
			AICoordinator.release(self)
		current_attack = null


func _free(delta: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(_desired_velocity, 18.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	var local := model.global_basis.inverse() * hv
	var run := data.run_speed
	var by := -local.z / run
	if hv.length() > data.walk_speed * 1.3:
		by = clampf(hv.length() / run, 0.0, 1.0)
	rig.set_locomotion(Vector2(clampf(local.x / data.walk_speed, -1, 1) * 0.6, clampf(by, -0.6, 1.0)))


func _slow(delta: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, 30.0 * delta)
	velocity.x = hv.x
	velocity.z = hv.z


func _timed(delta: float, duration: float) -> void:
	if _knockback.length() > 0.05:
		velocity.x = _knockback.x
		velocity.z = _knockback.z
		_knockback = _knockback.move_toward(Vector3.ZERO, 12.0 * delta)
	else:
		_slow(delta)
	if state_time >= duration:
		if body_state == Body.CRITICAL and health.is_dead:
			return
		_set_body(Body.FREE)
		rig.play(&"loco")


# ------------------------------------------------------------------ AI-facing actions
func desire_move(dir: Vector3, speed: float) -> void:
	dir.y = 0
	_desired_velocity = dir.normalized() * speed * speed_mult if dir.length() > 0.01 else Vector3.ZERO


func move_to(point: Vector3, speed: float) -> bool:
	nav.target_position = point
	var next := nav.get_next_path_position()
	var dir := next - global_position
	dir.y = 0
	if dir.length() < 0.1 or nav.is_navigation_finished():
		dir = point - global_position
		dir.y = 0
	if dir.length() < 0.5:
		desire_move(Vector3.ZERO, 0)
		return true
	desire_move(dir, speed)
	return false


func face_point(p: Vector3, delta: float, rate: float = -1.0) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() < 0.05:
		return
	var r := data.turn_speed if rate < 0.0 else rate
	var target_yaw := atan2(-to.x, -to.z)
	model.rotation.y = rotate_toward(model.rotation.y, target_yaw, r * delta * speed_mult)


func forward() -> Vector3:
	return -model.global_basis.z


func can_act() -> bool:
	return body_state == Body.FREE and not health.is_dead


func is_attacking() -> bool:
	return body_state == Body.ATTACK


func start_attack(a: AttackData) -> bool:
	if a == null or body_state not in [Body.FREE, Body.BLOCK, Body.ATTACK]:
		return false
	_set_body(Body.ATTACK)
	current_attack = a
	_effect_fired = false
	_chained = false
	rig.set_time_scale(speed_mult)
	rig.play(a.anim_name(), true)
	if a.spawn_effect == &"leap_shockwave":
		_leap_from = global_position
		_leap_to = _leap_from
	AudioManager.play_3d(data.vocal_attack, global_position + Vector3.UP * 1.2 * data.model_scale, -6.0)
	return true


func start_block(duration: float) -> void:
	if body_state not in [Body.FREE, Body.BLOCK]:
		return
	_set_body(Body.BLOCK)
	_block_time = duration
	rig.set_guard(1.0)


func start_dodge(dir: Vector3) -> void:
	if body_state != Body.FREE:
		return
	_dodge_dir = dir.normalized()
	_set_body(Body.DODGE)
	rig.play(&"backstep", true)


func _block(delta: float) -> void:
	_free(delta)
	if state_time >= _block_time:
		rig.set_guard(0.0)
		_set_body(Body.FREE)


func _dodge(delta: float) -> void:
	var sp := 5.5 if state_time < 0.28 else 0.0
	velocity.x = _dodge_dir.x * sp
	velocity.z = _dodge_dir.z * sp
	if state_time >= 0.5:
		_set_body(Body.FREE)
		rig.play(&"loco")


func _attack(delta: float) -> void:
	var a := current_attack
	var t := state_time
	var target := ai.target_position() if ai else Vector3.INF
	if t < a.startup and target != Vector3.INF:
		face_point(target, delta, a.tracking)
	if a.spawn_effect == &"leap_shockwave":
		_leap(t, a, target)
	else:
		var lunge := 0.0
		if t < a.startup + a.active:
			lunge = a.lunge_speed * clampf((t - a.startup * 0.6) / maxf(a.startup * 0.4, 0.01), 0.0, 1.0)
		var hv := forward() * lunge * speed_mult
		velocity.x = move_toward(velocity.x, hv.x, 40.0 * delta)
		velocity.z = move_toward(velocity.z, hv.z, 40.0 * delta)
	if a.is_active_at(t):
		if not hitbox.is_active():
			hitbox.activate(a)
			AudioManager.play_3d(a.swing_sound, global_position + Vector3.UP * data.model_scale, 0.0)
			# Only drawn blades leave a trail: a bite (hound_jaws has no mesh) would otherwise trace a
			# phantom blade in the air ahead of the jaw.
			if data.weapon and data.weapon.mesh_style != &"":
				VFX.trail_on(rig, data.weapon.blade_length)
		if not _effect_fired and a.spawn_effect != &"" and t >= a.startup + a.active * 0.5:
			_effect_fired = true
			_spawn_attack_effect(a)
	elif hitbox.is_active():
		hitbox.deactivate()
		VFX.trail_off(rig)
	if not _chained and a.follow_up != &"" and t >= a.cancel_after:
		var next := attack_by_id(a.follow_up)
		if next and ai and ai.should_chain(next):
			_chained = true
			start_attack(next)
			return
	if t >= a.total_time():
		_set_body(Body.FREE)
		rig.set_time_scale(1.0)
		rig.play(&"loco")
		if ai:
			ai.on_attack_finished(a)


func _leap(t: float, a: AttackData, target: Vector3) -> void:
	var lift_start := a.startup * 0.4
	if t < lift_start:
		velocity = Vector3.ZERO
		if target != Vector3.INF:
			var to := target - global_position
			to.y = 0
			var dist := maxf(to.length() - 2.5 * data.model_scale * 0.5, 0.0)
			_leap_to = global_position + to.normalized() * dist
			if arena_center != Vector3.INF:
				var off := _leap_to - arena_center
				off.y = 0
				if off.length() > arena_radius - 2.0:
					_leap_to = arena_center + off.normalized() * (arena_radius - 2.0)
			_leap_to.y = global_position.y
			_leap_from = global_position
		return
	var land := a.startup + a.active * 0.5
	if t <= land:
		var k := clampf((t - lift_start) / (land - lift_start), 0.0, 1.0)
		var p := _leap_from.lerp(_leap_to, k)
		p.y += sin(k * PI) * 4.5
		global_position = p
	else:
		velocity = Vector3.ZERO
		if not is_on_floor():
			velocity.y -= GRAVITY * get_physics_process_delta_time()
			move_and_slide()


func _spawn_attack_effect(a: AttackData) -> void:
	var world := get_parent()
	match a.spawn_effect:
		&"shockwave", &"leap_shockwave":
			var at := global_position + model.global_basis * a.area_offset
			at.y = global_position.y
			if a.spawn_effect == &"leap_shockwave":
				at = global_position
			AreaHazard.spawn_ring(world, self, a, at, a.area_radius, 0.18)
			VFX.shockwave(world, at, a.area_radius, speed_mult > 1.0)
			AudioManager.play_3d(&"boss_slam", at, 4.0)
			EventBus.camera_shake.emit(0.6)
		&"fire_wave":
			var origin := global_position + forward() * 2.5
			for ang in [-22.0, 0.0, 22.0]:
				var dir := forward().rotated(Vector3.UP, deg_to_rad(ang))
				AreaHazard.spawn_wave(world, self, a, origin, dir)
			VFX.shockwave(world, global_position + forward() * 3.5, 2.5, true)
			AudioManager.play_3d(&"fire_whoosh", origin, 4.0)
			AudioManager.play_3d(&"boss_slam", origin, 0.0)
			EventBus.camera_shake.emit(0.5)


# ------------------------------------------------------------------ damage
func build_damage_info(a: AttackData) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = self
	info.attack = a
	var power := data.attack_power
	info.rating = {"physical": power * (1.0 - a.fire_mult), "fire": power * a.fire_mult}
	info.poise_damage = a.poise_damage
	info.posture_damage = a.posture_damage
	info.status_buildup = a.status_buildup
	info.knockback = a.knockback
	return info


## Damage multipliers are applied inside DamageCalculator; enemies keep the
## physical/fire split explicit in their rating so the attack multiplier is
## applied once, uniformly with the player's attacks.
func can_hit(target: Node) -> bool:
	return target.is_in_group(&"player")


func on_hit_result(outcome: DamageInfo.Outcome, _target: Node3D, info: DamageInfo) -> void:
	match outcome:
		DamageInfo.Outcome.PARRIED, DamageInfo.Outcome.PERFECT_PARRIED:
			_on_parried(outcome == DamageInfo.Outcome.PERFECT_PARRIED, info)


## Any successful parry opens a riposte; a perfect parry holds the opening longer.
func _on_parried(perfect: bool, _info: DamageInfo) -> void:
	_enter_broken(BROKEN_TIME if perfect else BROKEN_TIME_PARRY)


func _enter_broken(duration: float = BROKEN_TIME) -> void:
	_broken_len = duration
	_set_body(Body.BROKEN)
	rig.set_time_scale(1.0)
	rig.play(&"stagger", true)
	posture.reset()
	EventBus.camera_shake.emit(0.25)
	AudioManager.play_3d(&"parry", global_position + Vector3.UP * 1.4, 2.0, 0.0)
	VFX.sparks(get_parent(), global_position + Vector3.UP * 1.4 * data.model_scale, Vector3.UP, 1.6)


func receive_hit(info: DamageInfo) -> DamageInfo.Outcome:
	if health.is_dead:
		return DamageInfo.Outcome.IGNORED
	var defense := {"physical": data.defense_physical, "fire": data.defense_physical * 0.6,
		"absorb_physical": data.absorb_physical, "absorb_fire": data.absorb_fire}
	var mult := info.attack.damage_mult if info.attack else 1.0
	var from_behind := info.attacker != null and forward().dot((info.attacker.global_position - global_position).normalized()) < -0.3
	if data.weak_point_back != 1.0 and from_behind:
		mult *= data.weak_point_back  # struck the weak point
		VFX.embers_burst(get_parent(), global_position + Vector3.UP * 1.1 * data.model_scale, 40, 0.3)
	var result := DamageCalculator.compute(info.rating, mult, defense, info.critical)
	var front := _is_in_front(info.attacker)
	if body_state == Body.BLOCK and front and not info.critical:
		var leak := result.total * 0.12
		health.apply_damage(leak)
		var broke := posture.apply(info.posture_damage * 1.6 + 10.0)
		AudioManager.play_3d(&"block", info.hit_position, 0.0)
		VFX.sparks(get_parent(), info.hit_position, -info.direction, 1.0)
		if broke:
			_enter_broken()
		return DamageInfo.Outcome.BLOCKED
	health.apply_damage(result.total)
	EventBus.damage_dealt.emit(self, result.total, info.hit_position, info.critical)
	AudioManager.play_3d(&"hit_flesh", info.hit_position, 0.0)
	AudioManager.play_3d(&"hit_metal", info.hit_position, -6.0)
	VFX.blood(get_parent(), info.hit_position, info.direction)
	rig.flash()
	if info.status_buildup > 0.0:
		status.add_buildup(StatusComponent.BURN, info.status_buildup)
	if health.is_dead:
		return DamageInfo.Outcome.KILLED
	if body_state == Body.CRITICAL:
		return DamageInfo.Outcome.HIT
	if ai:
		ai.on_damaged(info)
	var posture_broke := posture.apply(info.posture_damage)
	if posture_broke:
		_enter_broken()
		return DamageInfo.Outcome.HIT
	var poise_broke := poise.apply(info.poise_damage)
	if poise_broke:
		_stagger(0.45 if info.poise_damage < 40.0 else 0.9, info.direction * info.knockback * 0.6)
	return DamageInfo.Outcome.HIT


func _stagger(duration: float, kb: Vector3) -> void:
	if body_state == Body.BROKEN:
		return
	_stagger_len = duration
	_set_body(Body.STAGGER if duration > 0.6 else Body.HIT)
	rig.set_time_scale(1.0)
	rig.play(&"stagger" if duration > 0.6 else &"hit", true)
	_knockback = kb


func _is_in_front(attacker: Node3D) -> bool:
	if attacker == null:
		return true
	var to := attacker.global_position - global_position
	to.y = 0
	return forward().dot(to.normalized()) > cos(deg_to_rad(75))


## "" | "riposte" | "backstab" -- what kind of critical the player may perform now.
func critical_kind(p: Node3D) -> StringName:
	if health.is_dead:
		return &""
	if body_state == Body.BROKEN:
		var to := p.global_position - global_position
		to.y = 0
		if forward().dot(to.normalized()) > 0.2:
			return &"riposte"
	if allows_backstab() and body_state in [Body.FREE, Body.BLOCK, Body.HIT]:
		var from_target := p.global_position - global_position
		from_target.y = 0
		if from_target.length() < 1.6 and forward().dot(from_target.normalized()) < -0.7:
			return &"backstab"
	return &""


func allows_backstab() -> bool:
	return data.model_scale < 1.5


func begin_critical(_p: Node3D) -> void:
	_set_body(Body.CRITICAL)
	rig.set_time_scale(1.0)
	rig.play(&"stagger", true)
	velocity = Vector3.ZERO


func _on_died() -> void:
	_set_body(Body.DEAD)
	rig.set_time_scale(1.0)
	rig.play(&"death", true)
	collision_layer = 0
	remove_from_group(&"lockable")
	hurtbox.set_deferred("monitorable", false)
	AudioManager.play_3d(data.vocal_death, global_position + Vector3.UP, 0.0)
	GameState.record_kill(data.id)
	GameState.add_embers(data.embers_reward)
	EventBus.enemy_killed.emit(self, data.embers_reward)
	died.emit(self)
	_fade_out()


func _fade_out() -> void:
	await get_tree().create_timer(2.2, false).timeout
	if not is_inside_tree():
		return
	VFX.death_ash(get_parent(), global_position, data.model_scale)
	var t := create_tween()
	t.tween_method(rig.set_fade, 0.0, 1.0, 1.4)
	await t.finished
	if is_inside_tree():
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED


func is_dead() -> bool:
	return health.is_dead


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.3 * data.model_scale


## Full reset to home (leash return / lantern rest).
func reset_to_home() -> void:
	global_transform = Transform3D(Basis.IDENTITY, home.origin)
	model.rotation.y = home.basis.get_euler().y
	health.revive(1.0)
	poise.reset()
	posture.reset()
	status.clear()
	_set_body(Body.FREE)
	rig.play(&"loco")
	if ai:
		ai.reset()
