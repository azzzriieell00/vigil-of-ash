class_name PauseMenu
extends CanvasLayer
## Pause overlay. Pauses the SceneTree (single-player).

var _root: Control
var _main: PanelContainer
var _settings: SettingsPanel


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_main = PanelContainer.new()
	_main.custom_minimum_size = Vector2(440, 0)
	center.add_child(_main)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_main.add_child(v)
	v.add_child(UITheme.label("PAUSED", 36, UITheme.GOLD, true))
	v.add_child(UITheme.rule())
	v.add_child(UITheme.button("Resume", toggle))
	v.add_child(UITheme.button("Settings", _show_settings))
	v.add_child(UITheme.button("Save and quit to title", _quit_to_menu))
	v.add_child(UITheme.button("Save and exit game", _quit_game))
	v.add_child(UITheme.rule())
	v.add_child(UITheme.label("WASD move · Mouse look · LMB attack · R heavy (hold to charge)\nRMB guard · F parry · Space roll/backstep · Shift sprint · C jump\nTab/MMB lock on · Q flask · E interact · I inventory · 1 switch weapon", 16, UITheme.TEXT_DIM))
	_settings = SettingsPanel.new()
	_settings.visible = false
	_settings.back_pressed.connect(func(): _settings.visible = false; _main.visible = true)
	center.add_child(_settings)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _settings.visible:
			_settings.visible = false
			_main.visible = true
		else:
			toggle()


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	_settings.visible = false
	_main.visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		AudioManager.play_2d(&"ui_back", -8.0)
		var first := _main.find_children("*", "Button", true, false)
		if not first.is_empty():
			(first[0] as Button).grab_focus()


func _show_settings() -> void:
	_main.visible = false
	_settings.visible = true
	_settings.focus_first()


func _quit_to_menu() -> void:
	SaveManager.save_game()
	get_tree().paused = false
	visible = false
	SceneRouter.go_to(SceneRouter.MAIN_MENU)


func _quit_game() -> void:
	SaveManager.save_game()
	AudioManager.quit_game()
