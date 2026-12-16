extends WorldTestCase
## Level boots, navigation connects every area, the player moves and the
## critical path can physically be walked.


func test_world_boots() -> void:
	await spawn_world(false)
	assert_true(player != null, "player spawned")
	assert_eq(world.enemies.size(), world.level_info["enemies"].size(), "all enemies spawned")
	assert_true(world.arena != null, "boss arena built")
	assert_true(world.hud != null and world.pause_menu != null, "UI built")
	await seconds(1.0)
	assert_true(player.is_on_floor(), "player rests on the ground")
	assert_almost(player.global_position.z, -4.6, 0.6, "spawned at the courtyard lantern")
	assert_true(await wait_for_nav(), "navigation mesh baked")
	var map := player.get_world_3d().navigation_map
	var checks := [["courtyard->nave", Vector3(0, 0, -6), Vector3(0, 0, -55)],
		["nave->chapel", Vector3(0, 0, -50), Vector3(16, 0, -50)],
		["chapel->corridor", Vector3(16, 0, -48), Vector3(19.4, 0, -20)],
		["nave->belfry", Vector3(0, 0, -60), Vector3(0, 4, -95)]]
	for c in checks:
		var path := NavigationServer3D.map_get_path(map, c[1], c[2], true)
		assert_gt(path.size(), 1, "nav path exists: %s" % c[0])
		if path.size() > 1:
			assert_lt(path[path.size() - 1].distance_to(c[2]), 1.5, "nav path reaches goal: %s" % c[0])


func test_camera_relative_movement_with_momentum() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -8), 0)
	await seconds(0.5)
	var start := player.global_position
	player.use_debug_input = true
	player.debug_move_input = Vector2(0, -1)
	await physics_frames(1)
	var first_speed := Vector2(player.velocity.x, player.velocity.z).length()
	assert_lt(first_speed, Player.RUN_SPEED * 0.5, "acceleration is gradual (momentum)")
	await seconds(1.5)
	var moved := player.global_position - start
	assert_lt(moved.z, -4.0, "moved forward (north) relative to camera")
	assert_lt(absf(moved.x), 0.5, "no sideways drift")
	assert_almost(Vector2(player.velocity.x, player.velocity.z).length(), Player.RUN_SPEED, 0.3, "reaches run speed")
	player.camera_rig.yaw = deg_to_rad(90)
	var p2 := player.global_position
	await seconds(1.0)
	var moved2 := player.global_position - p2
	assert_lt(moved2.x, -2.5, "same input follows the rotated camera")
	player.debug_move_input = Vector2.ZERO
	await seconds(0.6)
	assert_lt(Vector2(player.velocity.x, player.velocity.z).length(), 0.1, "decelerates to a stop")
	assert_almost(rad_to_deg(wrapf(player.model_yaw() - deg_to_rad(90), -PI, PI)), 0.0, 15.0, "character turned to face movement")


func test_critical_path_is_walkable() -> void:
	await spawn_world()
	assert_true(await wait_for_nav(), "nav ready")
	var map := player.get_world_3d().navigation_map
	place_player(Vector3(0, 0.1, -6), 0)
	await seconds(0.3)
	var goal := Vector3(0, 4.0, -84.2)
	var path := NavigationServer3D.map_get_path(map, player.global_position, goal, true)
	assert_gt(path.size(), 2, "path to belfry door")
	var ok := await walk_path(path, 60.0)
	assert_true(ok, "walked courtyard -> gatehouse -> nave -> dais -> stairs")
	assert_lt(player.global_position.distance_to(goal), 1.6, "reached the Ash Veil landing (at %s)" % player.global_position)
	assert_gt(player.global_position.y, 3.5, "climbed to belfry height")


func test_shortcut_loop_is_walkable_once_opened() -> void:
	await spawn_world()
	assert_true(await wait_for_nav(), "nav ready")
	var gate: ShortcutGate = world.find_children("Gate_*", "ShortcutGate", true, false)[0]
	place_player(Vector3(13.5, 0.1, -8.5), 90)
	await seconds(0.3)
	gate.interact(player)
	assert_false(gate.is_open(), "gate refuses to open from the courtyard side")
	place_player(Vector3(19.0, 0.1, -8.5), 270)
	await seconds(0.3)
	gate.interact(player)
	assert_true(gate.is_open(), "lever opens the gate from the corridor")
	assert_true(GameState.has_flag(&"gate_courtyard_east"), "gate state saved as world flag")
	await seconds(2.6)
	world.nav_region.bake_navigation_mesh(false)
	await physics_frames(4)
	var map := player.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, player.global_position, Vector3(10, 0, -8.5), true)
	var ok := await walk_path(path, 15.0)
	assert_true(ok and player.global_position.x < 15.0, "walked back through the opened gate (at %s)" % player.global_position)


func test_jump_and_fall_damage() -> void:
	await spawn_world()
	place_player(Vector3(0, 0.1, -10), 0)
	await seconds(0.4)
	assert_true(player.try_jump(), "jump allowed on ground")
	await physics_frames(10)
	assert_gt(player.global_position.y, 0.4, "jump leaves the ground")
	await seconds(1.0)
	assert_true(player.is_on_floor(), "lands again")
	var hp := player.health.current
	place_player(Vector3(0, 8.0, -10), 0)
	await seconds(1.6)
	assert_lt(player.health.current, hp, "8 m fall hurts")
	assert_false(player.is_dead(), "8 m fall is survivable")
	place_player(Vector3(0, 16.0, -10), 0)
	await seconds(2.0)
	assert_true(player.is_dead(), "16 m fall is lethal")
