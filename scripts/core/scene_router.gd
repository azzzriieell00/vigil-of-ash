extends CanvasLayer
## Scene transitions with a fade-to-black overlay.

signal transition_finished(path: String)

const MAIN_MENU := "res://scenes/main/main_menu.tscn"
const GAME := "res://scenes/main/game.tscn"

var _fade: ColorRect
var busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fade)


func go_to(path: String, fade_time := 0.6) -> void:
	if busy:
		return
	busy = true
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_fade, "color:a", 1.0, fade_time)
	await t.finished
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		push_error("SceneRouter: failed to load %s (%s)" % [path, error_string(err)])
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t2.tween_property(_fade, "color:a", 0.0, fade_time)
	await t2.finished
	busy = false
	transition_finished.emit(path)


func fade_out(time := 0.5) -> void:
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_fade, "color:a", 1.0, time)
	await t.finished


func fade_in(time := 0.5) -> void:
	var t := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_property(_fade, "color:a", 0.0, time)
	await t.finished
