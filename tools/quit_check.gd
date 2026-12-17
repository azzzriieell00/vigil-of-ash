extends Node
## Dev check: load the game world, let its loops and music run, then send a window-close request.
## A clean exit (no "leaked instances" / "resources still in use") means quit_game() released all
## sound first. Run with --verbose to see any leak details:
##   godot --headless --verbose --path . res://tools/quit_check.tscn


func _ready() -> void:
	get_tree().root.add_child.call_deferred(load("res://scenes/main/game.tscn").instantiate())
	await get_tree().create_timer(4.0).timeout
	print("QUIT_CHECK sending close request")
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
