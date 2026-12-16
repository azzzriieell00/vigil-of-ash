extends WorldTestCase
## Enemy perception/state machine, boss phases, death/respawn loop, resting,
## pickups and in-world save/load.


func test_enemy_sees_player_and_engages() -> void:
	await spawn_world()
	await wait_for_nav()
	place_player(Vector3(0, 0.1, -8), 0)
	var e := spawn_enemy(&"hollow_thrall", Vector3(0, 0, -20), 180.0, true)
	await seconds(4.0)
	assert_true(e.ai.state in [EnemyAI.S.CHASE, EnemyAI.S.ENGAGE, EnemyAI.S.RECOVER, EnemyAI.S.ALERT], "engaging (state %s, log %s)" % [EnemyAI.S.keys()[e.ai.state], e.ai.transitions])
	assert_true(e.ai.transitions.any(func(t): return t.begins_with("IDLE->ALERT")), "noticed the player")
	assert_lt(e.global_position.distance_to(player.global_position), 6.0, "closed the distance")


func test_enemy_cannot_see_through_walls() -> void:
	await spawn_world()
	place_player(Vector3(-12, 0.1, -25), 0)
	var e := spawn_enemy(&"hollow_thrall", Vector3(-6, 0, -40), 150.0, true)
	await seconds(0.6)
	assert_false(e.ai.can_see_player(), "gatehouse wall blocks line of sight")
	await seconds(1.5)
	assert_eq(e.ai.state, EnemyAI.S.IDLE, "stays idle")


func test_enemy_hears_noise() -> void:
	await spawn_world()
	await wait_for_nav()
	place_player(Vector3(-12, 0.1, -25), 0)
	var e := spawn_enemy(&"hollow_thrall", Vector3(-6, 0, -40), 0.0, true)
	await seconds(0.3)
	EventBus.noise_emitted.emit(Vector3(-4, 0, -35), 12.0, player)
	await seconds(0.3)
	assert_eq(e.ai.state, EnemyAI.S.INVESTIGATE, "investigates the sound")


func test_enemy_fights_player() -> void:
	await spawn_world()
	await wait_for_nav()
	place_player(Vector3(0, 0.1, -10), 0)
	spawn_enemy(&"hollow_thrall", Vector3(0, 0, -14), 180.0, true)
	var hp := player.health.current
	var landed := false
	for i in 20:
		await seconds(0.5)
		if player.health.current < hp:
			landed = true
			break
	assert_true(landed, "AI-chosen attack hit an idle player within 10 s")


func test_attack_tokens_limit_simultaneous_attackers() -> void:
	await spawn_world()
	await wait_for_nav()
	place_player(Vector3(0, 0.1, -10), 0)
	var a := spawn_enemy(&"hollow_thrall", Vector3(-1.5, 0, -12), 180.0, true)
	var b := spawn_enemy(&"hollow_thrall", Vector3(1.5, 0, -12), 180.0, true)
	var overlap := 0
	for i in 360:
		await physics_frames(1)
		if a.is_attacking() and b.is_attacking():
			overlap += 1
		player.health.revive(1.0)
	assert_eq(overlap, 0, "two enemies never swing at the same time")


func _start_boss(skip_intro := true) -> Boss:
	if skip_intro:
		GameState.set_flag(&"seen_intro_calvaine")
	await seconds(0.3)
	var arena := world.arena
	place_player(arena.veil_position + Vector3(0, 0.2, -3.0), 0)
	await seconds(0.3)
	arena.begin_fight(player)
	await seconds(1.5 if skip_intro else 6.0)
	return arena.boss


func test_boss_two_phases() -> void:
	await spawn_world()
	var boss := await _start_boss()
	assert_true(world.arena.fight_active, "fight started")
	assert_true((boss.ai as BossAI).active, "boss AI active")
	assert_true(boss.is_in_group(&"lockable"), "boss lockable during the fight")
	assert_eq(boss.phase, 1)
	boss.health.apply_damage(boss.health.max_health * 0.52)
	await physics_frames(2)
	assert_true(boss.transitioning, "phase transition begins at 50%")
	var info := player.build_damage_info(player.weapon.light_combo[0])
	assert_eq(boss.receive_hit(info), DamageInfo.Outcome.IGNORED, "boss is invulnerable while transitioning")
	await seconds(3.0)
	assert_eq(boss.phase, 2, "phase two")
	assert_false(boss.transitioning)
	assert_gt(boss.speed_mult, 1.0, "phase two is faster")
	assert_eq(AudioManager.current_music(), &"boss_phase2", "music switched")
	var p2_ids := (boss.data as BossData).phase2_attacks.map(func(a): return a.id)
	var used_p2 := false
	var hp := player.health.current
	var hit := false
	for i in 40:
		await seconds(0.5)
		if player.health.current < player.health.max_health * 0.3:
			player.health.revive(1.0)
			hp = player.health.current
		if player.health.current < hp:
			hit = true
		hp = player.health.current
		if boss.current_attack and p2_ids.has(boss.current_attack.id):
			used_p2 = true
		if hit and used_p2:
			break
	assert_true(hit, "boss attacks connect with the player")
	assert_true(used_p2, "phase-two moveset is used")


func test_boss_defeat_rewards() -> void:
	await spawn_world()
	var boss := await _start_boss()
	var embers := GameState.embers
	boss.health.apply_damage(boss.health.max_health * 0.6)
	await seconds(3.0)
	boss.health.apply_damage(boss.health.max_health)
	await physics_frames(2)
	assert_true(GameState.has_flag(&"calvaine_defeated"), "defeat flag set")
	assert_eq(GameState.inventory.count(&"stilled_clapper"), 1, "reward item granted")
	assert_eq(GameState.embers, embers + boss.data.embers_reward, "embers granted")
	await seconds(4.0)
	var lit := get_tree().get_nodes_in_group(&"lanterns").filter(func(l): return l.lantern_id == &"belfry_lantern")
	assert_eq(lit.size(), 1, "belfry lantern appears")
	assert_true(SaveManager.has_save(), "victory autosaved")


func test_boss_intro_cinematic_and_reset_on_death() -> void:
	await spawn_world()
	var boss := await _start_boss(false)
	assert_true(GameState.has_flag(&"seen_intro_calvaine"), "intro marked as seen")
	assert_true(player.camera_rig.camera.current, "gameplay camera restored after the cinematic")
	assert_eq(player.state, Player.State.FREE, "control returned")
	assert_true((boss.ai as BossAI).active)
	boss.health.apply_damage(500)
	player.health.apply_damage(99999)
	await seconds(7.0)
	assert_false(world.arena.fight_active, "encounter reset after death")
	assert_eq(boss.health.current, boss.health.max_health, "boss healed on reset")
	assert_false((boss.ai as BossAI).active, "boss waits for the next attempt")


func test_death_respawn_and_remnant() -> void:
	await spawn_world(false)
	var enemy_count := world.enemies.size()
	place_player(Vector3(5, 0.1, -12), 0)
	await seconds(0.5)
	GameState.add_embers(500)
	world.enemies[0].health.apply_damage(99999)
	player.health.apply_damage(99999)
	assert_true(player.is_dead())
	await seconds(7.0)
	assert_false(player.is_dead(), "respawned")
	assert_eq(player.health.current, player.health.max_health, "full health")
	assert_almost(player.global_position.z, -4.6, 1.0, "back at the lantern")
	assert_eq(GameState.embers, 0, "embers left behind")
	var markers := get_tree().get_nodes_in_group(&"remnant")
	assert_eq(markers.size(), 1, "remnant marker placed")
	assert_eq(world.enemies.size(), enemy_count, "enemies restored")
	assert_true(world.enemies.all(func(e): return not e.is_dead()), "fallen enemies rise again")
	(markers[0] as RemnantMarker).interact(player)
	var expected := 500 + DataRegistry.enemy(&"hollow_thrall").embers_reward  # carried + the kill made before dying
	assert_eq(GameState.embers, expected, "remnant reclaimed")


func test_lantern_rest() -> void:
	await spawn_world(false)
	var lantern: Lantern = world.lanterns[&"courtyard_lantern"]
	place_player(lantern.spawn_transform().origin, 0)
	await seconds(0.3)
	player.health.apply_damage(200)
	GameState.use_flask()
	world.enemies[1].health.apply_damage(99999)
	GameState.inventory.add(&"ashen_vial", 1)
	var max_flasks := GameState.flask_max
	lantern.interact(player)
	await seconds(0.3)
	assert_eq(player.health.current, player.health.max_health, "rest heals")
	assert_eq(GameState.flask_max, max_flasks + 1, "ashen vial adds a flask charge")
	assert_eq(GameState.flask_charges, GameState.flask_max, "flasks refilled")
	assert_true(world.enemies.all(func(e): return not e.is_dead()), "enemies restored")
	assert_true(world.lantern_menu.visible, "rest menu open")
	assert_true(SaveManager.has_save(), "rest saves")
	GameState.add_embers(5000)
	var lvl := GameState.level()
	world.lantern_menu._level(&"vigor")
	assert_eq(GameState.level(), lvl + 1, "level up via lantern menu")
	world.lantern_menu.close()
	await physics_frames(2)
	assert_eq(player.state, Player.State.FREE, "control returns after leaving")
	assert_eq(player.health.max_health, GameState.max_health(), "new vigor applied")


func test_pickup_and_inventory_equip() -> void:
	await spawn_world()
	var pick: ItemPickup = null
	for n in world.find_children("Pickup_*", "ItemPickup", true, false):
		if (n as ItemPickup).item_id == &"penitent_dagger":
			pick = n
	assert_true(pick != null, "dagger pickup placed in the chapel")
	pick.interact(player)
	await physics_frames(2)
	assert_eq(GameState.inventory.count(&"penitent_dagger"), 1, "picked up")
	assert_true(GameState.picked_items.has(&"chapel_dagger"), "pickup remembered")
	world.inventory_menu.toggle()
	assert_true(get_tree().paused, "inventory pauses")
	world.inventory_menu._tabs.current_tab = 0
	world.inventory_menu._refresh()
	world.inventory_menu._select(&"penitent_dagger")
	world.inventory_menu._do_action()
	world.inventory_menu.toggle()
	await physics_frames(2)
	assert_eq(GameState.equipped_weapon, &"penitent_dagger", "equipped from inventory")
	assert_eq(player.weapon.id, &"penitent_dagger", "player wields it")


func test_save_and_continue_in_world() -> void:
	await spawn_world()
	place_player(Vector3(7, 0.1, -11), 45)
	await seconds(0.5)
	GameState.add_embers(321)
	assert_true(SaveManager.save_game())
	var saved_pos := player.global_position
	world.queue_free()
	await physics_frames(3)
	GameState.new_game()
	assert_true(SaveManager.load_game(), "load: " + SaveManager.last_error)
	world = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	add_child(world)
	world.hitstop_enabled = false
	player = world.player
	await seconds(0.5)
	assert_lt(player.global_position.distance_to(saved_pos), 0.5, "continued where we saved")
	assert_eq(GameState.embers, 321)
