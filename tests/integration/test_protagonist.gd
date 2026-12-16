extends WorldTestCase
## Section 25: equipment-driven appearance, helmet toggle, cloak secondary motion, signature glow.


func test_starts_in_signature_armour() -> void:
	await spawn_world()
	var slots := player.rig.visible_slots()
	assert_true(slots.has(&"set_ashen"), "Ashen Vigil body visible")
	assert_true(slots.has(&"helm_visor"), "visor helm visible")
	assert_true(slots.has(&"cloak"), "royal cloak visible")
	assert_false(slots.has(&"set_vigil"), "classic set hidden")


func test_equipment_swaps_appearance() -> void:
	await spawn_world()
	assert_true(GameState.equip_armor(&"vigil_cuirass"))
	assert_true(GameState.equip_armor(&"vigil_helm"))
	world._on_equipment_changed()
	var slots := player.rig.visible_slots()
	assert_true(slots.has(&"set_vigil") and slots.has(&"helm_greathelm"), "classic set shown: %s" % [slots])
	assert_false(slots.has(&"set_ashen") or slots.has(&"cloak"), "ashen parts hidden")
	GameState.unequip_armor(ItemData.ArmorSlot.HEAD)
	world._on_equipment_changed()
	assert_true(player.rig.visible_slots().has(&"hood"), "no helmet equipped -> cowled head")


func test_helmet_toggle_persists() -> void:
	await spawn_world()
	player.toggle_helmet()
	assert_true(player.rig.visible_slots().has(&"hood"), "helmet removed")
	assert_true(SaveManager.validate(GameState.to_dict()).is_empty())
	var d := GameState.to_dict()
	GameState.new_game()
	GameState.from_dict(d)
	assert_true(GameState.has_flag(&"helmet_hidden"), "choice survives save/load")
	player.toggle_helmet()
	assert_true(player.rig.visible_slots().has(&"helm_visor"), "helmet back on")


func test_cloak_reacts_to_movement() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -8), 0)
	await seconds(1.0)
	var seg: SecondaryMotion = player.rig.cloak_segments[0]
	var rest := absf(seg.current_angle().x)
	player.use_debug_input = true
	player.debug_move_input = Vector2(0, -1)
	await seconds(1.2)
	var running := seg.current_angle().x
	assert_lt(running, -0.25, "cloak streams back while running (%.2f rad)" % running)
	assert_lt(rest, 0.1, "cloak hangs still at rest")
	player.debug_move_input = Vector2.ZERO
	await seconds(0.25)
	assert_gt(seg.current_angle().x, running, "cloak swings forward when stopping")
	player.use_debug_input = false
	var lower: SecondaryMotion = player.rig.cloak_segments[2]
	assert_true(lower != null and lower.get_parent() is SecondaryMotion, "segments are chained")


func test_inscriptions_gather_while_charging() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -8), 0)
	await seconds(0.3)
	var idle_glow := player.rig.inscription_mat.emission_energy_multiplier
	player.use_debug_input = true
	player.debug_charge_time = 1.0
	player.try_heavy_attack()
	await seconds(0.9)
	assert_gt(player.rig.inscription_mat.emission_energy_multiplier, idle_glow * 3.0, "runes blaze while charging")
	assert_gt(player.get_node("Model/InscriptionLight").light_energy, 0.3, "glow lights the surroundings")
	player.use_debug_input = false
