extends Node
## Dev tool: films the trailer's shots in the real game with Movie Maker (frame-exact 30 fps capture,
## independent of render speed). Shots are scripted cameras over real gameplay: the player's actual
## attacks, parries, dodges and charged heavies, enemy attacks and hit reactions, weather, VFX and
## the boss's own intro cinematic and phase change.
##
##   xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 \
##       --write-movie /tmp/trailer/<batch>/f.png res://tools/trailer_capture.tscn -- shot,shot,...
##
## Writes <movie dir>/shots.json: shot name -> [first drawn frame, last drawn frame]; PNG file
## numbers equal drawn-frame numbers (checked against the magenta "sync" frame).

const SHOT_ORDER: Array[String] = ["sync", "lantern", "towers", "nave", "bell", "hound_wake", "thrall_reveal",
	"keeper", "slash", "parry", "dodge", "storm", "slowmo", "veil", "calvaine", "phase2", "boss_attack"]

var world: GameWorld
var cam: Camera3D
var only: PackedStringArray = []
var out_dir := "/tmp/trailer/raw"
var shots := {}
var _shake := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "all":
		only = args[0].split(",")
	if Engine.get_write_movie_path() != "":
		out_dir = Engine.get_write_movie_path().get_base_dir()
	Settings.values["graphics_preset"] = "high"
	SaveManager.save_dir = "user://trailer_saves/"
	GameState.new_game()
	_run.call_deferred()


# ------------------------------------------------------------------ helpers
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _secs(t: float) -> void:
	await _frames(int(round(t * 30.0)))


func _now() -> int:
	return Engine.get_frames_drawn()


func _begin(_shot_name: String) -> int:
	return _now()


func _end(shot_name: String, start: int) -> void:
	shots[shot_name] = [start, _now()]
	print("SHOT ", shot_name, " frames ", start, "..", _now())


func _look(from: Vector3, at: Vector3, fov := 50.0) -> void:
	cam.global_position = from
	cam.look_at(at)
	cam.fov = fov
	cam.make_current()


## Eased dolly/crane between two framings over n frames. `track` makes the camera keep a node framed.
func _move(p0: Vector3, l0: Vector3, p1: Vector3, l1: Vector3, n: int, fov0 := 50.0, fov1 := 50.0, track: Node3D = null, track_off := Vector3.ZERO) -> void:
	for i in n:
		var t := smoothstep(0.0, 1.0, float(i) / max(n - 1, 1))
		var look := l0.lerp(l1, t)
		if track and is_instance_valid(track):
			look = track.global_position + track_off
		var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.05
		_shake = max(_shake - 0.06, 0.0)
		_look(p0.lerp(p1, t) + shake, look + shake * 0.5, lerp(fov0, fov1, t))
		await get_tree().process_frame


## Spawned the way the integration tests do: AI removed unless asked for, physics and combat live.
func _spawn(id: StringName, pos: Vector3, yaw: float, ai := false) -> Enemy:
	var e := Enemy.new()
	e.setup(DataRegistry.enemy(id), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos), [], &"trailer")
	world.add_child(e)
	if not ai and e.ai:
		e.ai.queue_free()
		e.ai = null
	world.enemies.append(e)
	return e


func _clear_enemies() -> void:
	for e in world.enemies:
		if is_instance_valid(e):
			e.queue_free()
	world.enemies.clear()
	AICoordinator.clear()


func _place_player(pos: Vector3, yaw_deg: float) -> void:
	var p := world.player
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.model.rotation.y = deg_to_rad(yaw_deg)
	p.debug_move_input = Vector2.ZERO


func _weather(kind: int, steps := 30) -> void:
	world.weather.auto_cycle = false
	world.weather.set_weather(kind)
	world.weather.set_outdoors(true)
	for i in steps:
		world.weather._process(1.0)


func _want(shot_name: String) -> bool:
	return only.is_empty() or only.has(shot_name) or shot_name == "sync"


## Offline-capture render settings: the look of "high" (shadows, SSAO, volumetric fog, glow) without
## the parts that cost most in software rendering (MSAA, SSR); 3D at 80% with FSR upscaling.
func _capture_quality() -> void:
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = 0.8
	for we in world.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		if env:
			env.ssr_enabled = false
	RenderingServer.environment_set_volumetric_fog_volume_size(64, 64)
	# shadow-map fill dominates software rendering: 4 cascades at 4096 is ~17M depth pixels a frame
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	vp.positional_shadow_atlas_size = 2048
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)


# ------------------------------------------------------------------ run
func _run() -> void:
	world = (load("res://scenes/main/game.tscn") as PackedScene).instantiate()
	add_child(world)
	await get_tree().process_frame
	world.hud.visible = false
	for bus in [&"Music", &"UI"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	_clear_enemies()
	if world.arena and world.arena.boss:
		world.arena.boss.visible = false
	cam = Camera3D.new()
	cam.near = 0.05
	world.add_child(cam)
	cam.make_current()
	_weather(WeatherController.Kind.ASH)
	world.player.use_debug_input = true
	await _frames(4)
	_capture_quality()
	await _frames(12)
	for s in SHOT_ORDER:
		if _want(s):
			_clear_enemies()
			Engine.time_scale = 1.0
			world.player.debug_charge_time = 0.0
			_place_player(Vector3(9, 0.1, -12), 0)
			cam.make_current()
			await _frames(3)
			await call("_shot_" + s)
	Engine.time_scale = 1.0
	var f := FileAccess.open(out_dir.path_join("shots.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(shots, " "))
	f.close()
	print("TRAILER CAPTURE DONE ", shots.size(), " shots")
	AudioManager.quit_game()


# ------------------------------------------------------------------ act 1: the silent city
## A fully magenta frame: maps drawn-frame numbers onto movie frame files.
func _shot_sync() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var rect := ColorRect.new()
	rect.color = Color(1, 0, 1)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	add_child(layer)
	var s := _begin("sync")
	await _frames(1)
	_end("sync", s)
	layer.queue_free()
	await _frames(2)


func _shot_lantern() -> void:
	var l := Vector3(0, 1.2, -3.0)
	var p0 := l + Vector3(1.3, 0.45, 2.1)
	_look(p0, l, 40)
	await _frames(8)
	var s := _begin("lantern")
	await _move(p0, l, l + Vector3(0.85, 0.25, 1.35), l + Vector3(0, 0.02, 0), 126, 40, 36)
	_end("lantern", s)


func _shot_towers() -> void:
	var p0 := Vector3(-1.5, 0.6, -4.0)
	_look(p0, Vector3(0, 5, -32), 55)
	await _frames(8)
	var s := _begin("towers")
	await _move(p0, Vector3(0, 5, -32), Vector3(1.0, 2.6, -11.0), Vector3(0, 19, -32), 140, 55, 60)
	_end("towers", s)


func _shot_nave() -> void:
	_spawn(&"thrall_vanguard", Vector3(0, 0, -56), 180)
	var p0 := Vector3(-0.6, 1.5, -37.5)
	_look(p0, Vector3(0, 2.6, -60), 52)
	await _frames(10)
	var s := _begin("nave")
	await _move(p0, Vector3(0, 2.6, -60), Vector3(0.4, 2.3, -45.5), Vector3(0, 1.9, -56), 110, 52, 46)
	_end("nave", s)


func _shot_bell() -> void:
	var p0 := Vector3(5.5, 7.0, -92.0)
	var bell := Vector3(-4, 4.5, -121)
	_look(p0, bell, 50)
	await _frames(10)
	var s := _begin("bell")
	await _move(p0, bell, Vector3(1.5, 5.6, -100.0), bell + Vector3(0, -0.5, 0), 80, 50, 44)
	_end("bell", s)


# ------------------------------------------------------------------ act 2: the dead
func _shot_hound_wake() -> void:
	_place_player(Vector3(-3.0, 0.1, -7.0), 200)   # off-camera: the keeper's embers light the scene
	var h := _spawn(&"tallow_hound", Vector3(-7.5, 0, -15.5), 150)
	h.rig.play(&"dormant", true)
	var head := func() -> Vector3: return (h.rig.joints[&"Head"] as Node3D).global_position
	var p0 := Vector3(-4.2, 0.45, -9.5)
	_look(p0, h.global_position + Vector3(0, 0.3, 0), 48)
	await _frames(12)
	var s := _begin("hound_wake")
	await _move(p0, h.global_position + Vector3(0, 0.3, 0), Vector3(-5.6, 0.55, -12.2), h.global_position + Vector3(0, 0.35, 0), 60, 48, 44)
	h.rig.play(&"howl", true)
	AudioManager.play_3d(&"hound_howl", head.call(), 4.0)
	_shake = 0.5
	await _move(Vector3(-5.6, 0.55, -12.2), h.global_position + Vector3(0, 0.6, 0), Vector3(-6.0, 0.5, -13.0), h.global_position + Vector3(0, 0.9, 0), 55, 44, 40)
	h.rig.play(h.all_attacks()[1].anim_name(), true)   # the lunge, straight at the lens
	AudioManager.play_3d(&"hound_snarl", head.call(), 4.0)
	await _move(Vector3(-6.0, 0.5, -13.0), head.call(), Vector3(-6.3, 0.6, -13.6), head.call(), 40, 40, 34)
	_end("hound_wake", s)


func _shot_thrall_reveal() -> void:
	_place_player(Vector3(-2.0, 0.1, -20.6), 0)    # just behind the camera, facing the thrall
	var t := _spawn(&"hollow_thrall", Vector3(-2.2, 0, -25.4), 180)
	var head := func() -> Vector3: return (t.rig.joints[&"Head"] as Node3D).global_position
	var p0 := Vector3(-1.5, 0.55, -21.6)
	_look(p0, Vector3(-2.2, 1.6, -25.4), 46)
	await _frames(15)
	var s := _begin("thrall_reveal")
	await _move(p0, head.call(), Vector3(-1.9, 0.9, -23.2), head.call(), 70, 46, 40)
	t.rig.play(t.all_attacks()[0].anim_name(), true)
	AudioManager.play_3d(&"enemy_grunt_1", head.call(), 3.0)
	await _move(Vector3(-1.9, 0.9, -23.2), head.call(), Vector3(-2.0, 1.1, -23.6), head.call() + Vector3(0, 0.2, 0), 40, 40, 36)
	_end("thrall_reveal", s)


func _shot_keeper() -> void:
	var p := world.player
	_place_player(Vector3(0, 0.1, -23.0), 180)
	p.debug_move_input = Vector2(0, 0.42)          # walks toward the lens, gatehouse behind
	await _frames(20)
	var s := _begin("keeper")
	var cam_z0 := p.global_position.z + 4.2
	await _move(Vector3(0.9, 0.75, cam_z0), p.global_position + Vector3(0, 1.4, 0),
		Vector3(0.7, 0.95, cam_z0 + 3.0), p.global_position + Vector3(0, 1.5, 0), 135, 40, 34, p, Vector3(0, 1.45, 0))
	p.debug_move_input = Vector2.ZERO
	_end("keeper", s)


# ------------------------------------------------------------------ act 3: combat
func _duel(enemy: StringName, dist: float, pos := Vector3(0, 0.1, -12.0)) -> Enemy:
	_place_player(pos, 0)
	var e := _spawn(enemy, pos + Vector3(0, -0.1, -dist), 180)
	await _secs(0.4)
	return e


func _shot_slash() -> void:
	var p := world.player
	var e := await _duel(&"hollow_thrall", 1.6)
	var mid := p.global_position.lerp(e.global_position, 0.5) + Vector3(0, 1.1, 0)
	_look(mid + Vector3(2.6, 0.2, 0.6), mid, 50)
	var s := _begin("slash")
	p.try_light_attack()
	await _move(mid + Vector3(2.6, 0.2, 0.6), mid, mid + Vector3(2.2, 0.0, 0.2), mid, 14, 50, 48)
	_shake = 0.6
	await _move(mid + Vector3(2.2, 0.0, 0.2), mid, mid + Vector3(2.1, 0.0, 0.0), mid, 6, 48, 48)
	p.try_light_attack()
	await _move(mid + Vector3(2.1, 0.0, 0.0), mid, mid + Vector3(1.8, -0.1, -0.3), mid, 22, 48, 46)
	_shake = 0.7
	await _move(mid + Vector3(1.8, -0.1, -0.3), mid, mid + Vector3(1.7, -0.15, -0.4), mid, 30, 46, 45)
	_end("slash", s)


func _shot_parry() -> void:
	var p := world.player
	var e := await _duel(&"hollow_thrall", 1.5)
	var a := e.attack_by_id(&"th_slash")
	var mid := p.global_position.lerp(e.global_position, 0.5) + Vector3(0, 1.1, 0)
	_look(mid + Vector3(-2.3, 0.3, 0.9), mid, 48)
	var s := _begin("parry")
	e.start_attack(a)
	await _move(mid + Vector3(-2.3, 0.3, 0.9), mid, mid + Vector3(-2.0, 0.2, 0.6), mid, int((a.startup - 0.1) * 30.0), 48, 46)
	p.try_parry()
	_shake = 0.6
	await _move(mid + Vector3(-2.0, 0.2, 0.6), mid, mid + Vector3(-1.9, 0.15, 0.5), mid, 21, 46, 44)
	p.try_light_attack()                           # riposte
	await _move(mid + Vector3(-1.9, 0.15, 0.5), mid, mid + Vector3(-1.6, 0.0, 0.2), mid, 16, 44, 40)
	_shake = 0.9
	await _move(mid + Vector3(-1.6, 0.0, 0.2), mid, mid + Vector3(-1.5, -0.05, 0.1), mid, 30, 40, 40)
	_end("parry", s)


func _shot_dodge() -> void:
	var p := world.player
	_place_player(Vector3(0, 0.1, -10.0), 0)
	var h := _spawn(&"tallow_hound", Vector3(0, 0, -15.0), 180)
	await _secs(0.4)
	var lunge := h.attack_by_id(&"hd_lunge")
	var c0 := Vector3(3.4, 0.7, -11.0)
	_look(c0, Vector3(0, 0.7, -12.6), 52)
	var s := _begin("dodge")
	h.start_attack(lunge)
	await _move(c0, Vector3(0, 0.7, -12.6), c0 + Vector3(-0.3, 0, -0.4), Vector3(0, 0.7, -11.8), int(lunge.startup * 0.8 * 30.0), 52, 50)
	p.debug_move_input = Vector2(-1, 0)
	p.try_dodge()
	await _move(c0 + Vector3(-0.3, 0, -0.4), Vector3(0, 0.7, -11.8), c0 + Vector3(-0.5, 0.05, -0.7), Vector3(-0.8, 0.7, -11.0), 40, 50, 48)
	p.debug_move_input = Vector2.ZERO
	await _secs(0.3)
	_end("dodge", s)


func _shot_storm() -> void:
	var p := world.player
	_weather(WeatherController.Kind.STORM, 40)
	var e := await _duel(&"hollow_thrall", 1.7, Vector3(-1.0, 0.1, -9.0))
	var mid := p.global_position.lerp(e.global_position, 0.5) + Vector3(0, 1.0, 0)
	_look(mid + Vector3(3.6, 0.9, 2.2), mid, 55)
	var s := _begin("storm")
	await _move(mid + Vector3(3.6, 0.9, 2.2), mid, mid + Vector3(3.2, 0.7, 1.8), mid, 14, 55, 54)
	p.try_heavy_attack()
	await _move(mid + Vector3(3.2, 0.7, 1.8), mid, mid + Vector3(3.0, 0.6, 1.6), mid, 16, 54, 53)
	world.weather.strike()
	_shake = 0.5
	await _move(mid + Vector3(3.0, 0.6, 1.6), mid, mid + Vector3(2.7, 0.5, 1.3), mid, 60, 53, 50)
	_end("storm", s)
	_weather(WeatherController.Kind.ASH, 40)


func _shot_slowmo() -> void:
	var p := world.player
	var e := await _duel(&"hollow_thrall", 1.9)
	p.debug_charge_time = 0.9
	var mid := p.global_position.lerp(e.global_position, 0.55) + Vector3(0, 1.1, 0)
	_look(mid + Vector3(-1.2, 0.4, 2.4), mid, 50)
	p.try_heavy_attack()
	await _secs(0.75)                              # gathering the charge
	var s := _begin("slowmo")
	await _move(mid + Vector3(-1.2, 0.4, 2.4), mid, mid + Vector3(-1.9, 0.2, 1.8), mid, 20, 50, 46)
	Engine.time_scale = 0.3
	await _move(mid + Vector3(-1.9, 0.2, 1.8), mid, mid + Vector3(-2.3, -0.1, 0.2), mid, 62, 46, 40)
	_shake = 0.8
	Engine.time_scale = 1.0
	await _move(mid + Vector3(-2.3, -0.1, 0.2), mid, mid + Vector3(-2.4, -0.15, 0.0), mid, 26, 40, 40)
	_end("slowmo", s)


# ------------------------------------------------------------------ act 4: the Warden
func _shot_veil() -> void:
	var p := world.player
	_place_player(Vector3(0, 4.15, -80.8), 0)
	await _secs(0.3)
	p.debug_move_input = Vector2(0, -0.42)
	var veil := Vector3(0, 5.6, -85.3)
	_look(p.global_position + Vector3(0.9, 1.7, 2.6), veil, 50)
	var s := _begin("veil")
	await _move(p.global_position + Vector3(0.9, 1.7, 2.6), veil, Vector3(0.6, 5.6, -80.6), veil, 85, 50, 44)
	p.debug_move_input = Vector2.ZERO
	_end("veil", s)


func _shot_calvaine() -> void:
	var p := world.player
	world.arena.boss.visible = true
	_place_player(Vector3(0, 4.15, -88.5), 0)
	await _secs(0.2)
	var s := _begin("calvaine")
	world.arena.begin_fight(p)
	await _secs(4.6)                               # the arena's own intro camera, roar and all
	_end("calvaine", s)


func _shot_phase2() -> void:
	var boss: Boss = world.arena.boss
	if not boss.visible:                           # shot run on its own: start the fight first
		boss.visible = true
		_place_player(Vector3(0, 4.15, -88.5), 0)
		world.arena.begin_fight(world.player)
		await _secs(4.8)
	_place_player(boss.global_position + Vector3(0, 0, 6.5), 180)
	var b := boss.global_position
	_look(b + Vector3(2.6, 0.6, 4.2), b + Vector3(0, 3.0, 0), 50)
	await _frames(4)
	var s := _begin("phase2")
	await _move(b + Vector3(2.6, 0.6, 4.2), b + Vector3(0, 3.0, 0), b + Vector3(2.2, 0.4, 3.6), b + Vector3(0, 3.2, 0), 12, 50, 49)
	boss.health.apply_damage(boss.health.max_health * 0.52)
	_shake = 0.7
	await _move(b + Vector3(2.2, 0.4, 3.6), b + Vector3(0, 3.2, 0), b + Vector3(1.6, 0.3, 2.9), b + Vector3(0, 3.4, 0), 100, 49, 44)
	_end("phase2", s)


func _shot_boss_attack() -> void:
	var boss: Boss = world.arena.boss
	if not boss.visible:
		boss.visible = true
		_place_player(Vector3(0, 4.15, -88.5), 0)
		world.arena.begin_fight(world.player)
		await _secs(4.8)
	var p := world.player
	_place_player(boss.global_position + Vector3(0, 0, 3.4), 180)
	var best: AttackData = null
	for a: AttackData in boss.all_attacks():
		if best == null or a.startup > best.startup:
			best = a
	var mid := p.global_position.lerp(boss.global_position, 0.5) + Vector3(0, 1.6, 0)
	_look(mid + Vector3(6.0, 1.0, 1.5), mid, 55)
	await _frames(4)
	var s := _begin("boss_attack")
	boss.start_attack(best)
	await _move(mid + Vector3(6.0, 1.0, 1.5), mid, mid + Vector3(5.2, 0.6, 1.0), mid, int(best.startup * 30.0) + 6, 55, 50)
	_shake = 1.0
	await _move(mid + Vector3(5.2, 0.6, 1.0), mid, mid + Vector3(5.0, 0.5, 0.9), mid, 24, 50, 50)
	_end("boss_attack", s)
