class_name GameWorld
extends Node3D
## Root of the playable level. Builds the world, spawns actors, and runs the
## loop around them: resting, dying and respawning, remnants, ambience zones,
## hit-stop, and autosaves.

var player: Player
var camera_rig: CameraRig
var nav_region: NavigationRegion3D
var level_info: Dictionary
var lanterns: Dictionary = {}
var enemies: Array[Enemy] = []
var arena: BossArena
var hud: HUD
var pause_menu: PauseMenu
var lantern_menu: LanternMenu
var inventory_menu: InventoryMenu
var nav_ready := false
var weather: WeatherController
var _envd: Dictionary
var _zone: StringName = &""
var _zone_timer := 0.0
var _hitstop_until := 0
var _reverb_area: Area3D
var _death_handling := false
## Tests disable hit-stop so physics time stays deterministic.
var hitstop_enabled := true


func _ready() -> void:
	add_to_group(&"game_world")
	GameState.session_active = true
	AICoordinator.clear()
	var envd := EnvironmentBuilder.build(self)
	_envd = envd
	Settings.register_world(envd["environment"], envd["sun"])
	nav_region = NavigationRegion3D.new()
	nav_region.name = "Navigation"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Layers.WORLD
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.5
	nm.agent_max_slope = 46.0
	nav_region.navigation_mesh = nm
	add_child(nav_region)
	level_info = LevelBuilder.new().build(self, nav_region)
	nav_region.bake_finished.connect(func(): nav_ready = true)
	nav_region.bake_navigation_mesh(true)
	_spawn_lanterns()
	_spawn_gates_pickups_inscriptions()
	_spawn_player()
	_spawn_enemies()
	_spawn_boss_arena()
	_spawn_remnant()
	_build_reverb_zone()
	_build_ui()
	weather = WeatherController.new()
	weather.name = "Weather"
	add_child(weather)
	weather.setup(_envd["environment"], _envd["sun"], camera_rig)
	EventBus.player_died.connect(_on_player_died)
	EventBus.hit_stop.connect(_on_hit_stop)
	EventBus.item_acquired.connect(_on_item_acquired)
	AudioManager.play_music(&"explore_theme", 3.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_item_acquired(_id: StringName, _count: int) -> void:
	SaveManager.save_game()


func _spawn_lanterns() -> void:
	for l: Dictionary in level_info["lanterns"]:
		var lantern := Lantern.new()
		lantern.setup(l["id"], l["name"])
		add_child(lantern)
		lantern.global_position = l["pos"]
		lantern.rotation_degrees.y = l["yaw"]
		lantern.rested.connect(rest_at)
		lanterns[l["id"]] = lantern


func _spawn_gates_pickups_inscriptions() -> void:
	for g: Dictionary in level_info["gates"]:
		var gate := ShortcutGate.new()
		gate.setup(g["id"], g["width"], g["height"], g["side"])
		add_child(gate)
		gate.global_position = g["pos"]
	for p: Dictionary in level_info["pickups"]:
		var pick := ItemPickup.new()
		pick.setup(p["id"], p["item"], p["count"])
		add_child(pick)
		pick.global_position = p["pos"]
	for b: Dictionary in level_info["breakables"]:
		var br := Breakable.new()
		br.setup(b["kind"], b["size"], b["id"], b.get("embers", 0))
		add_child(br)
		br.global_position = b["pos"]
		br.rotation_degrees.y = b["yaw"]
	for i: Dictionary in level_info["inscriptions"]:
		var ins := Inscription.new()
		ins.setup(i["title"], i["text"])
		add_child(ins)
		ins.global_position = i["pos"]


func _spawn_player() -> void:
	player = Player.new()
	player.name = "Player"
	add_child(player)
	camera_rig = CameraRig.new()
	add_child(camera_rig)
	camera_rig.setup(player)
	player.attach_camera(camera_rig)
	EnvironmentBuilder.ash_fall(camera_rig)
	var xf := _respawn_transform()
	if GameState.player_position != Vector3.INF:
		xf = Transform3D(Basis(Vector3.UP, GameState.player_yaw), GameState.player_position + Vector3.UP * 0.1)
	player.global_position = xf.origin
	player.model.rotation.y = xf.basis.get_euler().y
	camera_rig.snap_behind(player.model.rotation.y)


func _respawn_transform() -> Transform3D:
	var l: Lantern = lanterns.get(GameState.last_lantern)
	if l == null:
		l = lanterns.get(&"courtyard_lantern")
	if l == null:
		for n in get_tree().get_nodes_in_group(&"lanterns"):
			if (n as Lantern).lantern_id == GameState.last_lantern:
				return (n as Lantern).spawn_transform()
		return Transform3D(Basis.IDENTITY, Vector3(0, 0.5, -5))
	return l.spawn_transform()


func _spawn_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	AICoordinator.clear()
	for d: Dictionary in level_info["enemies"]:
		var data := DataRegistry.enemy(d["data"])
		if data == null:
			push_error("GameWorld: unknown enemy data %s" % d["data"])
			continue
		var e := Enemy.new()
		var patrol: Array[Vector3] = []
		for p in d["patrol"]:
			patrol.append(p)
		e.setup(data, Transform3D(Basis(Vector3.UP, deg_to_rad(d["yaw"])), d["pos"]), patrol, d["id"])
		e.name = String(d["id"])
		add_child(e)
		enemies.append(e)


func _spawn_boss_arena() -> void:
	var b: Dictionary = level_info["boss"]
	if b.is_empty():
		return
	var data := DataRegistry.boss(b["data"])
	arena = BossArena.new()
	arena.setup(data, b["center"], b["radius"], b["spawn"], b["veil"], b["veil_width"])
	add_child(arena)


func _spawn_remnant() -> void:
	for n in get_tree().get_nodes_in_group(&"remnant"):
		n.queue_free()
	var pos := GameState.remnant_position()
	if pos == Vector3.INF:
		return
	var r := RemnantMarker.new()
	add_child(r)
	r.global_position = pos


func _build_reverb_zone() -> void:
	for z: Dictionary in level_info["zones"]:
		if not z.get("reverb", false):
			continue
		var a := Area3D.new()
		a.collision_layer = 0
		a.collision_mask = 0
		a.monitoring = false
		a.reverb_bus_enabled = true
		a.reverb_bus_name = &"CathedralReverb"
		a.reverb_bus_amount = 0.55
		a.reverb_bus_uniformity = 0.4
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		var aabb: AABB = z["aabb"]
		sh.size = aabb.size
		cs.shape = sh
		a.add_child(cs)
		add_child(a)
		a.global_position = aabb.get_center()


func _build_ui() -> void:
	hud = HUD.new()
	add_child(hud)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	lantern_menu = LanternMenu.new()
	add_child(lantern_menu)
	lantern_menu.closed.connect(_on_lantern_menu_closed)
	inventory_menu = InventoryMenu.new()
	add_child(inventory_menu)
	inventory_menu.equipment_changed.connect(_on_equipment_changed)
	EventBus.player_health_changed.emit(player.health.current, player.health.max_health)
	EventBus.player_stamina_changed.emit(player.stamina.current, player.stamina.max_stamina)
	EventBus.embers_changed.emit(GameState.embers)
	EventBus.flask_changed.emit(GameState.flask_charges, GameState.flask_max)


func _process(delta: float) -> void:
	_zone_timer -= delta
	if _zone_timer <= 0.0 and player:
		_zone_timer = 0.5
		_update_zone()
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0
	if player and not player.is_dead():
		GameState.player_position = player.global_position
		GameState.player_yaw = player.model_yaw()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("pause") and not lantern_menu.visible and not inventory_menu.visible:
		get_viewport().set_input_as_handled()
		pause_menu.toggle()
	elif event.is_action_pressed("inventory") and not lantern_menu.visible and player.state == Player.State.FREE:
		get_viewport().set_input_as_handled()
		inventory_menu.toggle()


func _update_zone() -> void:
	var p := player.global_position
	for z: Dictionary in level_info["zones"]:
		if (z["aabb"] as AABB).has_point(p):
			if z["name"] != _zone:
				_zone = z["name"]
				AudioManager.stop_all_ambience(2.0)
				AudioManager.set_ambience(z["ambience"], -6.0, 2.5)
				if weather:
					weather.set_outdoors(z.get("outdoors", false))
			return


func _on_hit_stop(duration: float) -> void:
	if not hitstop_enabled:
		return
	Engine.time_scale = 0.05
	_hitstop_until = Time.get_ticks_msec() + int(duration * 1000.0)


# ------------------------------------------------------------------ resting
func rest_at(l: Lantern) -> void:
	if player.state != Player.State.FREE:
		return
	GameState.last_lantern = l.lantern_id
	player.set_busy(true, &"kneel")
	player.health.revive(1.0)
	player.status.clear()
	GameState.refill_flasks()
	if GameState.inventory.count(&"ashen_vial") > 0:
		var n := GameState.inventory.count(&"ashen_vial")
		GameState.inventory.remove(&"ashen_vial", n)
		GameState.flask_max += n
		GameState.refill_flasks()
		EventBus.notification.emit("Ember Flask strengthened", "Charges: %d" % GameState.flask_max)
	_spawn_enemies()
	if arena:
		arena.reset_encounter()
	AudioManager.play_2d(&"lantern_kindle", -6.0)
	EventBus.lantern_rested.emit(l.lantern_id)
	SaveManager.save_game()
	lantern_menu.open(l)


func _on_lantern_menu_closed() -> void:
	player.apply_stats(true)
	player.set_busy(false)
	SaveManager.save_game()


func _on_equipment_changed() -> void:
	player.equip_weapon(GameState.equipped_weapon)
	player.apply_stats(false)
	player.refresh_appearance()


# ------------------------------------------------------------------ death
func _on_player_died() -> void:
	if _death_handling:
		return
	_death_handling = true
	GameState.drop_remnant(player.last_safe_position())
	await get_tree().create_timer(4.0, false).timeout
	await SceneRouter.fade_out(0.8)
	if arena:
		arena.reset_encounter()
	_spawn_enemies()
	_spawn_remnant()
	player.respawn_at(_respawn_transform())
	SaveManager.save_game()
	EventBus.boss_encounter_reset.emit()
	await get_tree().process_frame
	await SceneRouter.fade_in(0.8)
	_death_handling = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	GameState.session_active = false
