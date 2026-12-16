class_name Inscription
extends Interactable
## A readable carving: environmental storytelling. Text appears in the HUD.

var title := ""
var text := ""


func setup(t: String, body: String) -> void:
	title = t
	text = body


func prompt() -> String:
	return "Read the inscription"


func interact(_player: Player) -> void:
	EventBus.subtitle.emit(title, text, 7.0)
	AudioManager.play_2d(&"ui_move", -6.0)
