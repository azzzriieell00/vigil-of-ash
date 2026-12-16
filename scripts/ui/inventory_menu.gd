class_name InventoryMenu
extends CanvasLayer
## Inventory / equipment screen with item details and weapon comparison.

signal equipment_changed

const TABS := [["Weapons", ItemData.Category.WEAPON], ["Armour", ItemData.Category.ARMOR],
	["Items", ItemData.Category.CONSUMABLE], ["Upgrades", ItemData.Category.UPGRADE], ["Keys & Lore", -1], ["Bestiary", -2]]

var _root: Control
var _tabs: TabBar
var _list: VBoxContainer
var _detail_title: Label
var _detail_body: Label
var _stats: Label
var _action: Button
var _selected: StringName = &""


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var h := HBoxContainer.new()
	h.position = Vector2(70, 70)
	h.add_theme_constant_override("separation", 24)
	_root.add_child(h)
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(520, 700)
	h.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	lv.add_child(UITheme.label("INVENTORY", 34, UITheme.GOLD, true))
	_tabs = TabBar.new()
	for t in TABS:
		_tabs.add_tab(t[0])
	_tabs.tab_changed.connect(func(_i): _refresh())
	lv.add_child(_tabs)
	lv.add_child(UITheme.rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(620, 700)
	h.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	_detail_title = UITheme.label("", 30, UITheme.TEXT, true)
	rv.add_child(_detail_title)
	rv.add_child(UITheme.rule())
	_stats = UITheme.label("", 20, UITheme.GOLD)
	rv.add_child(_stats)
	_detail_body = UITheme.label("", 21, UITheme.TEXT_DIM)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.custom_minimum_size = Vector2(580, 0)
	rv.add_child(_detail_body)
	_action = UITheme.button("Equip", _do_action)
	rv.add_child(_action)
	rv.add_child(UITheme.label("Q / E or click tabs · Esc / I to close", 16, UITheme.TEXT_DIM))


func toggle() -> void:
	visible = not visible
	get_tree().paused = visible
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		toggle()
	elif event.is_action_pressed("use_item"):
		_tabs.current_tab = posmod(_tabs.current_tab - 1, TABS.size())
	elif event.is_action_pressed("interact"):
		_tabs.current_tab = posmod(_tabs.current_tab + 1, TABS.size())


func _ids_for_tab() -> Array[StringName]:
	var cat: int = TABS[_tabs.current_tab][1]
	if cat == -1:
		var out := GameState.inventory.of_category(ItemData.Category.KEY)
		out.append_array(GameState.inventory.of_category(ItemData.Category.LORE))
		return out
	return GameState.inventory.of_category(cat as ItemData.Category)


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	if TABS[_tabs.current_tab][1] == -2:
		_refresh_bestiary()
		return
	var ids := _ids_for_tab()
	for id in ids:
		var d := DataRegistry.item(id)
		if d == null:
			continue
		var equipped := id == GameState.equipped_weapon or GameState.equipped_armor.values().has(id)
		var label := ("◆ " if equipped else "   ") + d.display_name + ("  x%d" % GameState.inventory.count(id) if d.max_stack > 1 else "")
		var b := UITheme.button(label, func(): _select(id))
		b.add_theme_color_override("font_color", d.rarity_color())
		b.focus_entered.connect(func(): _select(id))
		_list.add_child(b)
	if ids.is_empty():
		_list.add_child(UITheme.label("   (nothing)", 20, UITheme.TEXT_DIM))
		_select(&"")
	else:
		_select(_selected if ids.has(_selected) else ids[0])


func _select(id: StringName) -> void:
	_selected = id
	var d := DataRegistry.item(id)
	if d == null:
		_detail_title.text = ""
		_detail_body.text = ""
		_stats.text = ""
		_action.visible = false
		return
	_detail_title.text = d.display_name
	_detail_title.add_theme_color_override("font_color", d.rarity_color())
	_detail_body.text = d.description
	_action.visible = true
	match d.category:
		ItemData.Category.WEAPON:
			var w := d.weapon
			var ar := Progression.attack_rating(w, GameState.attributes, GameState.weapon_upgrade(id))
			var cur := GameState.attack_rating()
			var total: float = ar["physical"] + ar["fire"]
			var cur_total: float = cur["physical"] + cur["fire"]
			var diff := total - cur_total
			_stats.text = "%s · %s\nAttack %d  (%s%d vs equipped)\nScaling  STR %s · DEX %s\nRequires  STR %d · DEX %d\nGuard absorb %d%% · Stability %d" % [
				String(w.weapon_class).capitalize(), d.rarity_name(), total, "+" if diff >= 0 else "", diff,
				WeaponData.scaling_letter(w.scaling_str), WeaponData.scaling_letter(w.scaling_dex),
				w.req_str, w.req_dex, int(w.block_absorb * 100), int(w.guard_stability)]
			_detail_body.text = w.description if w.description != "" else d.description
			_action.text = "Equipped" if id == GameState.equipped_weapon else "Equip"
			_action.disabled = id == GameState.equipped_weapon
		ItemData.Category.ARMOR:
			_stats.text = "Defence +%d · Physical absorb %d%% · Fire absorb %d%% · Poise %d" % [d.defense_physical, int(d.absorb_physical * 100), int(d.absorb_fire * 100), d.poise]
			var on := GameState.equipped_armor.values().has(id)
			_action.text = "Equipped" if on else "Equip"
			_action.disabled = on
		ItemData.Category.CONSUMABLE:
			_stats.text = "Held: %d" % GameState.inventory.count(id)
			_action.text = "Use"
			_action.disabled = false
		_:
			_stats.text = d.rarity_name()
			_action.visible = false


func _do_action() -> void:
	var d := DataRegistry.item(_selected)
	if d == null:
		return
	match d.category:
		ItemData.Category.WEAPON:
			if GameState.equip_weapon(_selected):
				equipment_changed.emit()
		ItemData.Category.ARMOR:
			if GameState.equip_armor(_selected):
				equipment_changed.emit()
		ItemData.Category.CONSUMABLE:
			if d.embers_value > 0 and GameState.inventory.remove(_selected, 1):
				GameState.add_embers(d.embers_value)
				AudioManager.play_2d(&"item_pickup", -4.0)
	_refresh()


# ------------------------------------------------------------------ bestiary
static func _creature(id: StringName) -> EnemyData:
	var d := DataRegistry.enemy(id)
	return d if d else DataRegistry.boss(id)


func _refresh_bestiary() -> void:
	var ids: Array = GameState.bestiary.keys()
	ids.sort()
	if ids.is_empty():
		_list.add_child(UITheme.label("   (nothing recorded yet)", 20, UITheme.TEXT_DIM))
		_select_creature(&"")
		return
	for id in ids:
		var d := _creature(id)
		if d == null:
			continue
		var b := UITheme.button("%s   %s" % [d.display_name, "†" .repeat(mini(int(GameState.bestiary[id]["kills"]), 3))], func(): _select_creature(id))
		b.focus_entered.connect(func(): _select_creature(id))
		_list.add_child(b)
	_select_creature(ids[0])


## Knowledge grows with experience: seen -> appearance/habitat, slain -> behaviour,
## slain three times -> weakness and lore.
func bestiary_text(id: StringName) -> String:
	var d := _creature(id)
	var tier := GameState.bestiary_tier(id)
	if d == null or tier == 0:
		return ""
	var t := "%s\n\nHabitat: %s" % [d.bestiary_appearance, d.bestiary_habitat]
	t += "\n\nBehaviour: " + (d.bestiary_behaviour if tier >= 2 else "(slay one to learn more)")
	t += "\n\nWeakness: " + (d.bestiary_weakness if tier >= 3 else "(slay three to learn more)")
	if tier >= 3:
		t += "\n\n" + d.bestiary_lore
	return t


func _select_creature(id: StringName) -> void:
	_action.visible = false
	var d := _creature(id)
	_detail_title.text = d.display_name if d else ""
	_detail_title.add_theme_color_override("font_color", UITheme.TEXT)
	var k := int(GameState.bestiary.get(id, {"kills": 0})["kills"]) if d else 0
	_stats.text = ("Slain: %d" % k) if d else ""
	_detail_body.text = bestiary_text(id)
