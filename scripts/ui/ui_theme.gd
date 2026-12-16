class_name UITheme
extends RefCounted
## Shared visual identity: Cinzel headings, EB Garamond body (both SIL OFL),
## near-black panels with thin aged-gold rules.

const GOLD := Color(0.84, 0.7, 0.46)
const GOLD_DIM := Color(0.5, 0.42, 0.3)
const INK := Color(0.04, 0.035, 0.03, 0.92)
const TEXT := Color(0.88, 0.85, 0.8)
const TEXT_DIM := Color(0.6, 0.57, 0.52)
const BLOOD := Color(0.62, 0.1, 0.08)
const STAMINA := Color(0.36, 0.55, 0.32)

static var _theme: Theme
static var _title_font: FontVariation
static var _body_font: FontVariation


static func title_font() -> Font:
	if _title_font == null:
		_title_font = FontVariation.new()
		_title_font.base_font = load("res://assets/fonts/Cinzel.ttf")
		_title_font.variation_opentype = {"wght": 600}
	return _title_font


static func body_font() -> Font:
	if _body_font == null:
		_body_font = FontVariation.new()
		_body_font.base_font = load("res://assets/fonts/EBGaramond.ttf")
	return _body_font


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 22
	var panel := StyleBoxFlat.new()
	panel.bg_color = INK
	panel.border_color = GOLD_DIM
	panel.set_border_width_all(1)
	panel.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.set_content_margin_all(8)
		sb.content_margin_left = 20
		if state in ["hover", "focus", "pressed"]:
			sb.bg_color = Color(0.85, 0.65, 0.35, 0.08)
			sb.border_color = GOLD
			sb.border_width_left = 2
		t.set_stylebox(state, "Button", sb)
	t.set_font("font", "Button", title_font())
	t.set_font_size("font_size", "Button", 24)
	t.set_color("font_color", "Button", TEXT_DIM)
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.35, 0.33, 0.3))
	t.set_color("font_color", "Label", TEXT)
	var sep := StyleBoxLine.new()
	sep.color = GOLD_DIM
	sep.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep)
	var slider_bg := StyleBoxFlat.new()
	slider_bg.bg_color = Color(0.15, 0.14, 0.12)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider_bg)
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = GOLD_DIM
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	var ob := StyleBoxFlat.new()
	ob.bg_color = Color(0.1, 0.09, 0.08)
	ob.border_color = GOLD_DIM
	ob.set_border_width_all(1)
	ob.set_content_margin_all(6)
	t.set_stylebox("normal", "OptionButton", ob)
	t.set_stylebox("hover", "OptionButton", ob)
	t.set_stylebox("focus", "OptionButton", ob)
	t.set_font("font", "OptionButton", body_font())
	t.set_font_size("font_size", "OptionButton", 20)
	t.set_stylebox("normal", "CheckButton", StyleBoxEmpty.new())
	t.set_font("font", "CheckButton", body_font())
	t.set_font_size("font_size", "CheckButton", 20)
	var pm := StyleBoxFlat.new()
	pm.bg_color = Color(0.08, 0.07, 0.06, 0.98)
	pm.border_color = GOLD_DIM
	pm.set_border_width_all(1)
	t.set_stylebox("panel", "PopupMenu", pm)
	var tab := StyleBoxFlat.new()
	tab.bg_color = Color(0, 0, 0, 0)
	tab.set_content_margin_all(8)
	var tab_sel := tab.duplicate() as StyleBoxFlat
	tab_sel.border_color = GOLD
	tab_sel.border_width_bottom = 2
	t.set_stylebox("tab_unselected", "TabBar", tab)
	t.set_stylebox("tab_hovered", "TabBar", tab)
	t.set_stylebox("tab_selected", "TabBar", tab_sel)
	t.set_font("font", "TabBar", title_font())
	t.set_color("font_selected_color", "TabBar", GOLD)
	t.set_color("font_unselected_color", "TabBar", TEXT_DIM)
	_theme = t
	return t


static func label(text: String, size := 22, color := TEXT, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font() if title else body_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func(): AudioManager.play_2d(&"ui_confirm", -8.0); cb.call())
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): AudioManager.play_2d(&"ui_move", -14.0))
	return b


static func rule() -> HSeparator:
	return HSeparator.new()
