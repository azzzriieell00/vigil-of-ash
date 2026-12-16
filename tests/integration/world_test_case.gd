class_name WorldTestCase
extends TestCase
## Spawns the real game level for integration tests, with helpers to place
## actors deterministically.

var world: GameWorld
var player: Player


func spawn_world(clear_enemies := true) -> void:
	SaveManager.save_dir = "user://test_saves/"
	SaveManager.delete_save(0)
	GameState.new_game()
	Engine.time_scale = 1.0
	world = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	add_child(world)
	world.hitstop_enabled = false
	player = world.player
	await physics_frames(3)
	if clear_enemies:
		remove_all_enemies()
	await physics_frames(2)


func remove_all_enemies() -> void:
	for e in world.enemies:
		if is_instance_valid(e):
			e.queue_free()
	world.enemies.clear()
	AICoordinator.clear()


func after_each() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if world and is_instance_valid(world):
		world.queue_free()
	world = null
	player = null
	await physics_frames(3)


func place_player(pos: Vector3, yaw_deg := 0.0) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.model.rotation.y = deg_to_rad(yaw_deg)
	player.camera_rig.yaw = deg_to_rad(yaw_deg)
	player.camera_rig.global_position = pos + Vector3.UP * 1.5


func spawn_enemy(data_id: StringName, pos: Vector3, yaw_deg: float, with_ai := false) -> Enemy:
	var e := Enemy.new()
	e.setup(DataRegistry.enemy(data_id), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), pos), [], &"test_enemy")
	world.add_child(e)
	if not with_ai:
		e.ai.queue_free()
		e.ai = null
	world.enemies.append(e)
	return e


func wait_for_nav(max_seconds := 40.0) -> bool:
	var t := 0.0
	while not world.nav_ready and t < max_seconds:
		await physics_frames(10)
		t += 10.0 / Engine.physics_ticks_per_second
	await physics_frames(4)  # map sync
	return world.nav_ready


func expected_player_damage_to(e: Enemy, mult: float, critical := false) -> float:
	var def := {"physical": e.data.defense_physical, "fire": e.data.defense_physical * 0.6,
		"absorb_physical": e.data.absorb_physical, "absorb_fire": e.data.absorb_fire}
	return DamageCalculator.compute(GameState.attack_rating(), mult, def, critical).total


## Walk the player along a navmesh path with real input (camera yaw fixed at 0).
func walk_path(points: PackedVector3Array, speed_timeout: float) -> bool:
	player.use_debug_input = true
	player.camera_rig.yaw = 0.0
	var idx := 0
	var t := 0.0
	var last_check := player.global_position
	var check_t := 0.0
	while idx < points.size() and t < speed_timeout:
		check_t += 1.0 / Engine.physics_ticks_per_second
		if check_t > 2.0:
			check_t = 0.0
			if player.global_position.distance_to(last_check) < 0.3:
				var hits: Array[String] = []
				for i in player.get_slide_collision_count():
					var c := player.get_slide_collision(i).get_collider() as Node
					hits.append("%s@%s" % [c.name if c else "?", (c as Node3D).global_position if c is Node3D else ""])
				print("      [walk] stuck at %s heading to %s, touching %s" % [player.global_position, points[idx], hits])
			last_check = player.global_position
		var target := points[idx]
		var to := target - player.global_position
		to.y = 0
		if to.length() < 0.6:
			idx += 1
			continue
		var d := to.normalized()
		player.debug_move_input = Vector2(d.x, d.z)
		player.camera_rig.yaw = 0.0
		await physics_frames(1)
		t += 1.0 / Engine.physics_ticks_per_second
	player.debug_move_input = Vector2.ZERO
	player.use_debug_input = false
	return idx >= points.size()
