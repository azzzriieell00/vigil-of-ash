class_name HUD
extends CanvasLayer
## In-game overlay: vitals, quick items, embers, boss bar, lock-on reticle,
## prompts, item notifications, banners, subtitles, death screen, letterbox.

var hp_bar: StatBar
var st_bar: StatBar
var burn_bar: StatBar
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: StatBar
var boss_dmg: Label
var embers_label: Label
var flask_label: Label
var weapon_label: Label
var prompt_label: Label
var notif_box: PanelContainer
var notif_title: Label
var notif_sub: Label
var banner_label: Label
var subtitle_label: Label
var death_label: Label
var reticle: Control
var fps_label: Label
var letterbox_top: ColorRect
var letterbox_bottom: ColorRect
var lock_target: Node3D
var _boss_damage_acc := 0.0
var _boss_damage_timer := 0.0
var _root: Control


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.theme()
	add_child(_root)
	_build_vitals()
	_build_corners()
	_build_boss()
	_build_center()
	_connect()


func _build_vitals() -> void:
	var v := VBoxContainer.new()
	v.position = Vector2(40, 36)
	v.add_theme_constant_override("separation", 6)
	_root.add_child(v)
	hp_bar = StatBar.new()
	hp_bar.custom_minimum_size = Vector2(250, 16)
	hp_bar.fill_color = UITheme.BLOOD
	v.add_child(hp_bar)
	st_bar = StatBar.new()
	st_bar.custom_minimum_size = Vector2(200, 11)
	st_bar.fill_color = UITheme.STAMINA
	st_bar.trail_color = Color(0.7, 0.75, 0.5)
	st_bar.px_per_point = 2.3
	v.add_child(st_bar)
	burn_bar = StatBar.new()
	burn_bar.custom_minimum_size = Vector2(120, 6)
	burn_bar.fixed_width = 120
	burn_bar.fill_color = Color(1.0, 0.45, 0.1)
	burn_bar.visible = false
	v.add_child(burn_bar)


func _build_corners() -> void:
	var bl := VBoxContainer.new()
	bl.anchor_top = 1.0
	bl.anchor_bottom = 1.0
	bl.offset_left = 40
	bl.offset_top = -120
	_root.add_child(bl)
	flask_label = UITheme.label("Ember Flask  4", 22, UITheme.GOLD, true)
	bl.add_child(flask_label)
	weapon_label = UITheme.label("", 20, UITheme.TEXT_DIM)
	bl.add_child(weapon_label)
	embers_label = UITheme.label("0", 30, UITheme.TEXT, true)
	embers_label.anchor_left = 1.0
	embers_label.anchor_right = 1.0
	embers_label.anchor_top = 1.0
	embers_label.anchor_bottom = 1.0
	embers_label.offset_left = -260
	embers_label.offset_right = -40
	embers_label.offset_top = -80
	embers_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_root.add_child(embers_label)
	fps_label = UITheme.label("", 16, UITheme.TEXT_DIM)
	fps_label.anchor_left = 1.0
	fps_label.anchor_right = 1.0
	fps_label.offset_left = -160
	fps_label.offset_top = 16
	_root.add_child(fps_label)


func _build_boss() -> void:
	boss_box = VBoxContainer.new()
	boss_box.anchor_left = 0.5
	boss_box.anchor_right = 0.5
	boss_box.anchor_top = 1.0
	boss_box.anchor_bottom = 1.0
	boss_box.offset_left = -460
	boss_box.offset_right = 460
	boss_box.offset_top = -150
	boss_box.visible = false
	_root.add_child(boss_box)
	var row := HBoxContainer.new()
	boss_box.add_child(row)
	boss_name = UITheme.label("", 24, UITheme.TEXT, true)
	boss_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(boss_name)
	boss_dmg = UITheme.label("", 22, UITheme.TEXT_DIM)
	row.add_child(boss_dmg)
	boss_bar = StatBar.new()
	boss_bar.fixed_width = 920
	boss_bar.custom_minimum_size = Vector2(920, 14)
	boss_bar.fill_color = Color(0.55, 0.08, 0.06)
	boss_box.add_child(boss_bar)


func _build_center() -> void:
	prompt_label = UITheme.label("", 24, UITheme.TEXT)
	_center_h(prompt_label, -230)
	notif_box = PanelContainer.new()
	notif_box.anchor_left = 0.5
	notif_box.anchor_right = 0.5
	notif_box.offset_left = -260
	notif_box.offset_right = 260
	notif_box.offset_top = 90
	notif_box.modulate.a = 0.0
	_root.add_child(notif_box)
	var nv := VBoxContainer.new()
	notif_box.add_child(nv)
	notif_title = UITheme.label("", 26, UITheme.GOLD, true)
	notif_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(notif_title)
	notif_sub = UITheme.label("", 18, UITheme.TEXT_DIM)
	notif_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nv.add_child(notif_sub)
	banner_label = UITheme.label("", 64, UITheme.GOLD, true)
	banner_label.set_anchors_preset(Control.PRESET_CENTER)
	banner_label.anchor_left = 0.0
	banner_label.anchor_right = 1.0
	banner_label.offset_top = -60
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.modulate.a = 0.0
	_root.add_child(banner_label)
	subtitle_label = UITheme.label("", 24, UITheme.TEXT)
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.anchor_left = 0.2
	subtitle_label.anchor_right = 0.8
	subtitle_label.anchor_top = 1.0
	subtitle_label.anchor_bottom = 1.0
	subtitle_label.offset_top = -330
	subtitle_label.offset_bottom = -170
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	subtitle_label.add_theme_color_override("font_outline_color", Color.BLACK)
	subtitle_label.add_theme_constant_override("outline_size", 6)
	_root.add_child(subtitle_label)
	death_label = UITheme.label("EXTINGUISHED", 92, Color(0.75, 0.2, 0.12), true)
	death_label.set_anchors_preset(Control.PRESET_CENTER)
	death_label.anchor_left = 0.0
	death_label.anchor_right = 1.0
	death_label.offset_top = -70
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.modulate.a = 0.0
	_root.add_child(death_label)
	reticle = Control.new()
	reticle.custom_minimum_size = Vector2(16, 16)
	reticle.draw.connect(func():
		var c := Vector2(8, 8)
		reticle.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6), c + Vector2(-6, 0)]), Color(1, 0.95, 0.85, 0.9)))
	reticle.visible = false
	_root.add_child(reticle)
	letterbox_top = ColorRect.new()
	letterbox_top.color = Color.BLACK
	letterbox_top.anchor_right = 1.0
	letterbox_top.offset_bottom = 0
	_root.add_child(letterbox_top)
	letterbox_bottom = ColorRect.new()
	letterbox_bottom.color = Color.BLACK
	letterbox_bottom.anchor_top = 1.0
	letterbox_bottom.anchor_right = 1.0
	letterbox_bottom.anchor_bottom = 1.0
	letterbox_bottom.offset_top = 0
	_root.add_child(letterbox_bottom)


func _center_h(c: Label, from_bottom: float) -> void:
	c.anchor_left = 0.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_top = from_bottom
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(c)


## Bound methods (not lambdas): Godot auto-disconnects them when the HUD is freed,
## so the global EventBus never calls into a dead HUD.
func _connect() -> void:
	EventBus.player_health_changed.connect(hp_bar.set_values)
	EventBus.player_stamina_changed.connect(st_bar.set_values)
	EventBus.status_buildup_changed.connect(_on_status)
	EventBus.embers_changed.connect(_on_embers)
	EventBus.flask_changed.connect(_on_flask)
	EventBus.interaction_prompt.connect(_on_prompt)
	EventBus.notification.connect(show_notification)
	EventBus.banner.connect(show_banner)
	EventBus.subtitle.connect(show_subtitle)
	EventBus.lock_on_changed.connect(_on_lock)
	EventBus.boss_encounter_started.connect(_on_boss_started)
	EventBus.boss_health_changed.connect(boss_bar.set_values)
	EventBus.boss_encounter_reset.connect(_hide_boss)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_respawned.connect(_on_respawned)
	EventBus.cinematic_mode.connect(_letterbox)


func _on_status(_s: StringName, v: float, m: float) -> void:
	burn_bar.visible = v > 0.0
	burn_bar.set_values(v, m)


func _on_embers(a: int) -> void:
	embers_label.text = "%d" % a


func _on_flask(c: int, _m: int) -> void:
	flask_label.text = "Ember Flask  %d" % c


func _on_prompt(t: String) -> void:
	prompt_label.text = ("[E]  " + t) if t != "" else ""


func _on_lock(t: Node3D) -> void:
	lock_target = t


func _on_boss_started(_b: Node, nm: String) -> void:
	boss_name.text = nm
	boss_box.visible = true
	_boss_damage_acc = 0.0
	boss_dmg.text = ""


func _hide_boss() -> void:
	boss_box.visible = false


func _on_boss_defeated(_id: StringName) -> void:
	get_tree().create_timer(2.5, false).timeout.connect(_hide_boss)


func _on_respawned() -> void:
	death_label.modulate.a = 0.0


func _process(delta: float) -> void:
	weapon_label.text = (GameState.weapon().display_name + ("  +%d" % GameState.weapon_upgrade(GameState.equipped_weapon) if GameState.weapon_upgrade(GameState.equipped_weapon) > 0 else "")) if GameState.weapon() else ""
	fps_label.visible = Settings.values.get("show_fps", false)
	if fps_label.visible:
		fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if _boss_damage_timer > 0.0:
		_boss_damage_timer -= delta
		if _boss_damage_timer <= 0.0:
			_boss_damage_acc = 0.0
			boss_dmg.text = ""
	var cam := get_viewport().get_camera_3d()
	if lock_target and is_instance_valid(lock_target) and cam and lock_target.has_method("lock_point"):
		var p: Vector3 = lock_target.lock_point()
		reticle.visible = not cam.is_position_behind(p)
		reticle.position = cam.unproject_position(p) - Vector2(8, 8)
		reticle.queue_redraw()
	else:
		reticle.visible = false


func _on_damage_dealt(target: Node, amount: float, _pos: Vector3, _crit: bool) -> void:
	if target is Boss:
		_boss_damage_acc += amount
		_boss_damage_timer = 2.5
		boss_dmg.text = "%d" % int(_boss_damage_acc)


func show_notification(title: String, sub: String) -> void:
	notif_title.text = title
	notif_sub.text = sub
	notif_sub.visible = sub != ""
	var t := create_tween()
	t.tween_property(notif_box, "modulate:a", 1.0, 0.25)
	t.tween_interval(2.8)
	t.tween_property(notif_box, "modulate:a", 0.0, 0.6)


func show_banner(text: String, color: Color) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	banner_label.scale = Vector2.ONE
	var t := create_tween()
	t.tween_property(banner_label, "modulate:a", 1.0, 0.8)
	t.tween_interval(2.4)
	t.tween_property(banner_label, "modulate:a", 0.0, 1.2)


func show_subtitle(speaker: String, line: String, duration: float) -> void:
	if not Settings.values.get("subtitles", true):
		return
	subtitle_label.text = ("%s:  %s" % [speaker, line]) if speaker != "" else line
	subtitle_label.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(duration)
	t.tween_property(subtitle_label, "modulate:a", 0.0, 0.8)


func _on_player_died() -> void:
	var t := create_tween()
	t.tween_interval(1.0)
	t.tween_property(death_label, "modulate:a", 1.0, 1.5)


func _letterbox(on: bool) -> void:
	var h := get_viewport().get_visible_rect().size.y * 0.11 if on else 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(letterbox_top, "offset_bottom", h, 0.6)
	t.tween_property(letterbox_bottom, "offset_top", -h, 0.6)
	for c: Control in [hp_bar.get_parent(), embers_label, flask_label.get_parent()]:
		t.tween_property(c, "modulate:a", 0.0 if on else 1.0, 0.4)
