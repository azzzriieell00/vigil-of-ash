class_name MainMenu
extends Node3D
## Title screen: a live 3D vignette (a keeper kneeling at the last lantern)
## behind the menu. New Game / Continue / Settings / Credits / Quit.

var _ui: Control
var _menu: VBoxContainer
var _settings: SettingsPanel
var _credits: PanelContainer
var _confirm: PanelContainer
var _continue_btn: Button


func _ready() -> void:
	_build_scene()
	_build_ui()
	AudioManager.play_music(&"explore_theme", 2.0)
	AudioManager.stop_all_ambience(0.5)
	AudioManager.set_ambience(&"wind_loop", -14.0, 3.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_scene() -> void:
	var envd := EnvironmentBuilder.build(self)
	var env: Environment = envd["environment"]
	env.volumetric_fog_density = 0.04
	Settings.register_world(env, envd["sun"])
	(envd["sun"] as DirectionalLight3D).light_energy = 0.35
	var floor := StaticBody3D.new()
	add_child(floor)
	var fm := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fm.mesh = pm
	fm.material_override = MaterialLib.textured("flagstone", Color(0.8, 0.78, 0.75), 0.35)
	floor.add_child(fm)
	var lantern := Lantern.new()
	lantern.setup(&"courtyard_lantern", "Courtyard Lantern")
	add_child(lantern)
	lantern.position = Vector3(0.8, 0, 0)
	var rig := KnightRig.new()
	add_child(rig)
	rig.build(&"ashen_lord", &"longsword")
	rig.setup_animations([])
	rig.set_inscription_glow(0.6)
	rig.position = Vector3(-0.4, 0, 0.9)
	rig.rotation_degrees.y = 60
	rig.play(&"kneel")
	for i in 7:
		var g := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.6, 1.0 + (i % 3) * 0.2, 0.14)
		g.mesh = b
		g.material_override = MaterialLib.textured("cathedral_stone", Color(0.7, 0.68, 0.65), 1.0, 0.0, false)
		add_child(g)
		g.position = Vector3(-6 + i * 1.8, 0.5, -5 - (i % 2) * 1.5)
		g.rotation_degrees = Vector3(randf_range(-6, 6), randf_range(-20, 20), randf_range(-8, 8))
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-3.2, 1.25, 3.6)
	cam.look_at(Vector3(0.6, 1.0, 0))
	cam.fov = 48
	EnvironmentBuilder.ash_fall(cam)
	var t := create_tween().set_loops()
	t.tween_property(cam, "position:x", -2.6, 9.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(cam, "position:x", -3.2, 9.0).set_trans(Tween.TRANS_SINE)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = UITheme.theme()
	layer.add_child(_ui)
	var grad := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85))
	g.set_color(1, Color(0, 0, 0, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.anchor_bottom = 1.0
	grad.anchor_right = 0.55
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(grad)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 170)
	v.add_theme_constant_override("separation", 4)
	_ui.add_child(v)
	v.add_child(UITheme.label("VIGIL OF ASH", 82, UITheme.GOLD, true))
	v.add_child(UITheme.label("The last lantern of Oremund still burns.", 26, UITheme.TEXT_DIM))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 50)
	v.add_child(gap)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(360, 0)
	v.add_child(_menu)
	_continue_btn = UITheme.button("Continue", _continue)
	_continue_btn.disabled = not SaveManager.has_save()
	_menu.add_child(_continue_btn)
	_menu.add_child(UITheme.button("New Game", _new_game_pressed))
	_menu.add_child(UITheme.button("Settings", func(): _menu.visible = false; _settings.visible = true; _settings.focus_first()))
	_menu.add_child(UITheme.button("Credits", func(): _menu.visible = false; _credits.visible = true))
	_menu.add_child(UITheme.button("Quit", func(): AudioManager.quit_game()))
	var ver := UITheme.label("v%s  ·  vertical slice  ·  Godot %s" % [ProjectSettings.get_setting("application/config/version"), Engine.get_version_info()["string"]], 16, UITheme.TEXT_DIM)
	ver.anchor_top = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left = 24
	ver.offset_top = -40
	_ui.add_child(ver)
	_settings = SettingsPanel.new()
	_settings.position = Vector2(110, 160)
	_settings.visible = false
	_settings.back_pressed.connect(func(): _settings.visible = false; _menu.visible = true; _focus_menu())
	_ui.add_child(_settings)
	_credits = PanelContainer.new()
	_credits.position = Vector2(110, 360)
	_credits.visible = false
	var cv := VBoxContainer.new()
	_credits.add_child(cv)
	cv.add_child(UITheme.label("CREDITS", 30, UITheme.GOLD, true))
	cv.add_child(UITheme.label("Design, code, procedural art & synthesized audio: the Vigil of Ash project.\nFonts: Cinzel & EB Garamond (SIL Open Font License).\nEngine: Godot 4 (MIT). Full list in ASSET_CREDITS.md.", 20))
	cv.add_child(UITheme.button("Back", func(): _credits.visible = false; _menu.visible = true; _focus_menu()))
	_ui.add_child(_credits)
	_confirm = PanelContainer.new()
	_confirm.position = Vector2(110, 380)
	_confirm.visible = false
	var fv := VBoxContainer.new()
	_confirm.add_child(fv)
	fv.add_child(UITheme.label("Begin anew? Your current journey will be lost.", 22))
	fv.add_child(UITheme.button("Yes, begin anew", _start_new_game))
	fv.add_child(UITheme.button("No", func(): _confirm.visible = false; _menu.visible = true; _focus_menu()))
	_ui.add_child(_confirm)
	_focus_menu()


func _focus_menu() -> void:
	for b in _menu.get_children():
		if b is Button and not b.disabled:
			b.grab_focus.call_deferred()
			return


func _continue() -> void:
	if SaveManager.load_game():
		SceneRouter.go_to(SceneRouter.GAME)
	else:
		_continue_btn.disabled = true
		push_warning("Continue failed: " + SaveManager.last_error)


func _new_game_pressed() -> void:
	if SaveManager.has_save():
		_menu.visible = false
		_confirm.visible = true
		(_confirm.find_children("*", "Button", true, false)[1] as Button).grab_focus()
	else:
		_start_new_game()


func _start_new_game() -> void:
	SaveManager.delete_save()
	GameState.new_game()
	SaveManager.save_game()
	SceneRouter.go_to(SceneRouter.GAME)
