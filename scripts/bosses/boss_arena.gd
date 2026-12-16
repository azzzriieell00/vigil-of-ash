class_name BossArena
extends Node3D
## Owns a boss encounter: the Ash Veil entrance, intro cinematic, music,
## encounter reset on player death, and the reward/aftermath on victory.

signal fight_started
signal fight_won

var boss_data: BossData
var boss: Boss
var center := Vector3.ZERO
var radius := 15.0
var veil_position := Vector3.ZERO
var veil_width := 5.0
var veil: FogVeil
var boss_spawn: Transform3D
var fight_active := false
var _cine_cam: Camera3D
var _skip_requested := false


func setup(data: BossData, arena_center: Vector3, arena_radius: float, spawn: Transform3D, veil_pos: Vector3, veil_w: float) -> void:
	boss_data = data
	center = arena_center
	radius = arena_radius
	boss_spawn = spawn
	veil_position = veil_pos
	veil_width = veil_w
	name = "BossArena_" + String(data.id)


func _ready() -> void:
	if GameState.has_flag(boss_data.defeated_flag):
		_spawn_aftermath()
		return
	veil = FogVeil.new()
	veil.arena = self
	veil.width = veil_width
	add_child(veil)
	veil.global_position = veil_position
	_spawn_boss()


func _spawn_boss() -> void:
	boss = Boss.new()
	boss.setup(boss_data, boss_spawn, [], boss_data.id)
	boss.arena_center = center
	boss.arena_radius = radius
	get_parent().add_child.call_deferred(boss)
	await get_tree().process_frame
	await get_tree().process_frame
	boss.rig.play(&"kneel")
	boss.defeated.connect(_on_boss_defeated)


func _unhandled_input(event: InputEvent) -> void:
	if _cine_cam and (event.is_action_pressed("interact") or event.is_action_pressed("pause")):
		_skip_requested = true
		get_viewport().set_input_as_handled()


## Called by the veil once the player has stepped through.
func begin_fight(player: Player) -> void:
	if fight_active or boss == null:
		return
	fight_active = true
	veil.seal()
	player.refresh_prompt()  # the veil's prompt must disappear once sealed
	fight_started.emit()
	var first_time := not GameState.has_flag(&"seen_intro_" + String(boss_data.id))
	GameState.set_flag(&"seen_intro_" + String(boss_data.id))
	if first_time:
		await _intro_cinematic(player)
	else:
		boss.rig.play(&"roar", true)
		AudioManager.play_3d(&"boss_roar", boss.global_position + Vector3.UP * 3.0, 4.0)
		await get_tree().create_timer(0.8, false).timeout
	if not fight_active:
		return
	player.set_busy(false)
	boss.start_encounter()
	boss.rig.play(&"loco")
	AudioManager.play_music(&"boss_phase1", 1.0)
	if player.camera_rig:
		player.camera_rig.set_lock(boss)


func _intro_cinematic(player: Player) -> void:
	_skip_requested = false
	EventBus.cinematic_mode.emit(true)
	_cine_cam = Camera3D.new()
	_cine_cam.fov = 50.0
	get_parent().add_child(_cine_cam)
	var bpos := boss.global_position
	var fwd := boss.forward()
	var side := fwd.cross(Vector3.UP)
	_cine_cam.global_position = bpos + fwd * 3.0 + side * 2.0 + Vector3.UP * 0.8
	_cine_cam.look_at(bpos + Vector3.UP * 3.5)
	_cine_cam.current = true
	AudioManager.play_music(&"", 0.5)
	AudioManager.play_3d(&"bell_toll", bpos + Vector3.UP * 6.0, 6.0, 0.0)
	var end_pos := bpos + fwd * 9.0 - side * 1.5 + Vector3.UP * 2.2
	var t := create_tween()
	t.tween_property(_cine_cam, "global_position", end_pos, 4.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var steps := [[1.4, func(): boss.rig.play(&"loco")],
		[2.2, func(): boss.rig.play(&"roar", true); AudioManager.play_3d(&"boss_roar", bpos + Vector3.UP * 3.0, 6.0); EventBus.camera_shake.emit(0.5)],
		[2.4, func(): EventBus.subtitle.emit("Calvaine", boss_data.intro_line, 4.0)],
		[3.0, func(): EventBus.banner.emit(boss_data.display_name.to_upper(), Color(0.95, 0.85, 0.7))]]
	var elapsed := 0.0
	var idx := 0
	while elapsed < 5.2 and not _skip_requested:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if idx < steps.size() and elapsed >= steps[idx][0]:
			steps[idx][1].call()
			idx += 1
		_cine_cam.look_at(boss.global_position + Vector3.UP * 3.2)
	t.kill()
	_cine_cam.queue_free()
	_cine_cam = null
	if player.camera_rig:
		player.camera_rig.camera.current = true
		player.camera_rig.snap_behind(player.model_yaw())
	EventBus.cinematic_mode.emit(false)


## Player died mid-fight: put everything back.
func reset_encounter() -> void:
	if boss == null or GameState.has_flag(boss_data.defeated_flag):
		return
	fight_active = false
	boss.reset_to_home()
	boss.global_transform = Transform3D(Basis.IDENTITY, boss_spawn.origin)
	boss.model.rotation.y = boss_spawn.basis.get_euler().y
	boss.rig.play(&"kneel")
	veil.unseal()
	AudioManager.play_music(&"explore_theme", 2.0)
	EventBus.boss_encounter_reset.emit()


func _on_boss_defeated() -> void:
	fight_active = false
	EventBus.banner.emit("THE BELL FALLS SILENT", Color(1.0, 0.75, 0.4))
	fight_won.emit()
	await get_tree().create_timer(3.0, false).timeout
	if veil:
		veil.dissolve()
	_spawn_aftermath()
	var item := DataRegistry.item(boss_data.reward_item)
	if item:
		EventBus.notification.emit(item.display_name, "Obtained")
	SaveManager.save_game()


func _spawn_aftermath() -> void:
	if get_tree().get_nodes_in_group(&"lanterns").any(func(l): return l.lantern_id == &"belfry_lantern"):
		return
	var lantern := Lantern.new()
	lantern.setup(&"belfry_lantern", "Belfry Lantern")
	add_child(lantern)
	lantern.global_position = center + Vector3(0, 0, 4.0)
	lantern.rested.connect(func(l): get_parent().rest_at(l))


func is_player_inside(p: Vector3) -> bool:
	var off := p - center
	off.y = 0
	return off.length() < radius + 0.5
