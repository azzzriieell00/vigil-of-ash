extends WorldTestCase
## Real hit detection against the animated rigs: attacks, combos, i-frames,
## guarding, parry -> riposte, backstab, healing, kills and rewards.

const PLAYER_POS := Vector3(0, 0.1, -9)


func _duel(distance := 1.6, enemy_yaw := 180.0, data := &"hollow_thrall") -> Enemy:
	place_player(PLAYER_POS, 0)
	var e := spawn_enemy(data, PLAYER_POS + Vector3(0, 0, -distance), enemy_yaw)
	await seconds(0.5)
	return e


func test_light_attack_hits_with_expected_damage() -> void:
	await spawn_world()
	var e := await _duel()
	var hp := e.health.current
	assert_true(player.try_light_attack(), "attack starts")
	var st := player.stamina.current
	assert_lt(st, player.stamina.max_stamina, "attack costs stamina")
	await seconds(0.9)
	var dealt := hp - e.health.current
	assert_gt(dealt, 0.0, "the animated blade connected with the enemy hurtbox")
	assert_almost(dealt, expected_player_damage_to(e, player.weapon.light_combo[0].damage_mult), 0.6, "damage matches the formula")


func test_combo_chain_and_heavy() -> void:
	await spawn_world()
	var e := await _duel()
	player.try_light_attack()
	await seconds(player.weapon.light_combo[0].cancel_after + 0.02)
	player.queue_action(&"attack_light")
	await physics_frames(2)
	assert_eq(player.combo_index, 1, "second swing chained from the buffer")
	assert_eq(player.current_attack.id, &"ls_light_2")
	await seconds(1.2)
	assert_eq(player.state, Player.State.FREE, "combo returns to free state")
	var hp := e.health.current
	player.use_debug_input = true
	player.debug_charge_time = 0.8
	assert_true(player.try_heavy_attack())
	await seconds(0.9)
	assert_eq(player.current_attack.id if player.current_attack else &"", &"ls_charged", "held heavy becomes a charged attack")
	await seconds(1.0)
	player.use_debug_input = false
	assert_gt(hp - e.health.current, expected_player_damage_to(e, 1.5), "charged heavy hits hard")


func test_enemy_attack_hits_player_unless_rolling() -> void:
	await spawn_world()
	var e := await _duel(1.5)
	var hp := player.health.current
	e.start_attack(e.attack_by_id(&"th_slash"))
	await seconds(1.5)
	assert_lt(player.health.current, hp, "enemy swing connects with the player")
	player.health.revive(1.0)
	await seconds(1.0)
	place_player(PLAYER_POS, 0)
	e.global_position = PLAYER_POS + Vector3(0, 0, -1.5)
	await seconds(0.3)
	hp = player.health.current
	var a := e.attack_by_id(&"th_slash")
	e.start_attack(a)
	await seconds(a.startup - 0.12)
	player.use_debug_input = true
	player.debug_move_input = Vector2(1, 0)
	assert_true(player.try_dodge(), "roll starts")
	await seconds(1.2)
	player.use_debug_input = false
	assert_eq(player.health.current, hp, "roll i-frames avoided the swing")


func test_guard_reduces_damage_and_costs_stamina() -> void:
	await spawn_world()
	var e := await _duel(1.5)
	var hp := player.health.current
	e.start_attack(e.attack_by_id(&"th_slash"))
	await seconds(1.4)
	var unguarded := hp - player.health.current
	player.health.revive(1.0)
	player.stamina.refill()
	await seconds(1.5)
	place_player(PLAYER_POS, 0)
	e.global_position = PLAYER_POS + Vector3(0, 0, -1.5)
	await seconds(0.3)
	Input.action_press("block")
	await physics_frames(3)
	assert_true(player.guarding, "guard raised")
	hp = player.health.current
	var st := player.stamina.current
	e.start_attack(e.attack_by_id(&"th_slash"))
	await seconds(1.4)
	Input.action_release("block")
	var guarded := hp - player.health.current
	assert_gt(unguarded, 0.0, "baseline hit landed")
	assert_lt(guarded, unguarded * 0.5, "guard absorbs most damage")
	assert_lt(player.stamina.current, st, "blocking spent stamina")


func test_parry_opens_riposte() -> void:
	await spawn_world()
	var e := await _duel(1.5)
	var a := e.attack_by_id(&"th_slash")
	e.start_attack(a)
	await seconds(a.startup - 0.1)
	player.try_parry()
	await seconds(0.4)
	assert_eq(e.body_state, Enemy.Body.BROKEN, "parry breaks the enemy's guard")
	assert_eq(player.health.current, player.health.max_health, "parried hit dealt no damage")
	await seconds(0.3)
	assert_eq(e.critical_kind(player), &"riposte", "riposte available")
	var hp := e.health.current
	assert_true(player.try_light_attack(), "riposte starts")
	await seconds(0.8)
	var dealt := hp - e.health.current
	assert_almost(dealt, minf(expected_player_damage_to(e, player.weapon.critical.damage_mult, true), hp), 0.6, "riposte deals critical damage")


func test_backstab() -> void:
	await spawn_world()
	place_player(PLAYER_POS, 0)
	var e := spawn_enemy(&"hollow_thrall", PLAYER_POS + Vector3(0, 0, -1.2), 0.0)  # facing away
	await seconds(0.4)
	assert_eq(e.critical_kind(player), &"backstab", "behind an enemy -> backstab")
	var hp := e.health.current
	player.try_light_attack()
	await seconds(0.8)
	assert_gt(hp - e.health.current, expected_player_damage_to(e, 1.0) * 2.0, "backstab is critical")


func test_flask_heals() -> void:
	await spawn_world()
	place_player(PLAYER_POS, 0)
	await seconds(0.3)
	player.health.apply_damage(300)
	var hp := player.health.current
	var charges := GameState.flask_charges
	assert_true(player.try_drink())
	await seconds(1.3)
	assert_eq(GameState.flask_charges, charges - 1, "flask charge used")
	assert_almost(player.health.current, minf(hp + GameState.flask_heal(), player.health.max_health), 0.5, "healed by flask amount")


func test_kill_grants_embers_and_cleans_up() -> void:
	await spawn_world()
	var e := await _duel()
	var before := GameState.embers
	e.health.apply_damage(e.health.current + 1)
	await physics_frames(2)
	assert_true(e.is_dead())
	assert_eq(GameState.embers, before + e.data.embers_reward, "embers awarded")
	assert_false(e.is_in_group(&"lockable"), "dead enemies cannot be locked on")
	assert_eq(e.collision_layer, 0, "corpse no longer blocks")
	await seconds(4.0)
	assert_false(e.visible, "corpse fades away")


func test_lock_on() -> void:
	await spawn_world()
	var e := await _duel(5.0)
	player.camera_rig.toggle_lock()
	assert_eq(player.camera_rig.lock_target, e, "locked on to the enemy in view")
	place_player(PLAYER_POS + Vector3(3, 0, 0), 0)
	player.camera_rig.lock_target = e
	await seconds(1.0)
	var to := e.global_position - player.global_position
	var desired := atan2(-to.x, -to.z)
	assert_almost(rad_to_deg(wrapf(player.camera_rig.yaw - desired, -PI, PI)), 0.0, 10.0, "camera tracks the target")
	e.health.apply_damage(99999)
	await seconds(0.2)
	assert_true(player.camera_rig.lock_target == null, "lock released when target dies")


func test_greatsword_moveset_connects() -> void:
	await spawn_world()
	GameState.inventory.add(&"keepers_greatsword")
	GameState.attributes[&"strength"] = 16
	assert_true(GameState.equip_weapon(&"keepers_greatsword"))
	player.equip_weapon(&"keepers_greatsword")
	assert_eq(player.weapon.weapon_class, &"greatsword", "greatsword equipped")
	var e := await _duel(1.9)
	var hp := e.health.current
	assert_true(player.try_light_attack())
	assert_eq(player.current_attack.id, &"gs_light_1", "greatsword uses its own moveset")
	await seconds(1.4)
	assert_almost(hp - e.health.current, expected_player_damage_to(e, player.weapon.light_combo[0].damage_mult), 0.6, "wide sweep connects at greatsword range")
