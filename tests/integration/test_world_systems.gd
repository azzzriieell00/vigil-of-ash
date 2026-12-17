extends WorldTestCase
## Sections 28-29: weathering, breakables, illusory wall + secret room, weapon/wall collision,
## material impacts, surface footsteps, equip-load rolls, weather and lightning.


func _breakable_near(pos: Vector3) -> Breakable:
	var best: Breakable = null
	for b in get_tree().get_nodes_in_group(&"breakables"):
		if best == null or (b as Node3D).global_position.distance_to(pos) < best.global_position.distance_to(pos):
			best = b
	return best


func test_silence_all_stops_every_player() -> void:
	# BUG-038: players still running at shutdown leaked their playbacks; quit_game() stops them first.
	await spawn_world()
	await seconds(0.5)
	var running := func() -> int:
		var n := 0
		for type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
			for p in get_tree().root.find_children("*", type, true, false):
				if p.playing:
					n += 1
		return n
	assert_gt(running.call(), 0, "the level has sound running (loops, music)")
	AudioManager.silence_all()
	assert_eq(running.call(), 0, "every player is stopped")
	assert_false(AudioManager.is_quitting(), "silencing alone does not start a quit")


func test_level_uses_weathered_tagged_materials() -> void:
	await spawn_world()
	assert_gt(MaterialLib.weathered_materials.size(), 6, "weathered materials created")
	var surfaces := {}
	for sb in world.nav_region.get_children():
		if sb is StaticBody3D:
			surfaces[sb.get_meta(&"surface", &"none")] = true
	for k in [&"stone", &"floor", &"earth", &"wood"]:
		assert_true(surfaces.has(k), "level geometry tagged '%s'" % k)


func test_crate_breaks_into_debris() -> void:
	await spawn_world()
	var crate := _breakable_near(Vector3(18.3, 0, -14))
	assert_true(crate != null and crate.kind == Breakable.Kind.CRATE, "crate placed in the corridor")
	place_player(crate.global_position + Vector3(0, 0.1, 1.5), 0)
	await seconds(0.4)
	var embers := GameState.embers
	player.try_light_attack()
	await seconds(0.9)
	assert_false(is_instance_valid(crate) and not crate.is_queued_for_deletion(), "crate smashed by the swing")
	assert_gt(GameState.embers, embers, "crate dropped embers")
	var debris := world.get_children().filter(func(n): return n is RigidBody3D)
	assert_gt(debris.size(), 3, "physical fragments spawned (%d)" % debris.size())
	await seconds(5.5)
	assert_eq(world.get_children().filter(func(n): return n is RigidBody3D).size(), 0, "fragments cleaned up")


func test_illusory_wall_reveals_reliquary() -> void:
	await spawn_world()
	var wall := _breakable_near(Vector3(-10.5, 0, -61))
	assert_eq(wall.kind, Breakable.Kind.ILLUSORY_WALL, "illusory wall in the nave")
	place_player(Vector3(-8.6, 0.1, -61), 90)
	await seconds(0.4)
	player.try_light_attack()
	await seconds(1.0)
	assert_true(GameState.has_flag(&"broken_nave_illusory_wall"), "secret revealed and remembered")
	player.use_debug_input = true
	player.debug_move_input = Vector2(0, -1)  # camera faces the wall: forward = through it
	await seconds(1.6)
	player.use_debug_input = false
	assert_lt(player.global_position.x, -11.3, "walked into the hidden reliquary (x=%.2f)" % player.global_position.x)
	var psalter := world.find_children("Pickup_reliquary_psalter", "ItemPickup", true, false)
	assert_eq(psalter.size(), 1, "lore item waits inside")


func test_blade_recoils_off_walls() -> void:
	await spawn_world()
	# facing the courtyard's west wall from arm's length
	place_player(Vector3(-15.2, 0.1, -12), 90)
	await seconds(0.4)
	assert_true(player.try_light_attack())
	await seconds(0.7)
	assert_eq(player.recoil_count, 1, "swing deflected by the wall")
	assert_true(player.state != Player.State.ATTACK, "attack interrupted by the recoil")
	await seconds(0.8)
	place_player(Vector3(0, 0.1, -12), 0)
	await seconds(0.3)
	player.try_light_attack()
	await seconds(1.0)
	assert_eq(player.recoil_count, 1, "open-air swing does not recoil")


func test_surface_footsteps() -> void:
	await spawn_world()
	place_player(Vector3(-8, 0.1, -12), 0)
	await seconds(0.4)
	assert_eq(player.surface_below(), &"earth", "courtyard is ash and earth")
	place_player(Vector3(0, 0.1, -50), 0)
	await seconds(0.4)
	assert_eq(player.surface_below(), &"stone", "nave is flagstone")


func test_equip_load_changes_rolls() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -10), 0)
	await seconds(0.3)
	player.load_tier = &"light"
	assert_lt(player.roll_time(), Player.ROLL_TIME, "light load rolls faster")
	player.load_tier = &"heavy"
	assert_gt(player.roll_time(), Player.ROLL_TIME, "heavy load rolls slower")
	GameState.attributes[&"endurance"] = 11
	assert_eq(GameState.load_tier(), &"medium", "starting kit is a medium load (%.1f / %.1f)" % [GameState.equip_load(), GameState.max_equip_load()])
	GameState.inventory.add(&"keepers_greatsword")
	GameState.equip_weapon(&"keepers_greatsword")
	assert_gt(GameState.equip_load(), 35.0, "greatsword is heavy")
	var start := player.global_position
	player.load_tier = &"heavy"
	player.use_debug_input = true
	player.debug_move_input = Vector2(0, -1)
	player.try_dodge()
	await seconds(1.0)
	var heavy_dist := start.distance_to(player.global_position)
	place_player(start, 0)
	await seconds(0.4)
	player.load_tier = &"light"
	player.stamina.refill()
	player.try_dodge()
	await seconds(1.0)
	player.use_debug_input = false
	assert_gt(start.distance_to(player.global_position), heavy_dist * 1.2, "light roll covers more ground")


func test_weather_rain_wetness_and_lightning() -> void:
	await spawn_world()
	var w := world.weather
	w.auto_cycle = false
	w.set_weather(WeatherController.Kind.STORM)
	w.set_outdoors(true)
	for i in 30:
		w._process(1.0)
	assert_almost(w.wetness, 1.0, 0.01, "surfaces soaked after sustained rain")
	var mat := MaterialLib.weathered_materials[0]
	assert_almost(float(mat.get_shader_parameter("wetness")), 1.0, 0.01, "wetness reaches the shaders")
	assert_true(w.rain.emitting, "rain falls outdoors")
	w.set_outdoors(false)
	w._process(0.016)
	assert_false(w.rain.emitting, "no rain indoors")
	var base := w.moon.light_energy
	w.strike()
	w._process(0.016)
	assert_gt(w.moon.light_energy, base + 1.0, "lightning lights the world")
	Settings.values["flash_effects"] = false
	w.strike()
	w._process(0.016)
	assert_lt(w.moon.light_energy, base + 2.5, "photosensitivity setting softens the flash")
	Settings.values["flash_effects"] = true
	w.set_weather(WeatherController.Kind.ASH)
	for i in 70:
		w._process(1.0)
	assert_lt(w.wetness, 0.01, "dries out")
