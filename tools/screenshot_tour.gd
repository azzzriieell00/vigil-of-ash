extends Node
## Dev tool: renders verification screenshots of the real level.
##   xvfb-run godot --path . --resolution 1280x720 res://tools/screenshot_tour.tscn -- <out_dir> [preset]

var out_dir := "/tmp/shots"
var world: GameWorld


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	Settings.values["graphics_preset"] = args[1] if args.size() > 1 else "high"
	SaveManager.save_dir = "user://tour_saves/"
	GameState.new_game()
	_tour.call_deferred()


func _shot(name: String, frames := 24) -> void:
	for i in frames:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _view(pos: Vector3, yaw_deg: float, pitch_deg: float, player_yaw := INF) -> void:
	var p := world.player
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.model.rotation.y = deg_to_rad(player_yaw if player_yaw != INF else yaw_deg)
	var cr := world.camera_rig
	cr.yaw = deg_to_rad(yaw_deg)
	cr.pitch = deg_to_rad(pitch_deg)
	cr.global_position = pos + Vector3.UP * cr.height


func _tour() -> void:
	world = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	add_child(world)
	world.hitstop_enabled = false
	await _shot("00_boot", 40)
	# 1. opening view: lantern, courtyard, gatehouse braziers
	_view(Vector3(0, 0.1, -4.6), 0, -8)
	await _shot("01_courtyard_start", 40)
	# 2. graveyard and the breach, looking west
	_view(Vector3(-4, 0.1, -12), 60, -6, 60)
	await _shot("02_graveyard")
	# 2b. storm over the courtyard: rain, soaked stone, a lightning strike
	world.weather.auto_cycle = false
	world.weather.set_weather(WeatherController.Kind.STORM)
	world.weather.set_outdoors(true)
	for i in 30:
		world.weather._process(1.0)
	_view(Vector3(2, 0.1, -6), -10, 4)
	world.weather.strike()
	await _shot("02b_storm", 3)
	await _shot("02c_rain_wet", 30)
	world.weather.set_weather(WeatherController.Kind.ASH)
	for i in 70:
		world.weather._process(1.0)
	# 2d. the protagonist, seen from the front
	_view(Vector3(0, 0.1, -12), 180, -2, 0)
	world.camera_rig.yaw = PI
	await _shot("02d_protagonist", 30)
	world.player.toggle_helmet()
	await _shot("02e_protagonist_hood", 10)
	world.player.toggle_helmet()
	# 2f. tallow hounds waking among the graves
	_view(Vector3(-5.5, 0.1, -12.5), 90, -6, 90)
	await _shot("02f_hounds", 50)
	# 3. combat in the courtyard: thrall engages
	for e in world.enemies:
		e.queue_free()
	world.enemies.clear()
	await get_tree().physics_frame
	var e := Enemy.new()
	e.setup(DataRegistry.enemy(&"hollow_thrall"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -16.2)), [], &"tour")
	world.add_child(e)
	e.ai.queue_free()
	e.ai = null
	_view(Vector3(0, 0.1, -14.4), -20, -10, 0)
	world.camera_rig.yaw = deg_to_rad(-25)
	await _shot("03a_thrall_closeup", 20)
	world.player.try_light_attack()
	for i in 19:
		await get_tree().physics_frame
	await _shot("03b_player_attack", 1)
	e.start_attack(e.attack_by_id(&"th_overhead"))
	for i in 46:
		await get_tree().physics_frame
	await _shot("03c_enemy_windup", 1)
	# 4. gatehouse into the nave
	_view(Vector3(0, 0.1, -29), 0, -4)
	await _shot("04_gatehouse")
	# 5. nave interior towards the altar
	_view(Vector3(0, 0.1, -40), 0, 4)
	await _shot("05_nave", 40)
	# 5b. vault ribs and stained-glass shafts, looking up
	_view(Vector3(0, 0.1, -46), 20, 32)
	await _shot("05b_vaults", 30)
	# 6. nave looking back, moonlight through the broken roof
	_view(Vector3(-2, 0.1, -66), 170, 14)
	await _shot("06_nave_reverse")
	# 7. side chapel
	_view(Vector3(14, 0.1, -45), 190, -2)
	await _shot("07_chapel")
	# 8. belfry stair and the Ash Veil
	_view(Vector3(0, 4.1, -82.5), 0, -4)
	await _shot("08_ash_veil")
	# 9. boss arena: the warden
	GameState.set_flag(&"seen_intro_calvaine")
	_view(Vector3(0, 4.1, -88.5), 0, 2)
	world.arena.begin_fight(world.player)
	for i in 90:
		await get_tree().physics_frame
	world.camera_rig.set_lock(null)
	_view(world.player.global_position, 0, 6)
	await _shot("09_boss_fight", 10)
	var boss := world.arena.boss
	boss.health.apply_damage(boss.health.max_health * 0.55)
	for i in 200:
		await get_tree().physics_frame
	_view(world.player.global_position, 0, 8)
	await _shot("10_boss_phase2", 10)
	get_tree().quit()
