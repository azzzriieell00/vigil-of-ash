class_name LanternMenu
extends CanvasLayer
## Lantern rest menu: level up attributes, temper the equipped weapon, leave.

signal closed

var _root: Control
var _title: Label
var _list: VBoxContainer
var _info: Label
var _lantern: Lantern
var _mode := "main"


func _ready() -> void:
	layer = 15
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.theme()
	add_child(_root)
	var panel := PanelContainer.new()
	panel.position = Vector2(80, 120)
	panel.custom_minimum_size = Vector2(560, 0)
	_root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	_title = UITheme.label("", 32, UITheme.GOLD, true)
	v.add_child(_title)
	v.add_child(UITheme.rule())
	_list = VBoxContainer.new()
	v.add_child(_list)
	v.add_child(UITheme.rule())
	_info = UITheme.label("", 19, UITheme.TEXT_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(520, 0)
	v.add_child(_info)


func open(l: Lantern) -> void:
	_lantern = l
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_main()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _mode == "main":
			close()
		else:
			_show_main()


func close() -> void:
	visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _clear() -> void:
	for c in _list.get_children():
		c.queue_free()


func _show_main() -> void:
	_mode = "main"
	_clear()
	_title.text = _lantern.display_name.to_upper() if _lantern else "LANTERN"
	_info.text = "Level %d   ·   Embers %d\nYour wounds close. The fallen rise again." % [GameState.level(), GameState.embers]
	_list.add_child(UITheme.button("Level up", _show_level))
	_list.add_child(UITheme.button("Temper weapon", _show_temper))
	_list.add_child(UITheme.button("Leave", close))
	(_list.get_child(0) as Button).grab_focus.call_deferred()


func _show_level() -> void:
	_mode = "level"
	_clear()
	_title.text = "LEVEL UP"
	var cost := Progression.level_cost(GameState.level())
	for a: StringName in Progression.ATTRIBUTES:
		var row := HBoxContainer.new()
		var l := UITheme.label("%s" % String(a).capitalize(), 22)
		l.custom_minimum_size.x = 200
		row.add_child(l)
		row.add_child(UITheme.label("%d" % GameState.attributes[a], 22, UITheme.GOLD, true))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(spacer)
		var b := UITheme.button("+", func(): _level(a))
		b.disabled = GameState.embers < cost
		b.tooltip_text = String(Progression.ATTRIBUTE_INFO[a])
		b.focus_entered.connect(func(): _info.text = "%s\nNext level costs %d embers. You carry %d." % [Progression.ATTRIBUTE_INFO[a], cost, GameState.embers])
		row.add_child(b)
		_list.add_child(row)
	_list.add_child(UITheme.button("Back", _show_main))
	_info.text = "Level %d → %d costs %d embers. You carry %d.\nHealth %d · Stamina %d" % [GameState.level(), GameState.level() + 1, cost, GameState.embers, GameState.max_health(), GameState.max_stamina()]


func _level(a: StringName) -> void:
	if GameState.try_level_up(a):
		AudioManager.play_2d(&"level_up", -4.0)
	_show_level()


func _show_temper() -> void:
	_mode = "temper"
	_clear()
	_title.text = "TEMPER WEAPON"
	var w := GameState.weapon()
	var lvl := GameState.weapon_upgrade(GameState.equipped_weapon)
	var cost := Progression.upgrade_cost(lvl + 1)
	var ar := GameState.attack_rating()
	var next_ar := Progression.attack_rating(w, GameState.attributes, lvl + 1)
	_info.text = "%s +%d\nAttack %d → %d\nRequires 1 Ember Shard (you have %d) and %d embers (you carry %d)." % [
		w.display_name, lvl, ar["physical"] + ar["fire"], next_ar["physical"] + next_ar["fire"],
		GameState.inventory.count(&"ember_shard"), cost, GameState.embers]
	var b := UITheme.button("Temper to +%d" % (lvl + 1), func():
		if GameState.try_upgrade_weapon(GameState.equipped_weapon):
			AudioManager.play_2d(&"parry", -6.0)
		_show_temper())
	b.disabled = lvl >= w.max_upgrade or GameState.inventory.count(&"ember_shard") < 1 or GameState.embers < cost
	_list.add_child(b)
	_list.add_child(UITheme.button("Back", _show_main))
	b.grab_focus.call_deferred()
