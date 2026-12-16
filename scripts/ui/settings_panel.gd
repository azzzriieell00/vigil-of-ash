class_name SettingsPanel
extends PanelContainer
## Settings UI shared by the main menu and the pause menu.

signal back_pressed


func _ready() -> void:
	theme = UITheme.theme()
	custom_minimum_size = Vector2(620, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.add_child(UITheme.label("SETTINGS", 34, UITheme.GOLD, true))
	v.add_child(UITheme.rule())
	var preset := OptionButton.new()
	for p in Settings.PRESET_ORDER:
		preset.add_item(p.capitalize())
	preset.selected = Settings.PRESET_ORDER.find(Settings.values["graphics_preset"])
	preset.item_selected.connect(func(i): Settings.set_value("graphics_preset", Settings.PRESET_ORDER[i]))
	v.add_child(_row("Graphics quality", preset))
	v.add_child(_check("Fullscreen", "fullscreen"))
	v.add_child(_check("V-Sync", "vsync"))
	v.add_child(_slider("Master volume", "master_volume", 0.0, 1.0, 0.05))
	v.add_child(_slider("Music volume", "music_volume", 0.0, 1.0, 0.05))
	v.add_child(_slider("Effects volume", "sfx_volume", 0.0, 1.0, 0.05))
	v.add_child(_slider("Ambience volume", "ambience_volume", 0.0, 1.0, 0.05))
	v.add_child(_slider("Mouse sensitivity", "mouse_sensitivity", 0.05, 1.0, 0.01))
	v.add_child(_slider("Controller look speed", "controller_sensitivity", 1.0, 6.0, 0.1))
	v.add_child(_check("Invert vertical look", "invert_y"))
	v.add_child(_check("Camera shake", "camera_shake"))
	v.add_child(_check("Subtitles", "subtitles"))
	v.add_child(_check("Lightning flashes (photosensitivity)", "flash_effects"))
	v.add_child(_check("Show FPS", "show_fps"))
	v.add_child(UITheme.rule())
	var back := UITheme.button("Back", func(): back_pressed.emit())
	v.add_child(back)


func _row(text: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UITheme.label(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	control.custom_minimum_size.x = 240
	h.add_child(control)
	return h


func _check(text: String, key: String) -> HBoxContainer:
	var c := CheckButton.new()
	c.button_pressed = bool(Settings.values[key])
	c.toggled.connect(func(on): Settings.set_value(key, on))
	return _row(text, c)


func _slider(text: String, key: String, lo: float, hi: float, step: float) -> HBoxContainer:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.values[key])
	s.value_changed.connect(func(v): Settings.set_value(key, v))
	return _row(text, s)


func focus_first() -> void:
	var b := find_children("*", "OptionButton", true, false)
	if not b.is_empty():
		(b[0] as Control).grab_focus()
