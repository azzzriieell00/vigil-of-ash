extends WorldTestCase
## Section 26: Tallow Hound -- quadruped rig, ambush AI, moveset that lands, weak point, bestiary.


func test_hound_rig_and_moveset() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -9), 0)
	var h := spawn_enemy(&"tallow_hound", Vector3(0, 0, -11.2), 180.0)
	await seconds(0.5)
	assert_true(h.rig is CreatureRig, "quadruped skeleton")
	assert_eq((h.rig as CreatureRig).joints.size(), CreatureRig.Q_JOINTS.size(), "all %d joints built" % CreatureRig.Q_JOINTS.size())
	for a in h.all_attacks():
		assert_true(h.rig.states.has(a.anim_name()), "animation for %s" % a.id)
	var hp := player.health.current
	h.start_attack(h.attack_by_id(&"hd_snap"))
	await seconds(1.2)
	assert_lt(player.health.current, hp, "bite connects")


func test_only_drawn_blades_leave_trails() -> void:
	# BUG-036: the hound's bite (hound_jaws, no blade mesh) traced a phantom sword ribbon ahead of its jaw.
	await spawn_world()
	place_player(Vector3(0, 0.1, -9), 0)
	var h := spawn_enemy(&"tallow_hound", Vector3(4, 0, -11.2), 180.0)
	var t := spawn_enemy(&"hollow_thrall", Vector3(-4, 0, -11.2), 180.0)
	await seconds(0.4)
	h.start_attack(h.attack_by_id(&"hd_snap"))
	t.start_attack(t.attack_by_id(&"th_slash"))
	await seconds(1.0)
	assert_false(h.rig.grip.has_node("SwordTrail"), "a bite leaves no blade trail")
	assert_true(t.rig.grip.has_node("SwordTrail"), "the thrall's drawn sword still does")


func test_weak_point_on_the_back() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -9), 0)
	var front := spawn_enemy(&"tallow_hound", Vector3(0, 0, -10.8), 180.0)
	await seconds(0.4)
	var hp := front.health.current
	front.receive_hit(player.build_damage_info(player.weapon.light_combo[0]))
	var front_dmg := hp - front.health.current
	front.queue_free()
	var back := spawn_enemy(&"tallow_hound", Vector3(0, 0, -10.8), 0.0)
	await seconds(0.4)
	hp = back.health.current
	back.receive_hit(player.build_damage_info(player.weapon.light_combo[0]))
	# the multiplier applies to raw damage before defence, so compare against the formula itself
	var m := player.weapon.light_combo[0].damage_mult
	var expected := expected_player_damage_to(back, m * 1.5) / expected_player_damage_to(back, m)
	assert_almost((hp - back.health.current) / front_dmg, expected, 0.02, "wick-spine weak point (x1.5 raw)")
	assert_gt((hp - back.health.current) / front_dmg, 1.45, "back hits are much stronger")


func test_hound_ambush_wakes_on_approach_and_hunts() -> void:
	await spawn_world()
	await wait_for_nav()
	place_player(Vector3(9, 0.1, -10), 0)
	var h := spawn_enemy(&"tallow_hound", Vector3(0, 0, -12), 90.0, true)
	await seconds(1.0)
	assert_eq(h.ai.state, EnemyAI.S.DORMANT, "lies dormant at distance")
	assert_eq(h.rig.current_state(), &"dormant", "curled-up pose")
	place_player(Vector3(3.5, 0.1, -12), 270)
	await seconds(0.6)
	assert_true(h.ai.transitions.any(func(t): return t.begins_with("DORMANT->ALERT")), "wakes when the player comes close")
	assert_true(GameState.bestiary.has(&"tallow_hound"), "sighting recorded in the bestiary")
	var hp := player.health.current
	var landed := false
	for i in 24:
		await seconds(0.5)
		if player.health.current < hp:
			landed = true
			break
	assert_true(landed, "pack hunter lands an attack within 12 s")


func test_noise_wakes_dormant_pack() -> void:
	await spawn_world()
	place_player(Vector3(10, 0.1, -10), 0)
	var h := spawn_enemy(&"tallow_hound", Vector3(0, 0, -12), 90.0, true)
	await seconds(0.3)
	EventBus.noise_emitted.emit(Vector3(2, 0, -12), 9.0, player)
	await seconds(0.1)
	assert_eq(h.ai.state, EnemyAI.S.ALERT, "noise nearby wakes it")


func test_bestiary_knowledge_tiers_and_save() -> void:
	await spawn_world()
	assert_eq(GameState.bestiary_tier(&"tallow_hound"), 0)
	GameState.record_sighting(&"tallow_hound")
	assert_eq(GameState.bestiary_tier(&"tallow_hound"), 1, "seen")
	var text1 := world.inventory_menu.bestiary_text(&"tallow_hound")
	assert_true(text1.contains("slay one"), "behaviour still hidden")
	var h := spawn_enemy(&"tallow_hound", Vector3(0, 0, -20), 0.0)
	await seconds(0.3)
	h.health.apply_damage(9999)
	assert_eq(GameState.bestiary_tier(&"tallow_hound"), 2, "slain once")
	GameState.record_kill(&"tallow_hound")
	GameState.record_kill(&"tallow_hound")
	assert_eq(GameState.bestiary_tier(&"tallow_hound"), 3, "slain thrice")
	assert_true(world.inventory_menu.bestiary_text(&"tallow_hound").contains("candles on the graves"), "lore unlocked")
	var d := GameState.to_dict()
	assert_true(SaveManager.validate(d).is_empty(), "save valid with bestiary")
	GameState.new_game()
	GameState.from_dict(d)
	assert_eq(int(GameState.bestiary[&"tallow_hound"]["kills"]), 3, "bestiary survives save/load")


func test_hound_is_sculpted_skinned_model_following_joints() -> void:
	await spawn_world()
	var h := spawn_enemy(&"tallow_hound", Vector3(0, 0, -12), 0.0)
	await seconds(0.2)
	var rig := h.rig as CreatureRig
	assert_true(rig.skinned != null, "sculpted, skinned model mounted (not the primitive fallback)")
	var sk := rig.skinned.skeleton
	assert_eq(sk.get_bone_count(), CreatureRig.Q_JOINTS.size(), "one bone per gameplay joint")
	assert_true(not rig.skinned.meshes.is_empty() and rig.skinned.meshes[0].skin != null, "mesh is skinned to the skeleton")
	assert_gt(rig.wick_lights.size(), 3, "candle flames placed on the modelled wicks")
	for pose in [&"bite", &"rear", &"dormant"]:
		rig.apply_pose(pose)
		for j: StringName in [&"Hips", &"Head", &"Jaw", &"PawR", &"FootL", &"Tail3"]:
			var bone_pos: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(String(j))).origin
			assert_almost(bone_pos.distance_to((rig.joints[j] as Node3D).global_position), 0.0, 0.005, "%s bone on its joint in %s" % [j, pose])
	rig.apply_pose(&"bite")
	var jaw_fwd: Vector3 = (rig.joints[&"Jaw"] as Node3D).transform.basis * Vector3.FORWARD
	assert_lt(jaw_fwd.y, -0.3, "the bite opens the jaw downward, not into the skull")


func test_thrall_is_sculpted_skinned_model_following_joints() -> void:
	await spawn_world()
	var t := spawn_enemy(&"hollow_thrall", Vector3(0, 0, -12), 0.0)
	await seconds(0.2)
	var rig := t.rig
	assert_true(rig.skinned != null, "sculpted, skinned thrall mounted (not the primitive fallback)")
	var sk := rig.skinned.skeleton
	assert_eq(sk.get_bone_count(), RigPoses.JOINTS.size(), "one bone per humanoid joint")
	assert_eq(rig.ember_parts.size(), 2, "two ember eyes in the hood")
	assert_true(rig.weapon_model != null and rig.grip.is_ancestor_of(rig.weapon_model), "weapon still held at the grip")
	for pose in [&"idle", &"heavy_strike", &"guard"]:
		rig.apply_pose(pose)
		for j: StringName in [&"Hips", &"Head", &"HandR", &"HandL", &"FootR", &"KneeL"]:
			var bone_pos: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone(String(j))).origin
			assert_almost(bone_pos.distance_to((rig.joints[j] as Node3D).global_position), 0.0, 0.005, "%s bone on its joint in %s" % [j, pose])
