extends TestCase
## Every data resource loads, validates, and references things that exist.


func test_resources_load() -> void:
	DataRegistry.clear_cache()
	assert_gt(DataRegistry.all(&"weapons").size(), 3, "weapons found")
	assert_gt(DataRegistry.all(&"items").size(), 8, "items found")
	assert_true(DataRegistry.enemy(&"hollow_thrall") != null, "hollow thrall")
	assert_true(DataRegistry.enemy(&"thrall_vanguard") != null, "vanguard")
	assert_true(DataRegistry.boss(&"calvaine") != null, "boss")


func _all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = []
	for w: WeaponData in DataRegistry.all(&"weapons").values():
		out.append_array(w.all_attacks())
	for e: EnemyData in DataRegistry.all(&"enemies").values():
		out.append_array(e.attacks)
	var b := DataRegistry.boss(&"calvaine")
	out.append_array(b.attacks)
	out.append_array(b.phase2_attacks)
	return out


func test_attack_frame_data_valid() -> void:
	var attacks := _all_attacks()
	assert_gt(attacks.size(), 20, "attacks collected")
	var quad_ids := {}
	for e: EnemyData in DataRegistry.all(&"enemies").values():
		if e.body_shape == &"quadruped":
			for a in e.attacks:
				quad_ids[a.id] = true
	for a in attacks:
		var errs := a.validate()
		assert_true(errs.is_empty(), "attack %s: %s" % [a.id, ", ".join(errs)])
		var library: Dictionary = CreatureRig.POSES if quad_ids.has(a.id) else RigPoses.POSES
		for p in [a.windup_pose, a.strike_pose, a.follow_pose]:
			assert_true(library.has(p), "attack %s uses existing pose %s" % [a.id, p])
		assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % a.swing_sound) or ResourceLoader.exists("res://assets/audio/sfx/%s_0.wav" % a.swing_sound), "swing sound for %s" % a.id)


func test_enemy_attacks_are_readable() -> void:
	# fairness: nothing an enemy does may wind up faster than a human can react to
	for e: EnemyData in DataRegistry.all(&"enemies").values():
		for a in e.attacks:
			assert_true(a.startup >= 0.45, "%s startup %.2fs is readable" % [a.id, a.startup])
	var b := DataRegistry.boss(&"calvaine")
	for a in b.attacks + b.phase2_attacks:
		if a.ai_weight > 0.0:
			assert_true(a.startup / b.phase2_speed_mult >= 0.5, "boss %s readable even in phase 2" % a.id)


func test_follow_ups_resolve() -> void:
	var b := DataRegistry.boss(&"calvaine")
	var ids := {}
	for a in b.attacks + b.phase2_attacks:
		ids[a.id] = true
	for a in b.attacks + b.phase2_attacks:
		if a.follow_up != &"":
			assert_true(ids.has(a.follow_up), "%s follow-up %s exists" % [a.id, a.follow_up])


func test_items_reference_valid_data() -> void:
	for it: ItemData in DataRegistry.all(&"items").values():
		assert_true(it.display_name != "" and it.description != "", "%s has name and description" % it.id)
		if it.category == ItemData.Category.WEAPON:
			assert_true(it.weapon != null, "%s weapon resource set" % it.id)
			assert_eq(it.weapon.id, it.id, "%s weapon id matches item id" % it.id)
		if it.category == ItemData.Category.ARMOR:
			assert_true(it.armor_slot != ItemData.ArmorSlot.NONE, "%s has an armour slot" % it.id)
	var b := DataRegistry.boss(&"calvaine")
	assert_true(DataRegistry.item(b.reward_item) != null, "boss reward item exists")


func test_assets_exist() -> void:
	for set_name in ["castle_wall", "cathedral_stone", "flagstone", "cobblestone", "old_wood", "steel", "blackened_bronze", "cloth", "ash_ground", "bark"]:
		for m in ["albedo", "normal", "roughness"]:
			assert_true(ResourceLoader.exists("res://assets/textures/%s/%s.png" % [set_name, m]), "texture %s/%s" % [set_name, m])
	for snd in ["hit_flesh", "block", "parry", "roll", "land", "bell_toll", "boss_roar", "boss_slam", "fire_whoosh", "enemy_death",
			"flask_drink", "ui_move", "ui_confirm", "ui_back", "lantern_kindle", "item_pickup", "death_sting", "gate_open", "fog_enter", "level_up", "swing_heavy", "swing_boss"]:
		assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % snd), "sfx %s" % snd)
	for m in ["explore_theme", "boss_phase1", "boss_phase2"]:
		assert_true(ResourceLoader.exists("res://assets/audio/music/%s.wav" % m), "music %s" % m)
	for f in ["Cinzel.ttf", "EBGaramond.ttf"]:
		assert_true(ResourceLoader.exists("res://assets/fonts/" + f), "font " + f)
	var bus := load("res://assets/audio/default_bus_layout.tres")
	assert_true(bus is AudioBusLayout, "bus layout loads")
	for b in ["Music", "SFX", "Ambience", "UI", "CathedralReverb"]:
		assert_true(AudioServer.get_bus_index(b) >= 0, "audio bus %s" % b)


func test_input_actions_registered() -> void:
	for a in InputSetup.BINDINGS:
		assert_true(InputMap.has_action(a), "action %s" % a)
		assert_gt(InputMap.action_get_events(a).size(), 0, "action %s has bindings" % a)


func test_scenes_load() -> void:
	for p in ["res://scenes/main/main_menu.tscn", "res://scenes/main/game.tscn"]:
		var s := load(p)
		assert_true(s is PackedScene, "scene %s loads" % p)
		assert_true((s as PackedScene).can_instantiate(), "scene %s instantiable" % p)
