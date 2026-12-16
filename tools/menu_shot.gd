extends Node
## Dev tool: screenshot of the title screen.  xvfb-run godot --path . res://tools/menu_shot.tscn -- out.png

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/menu.png"
	add_child((load("res://scenes/main/main_menu.tscn") as PackedScene).instantiate())
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
