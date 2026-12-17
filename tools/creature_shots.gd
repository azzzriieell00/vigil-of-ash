extends Node
## Dev tool: visual acceptance captures for an enemy in the real level -- close-up, gameplay
## distance, long distance, outdoor ash / storm / torch-lit interior lighting, animation frames
## and a combat exchange.
##   xvfb-run godot --path . --resolution 1280x720 res://tools/creature_shots.tscn -- <out_dir> [enemy_id] [preset] [sections]
## sections: comma list of views,anim,storm,interior,combat (default: all)

var out_dir := "/tmp/creature"
var enemy_id: StringName = &"tallow_hound"
var world: GameWorld
var cam: Camera3D
var sections := "views,anim,storm,interior,combat"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		enemy_id = StringName(args[1])
	DirAccess.make_dir_recursive_absolute(out_dir)
	Settings.values["graphics_preset"] = args[2] if args.size() > 2 else "high"
	if args.size() > 3:
		sections = args[3]
	SaveManager.save_dir = "user://tour_saves/"
	GameState.new_game()
	_run.call_deferred()


func _shot(shot_name: String, frames := 20) -> void:
	for i in frames:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("shot ", shot_name)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _spawn(pos: Vector3, yaw: float, frozen := true) -> Enemy:
	var e := Enemy.new()
	e.setup(DataRegistry.enemy(enemy_id), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos), [], &"shot")
	world.add_child(e)
	if frozen:
		e.set_physics_process(false)
	return e


func _look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov
	cam.make_current()


func _orbit(target: Vector3, yaw_deg: float, pitch_deg: float, dist: float, fov := 50.0) -> void:
	var y := deg_to_rad(yaw_deg)
	var p := deg_to_rad(pitch_deg)
	_look(target + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * dist, target, fov)


## World yaw (degrees, _orbit convention) of the direction the enemy faces.
func _front_yaw(e: Enemy) -> float:
	var f := e.forward()
	return rad_to_deg(atan2(f.x, f.z))


func _run() -> void:
	world = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	add_child(world)
	world.hitstop_enabled = false
	await get_tree().process_frame
	for e in world.enemies:
		e.queue_free()
	world.enemies.clear()
	cam = Camera3D.new()
	world.add_child(cam)
	world.weather.auto_cycle = false
	world.weather.set_weather(WeatherController.Kind.ASH)
	for i in 40:
		world.weather._process(1.0)
	world.player.global_position = Vector3(8, 0.1, -3)

	if sections.contains("views") or sections.contains("anim"):
		await _views_and_anim()
	if sections.contains("storm"):
		await _storm()
	if sections.contains("interior"):
		await _interior()
	if sections.contains("combat"):
		await _combat()
	get_tree().quit()


func _views_and_anim() -> void:
	# --- outdoors (ash), standing: close-up, body, gameplay distance, far
	var h := _spawn(Vector3(-3, 0, -12), 0)   # facing the gatehouse braziers
	await _wait(0.6)
	var head: Vector3 = (h.rig.joints[&"Head"] as Node3D).global_position
	var chest: Vector3 = (h.rig.joints[&"Chest"] as Node3D).global_position
	var mid: Vector3 = (h.rig.joints[&"Spine"] as Node3D).global_position
	var front := _front_yaw(h)
	var size := head.y - h.global_position.y          # scale framing to the enemy's height
	# as in a real encounter: the keeper stands facing it (their ember inscriptions light the scene)
	var p := world.player
	p.global_position = h.global_position + h.forward() * 2.4 + Vector3.UP * 0.1
	p.model.rotation.y = atan2(h.forward().x, h.forward().z)
	await _wait(0.3)
	_orbit(head + Vector3(0, 0.02, 0), front + 35, 6, 0.3 + size * 0.45, 45)
	await _shot("c1_closeup_head")
	_orbit(chest, front + 55, 10, 0.5 + size * 0.9, 45)
	await _shot("c2_closeup_body")
	_orbit(mid + Vector3(0, 0.6, 0), front + 40, 12, 4.0, 60)
	await _shot("c3_gameplay_distance")
	_orbit(mid, front + 30, 10, 15.0, 55)
	await _shot("c4_long_distance")

	# --- animation: trot cycle and a bite, frozen AI, rig driven directly
	_orbit(mid + Vector3(0, -0.1, 0), 90, 6, 3.4, 50)
	h.rig.set_locomotion(Vector2(0, 1.0))
	await _wait(0.4)
	for i in 4:
		await _shot("a%d_run" % i, 1)
		await _wait(0.12)
	h.rig.set_locomotion(Vector2.ZERO)
	await _wait(0.5)
	var bite: AttackData = h.all_attacks()[0]
	h.rig.play(bite.anim_name(), true)
	await _wait(bite.startup * 0.9)
	await _shot("a4_attack_windup", 1)
	await _wait(bite.startup * 0.1 + bite.active * 0.6)
	await _shot("a5_attack_strike", 1)
	h.queue_free()


func _storm() -> void:
	# --- storm: soaked, lightning
	world.weather.set_weather(WeatherController.Kind.STORM)
	world.weather.set_outdoors(true)
	for i in 30:
		world.weather._process(1.0)
	var hs := _spawn(Vector3(-3, 0, -12), 200)
	await _wait(0.5)
	_orbit((hs.rig.joints[&"Spine"] as Node3D).global_position + Vector3(0, 0.3, 0), 150, 10, 3.2, 55)
	await _shot("l1_storm", 12)
	world.weather.strike()
	await _shot("l2_storm_lightning", 3)
	hs.queue_free()


func _interior() -> void:
	# --- torch-lit interior: the nave
	world.weather.set_outdoors(false)
	var hn := _spawn(Vector3(0, 0, -44), 200)
	await _wait(0.5)
	_orbit((hn.rig.joints[&"Spine"] as Node3D).global_position + Vector3(0, 0.25, 0), 160, 8, 3.0, 55)
	await _shot("l3_nave_interior", 30)
	hn.queue_free()


func _combat() -> void:
	# --- combat: live AI against the player, framed from the side
	world.weather.set_weather(WeatherController.Kind.ASH)
	world.weather.set_outdoors(true)
	var p := world.player
	p.global_position = Vector3(-1, 0.1, -9)
	p.model.rotation.y = 0.0
	var hc := _spawn(Vector3(-1, 0, -12.6), 180, false)
	await _wait(1.0)
	var mid := (p.global_position + hc.global_position) * 0.5
	_orbit(mid + Vector3(0, 0.75, 0), 80, 8, 4.4, 55)
	await _shot("k1_combat_engage", 1)
	var bite: AttackData = hc.all_attacks()[0]
	if hc.can_act():
		hc.start_attack(bite)
	await _wait(bite.startup + bite.active * 0.5)
	await _shot("k2_hound_bites", 1)
	await _wait(0.8)
	var a: AttackData = p.weapon.light_combo[0]
	p.rig.play(a.anim_name(), true)
	await _wait(a.startup + a.active * 0.5)
	if is_instance_valid(hc):
		hc.receive_hit(p.build_damage_info(a))
	await _shot("k3_player_strikes", 2)
