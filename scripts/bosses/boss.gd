class_name Boss
extends Enemy
## Boss body: two phases with an invulnerable, telegraphed transition, a
## phase-2 moveset, speed-up and ember visuals, and a staged death.

signal phase_changed(phase: int)
signal defeated

var boss_data: BossData
var phase := 1
var transitioning := false
var _fire_fx: GPUParticles3D


func _make_ai() -> void:
	boss_data = data as BossData
	ai = BossAI.new()
	ai.name = "BossAI"
	add_child(ai)
	ai.setup(self)
	health.changed.connect(_on_health_changed)
	remove_from_group(&"lockable")  # lockable once the encounter starts


func all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = []
	out.append_array(data.attacks)
	out.append_array((data as BossData).phase2_attacks)
	return out


func allows_backstab() -> bool:
	return false


func start_encounter() -> void:
	add_to_group(&"lockable")
	GameState.record_sighting(data.id)
	(ai as BossAI).active = true
	EventBus.boss_encounter_started.emit(self, data.display_name)
	EventBus.boss_health_changed.emit(health.current, health.max_health)


func _on_health_changed(cur: float, maximum: float) -> void:
	EventBus.boss_health_changed.emit(cur, maximum)
	if phase == 1 and not health.is_dead and cur / maximum <= boss_data.phase2_threshold:
		_begin_phase_two()


func _begin_phase_two() -> void:
	phase = 2
	transitioning = true
	_set_body(Body.BUSY)
	rig.set_time_scale(1.0)
	rig.play(&"roar", true)
	AudioManager.play_3d(&"boss_roar", global_position + Vector3.UP * 3.0, 6.0)
	EventBus.subtitle.emit(data.display_name.get_slice(",", 0), boss_data.phase2_line, 4.0)
	EventBus.camera_shake.emit(0.4)
	await get_tree().create_timer(1.15, false).timeout
	if health.is_dead or not is_inside_tree():
		return
	# telegraphed push-back: low ring, jumpable/rollable, light damage
	var push := AttackData.new()
	push.id = &"b_phase_push"
	push.damage_mult = 0.35
	push.poise_damage = 50
	push.knockback = 8.0
	AreaHazard.spawn_ring(get_parent(), self, push, global_position, 6.5, 0.2)
	VFX.shockwave(get_parent(), global_position, 6.5, true)
	AudioManager.play_3d(&"bell_toll", global_position + Vector3.UP * 4.0, 6.0, 0.0)
	EventBus.camera_shake.emit(0.7)
	speed_mult = boss_data.phase2_speed_mult
	rig.set_ember_glow(9.0)
	_ignite_weapon()
	phase_changed.emit(2)
	EventBus.boss_phase_changed.emit(2)
	AudioManager.play_music(&"boss_phase2", 1.5)
	await get_tree().create_timer(1.3, false).timeout
	transitioning = false
	if not health.is_dead:
		_set_body(Body.FREE)
		rig.play(&"loco")


func _ignite_weapon() -> void:
	if rig.weapon_model == null or _fire_fx:
		return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.2
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3(0, 3.0, 0)
	pm.color_ramp = VFX._ramp(Color(1, 0.7, 0.3, 1), Color(0.6, 0.1, 0.02, 0))
	_fire_fx = VFX.make_particles(60, 0.6, VFX._billboard(Color(1, 0.5, 0.15), 5.0), 0.12, pm, false)
	_fire_fx.local_coords = false
	rig.weapon_model.add_child(_fire_fx)
	_fire_fx.position = Vector3(0, 0, -1.55)
	_fire_fx.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.5, 0.2)
	l.light_energy = 2.0
	l.omni_range = 5.0
	rig.weapon_model.add_child(l)
	l.position = Vector3(0, 0, -1.55)


func receive_hit(info: DamageInfo) -> DamageInfo.Outcome:
	if transitioning:
		return DamageInfo.Outcome.IGNORED
	return super.receive_hit(info)


func _on_died() -> void:
	_set_body(Body.DEAD)
	rig.set_time_scale(1.0)
	rig.play(&"death", true)
	collision_layer = 0
	remove_from_group(&"lockable")
	hurtbox.set_deferred("monitorable", false)
	AudioManager.play_3d(&"boss_roar", global_position + Vector3.UP * 3.0, 0.0)
	AudioManager.play_music(&"", 3.0)
	EventBus.subtitle.emit(data.display_name.get_slice(",", 0), boss_data.death_line, 4.0)
	EventBus.hit_stop.emit(0.6)
	GameState.add_embers(data.embers_reward)
	if boss_data.reward_item != &"":
		GameState.inventory.add(boss_data.reward_item, 1)
	GameState.set_flag(boss_data.defeated_flag)
	GameState.record_kill(data.id)
	EventBus.enemy_killed.emit(self, data.embers_reward)
	died.emit(self)
	defeated.emit()
	EventBus.boss_defeated.emit(data.id)
	await get_tree().create_timer(2.0, false).timeout
	if not is_inside_tree():
		return
	AudioManager.play_3d(&"bell_toll", global_position + Vector3.UP * 4.0, 4.0, 0.0)
	VFX.death_ash(get_parent(), global_position, data.model_scale)
	var t := create_tween()
	t.tween_method(rig.set_fade, 0.0, 1.0, 2.5)
	await t.finished
	if is_inside_tree():
		visible = false
		process_mode = Node.PROCESS_MODE_DISABLED


func reset_to_home() -> void:
	super.reset_to_home()
	phase = 1
	transitioning = false
	speed_mult = 1.0
	rig.set_ember_glow(3.0)
	if _fire_fx:
		for c in rig.weapon_model.get_children():
			if c is GPUParticles3D or c is OmniLight3D:
				c.queue_free()
		_fire_fx = null
	(ai as BossAI).active = false
	remove_from_group(&"lockable")
