extends Node3D
## Dev tool: renders a contact sheet of rig poses for visual verification.
## xvfb-run godot --path . res://tools/pose_preview.tscn -- <out.png> <style> <pose,pose,...> [side|front|back]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/poses.png"
	var style := StringName(args[1]) if args.size() > 1 else &"knight"
	var poses := (args[2] if args.size() > 2 else "idle,guard,l1_windup,l1_strike,l1_follow,heavy_windup,heavy_strike,thrust_strike").split(",")
	var view := args[3] if args.size() > 3 else "front"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.3, 0.32, 0.36)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	env.environment.ambient_light_energy = 0.8
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.6
	add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 10)
	floor.mesh = pm
	floor.material_override = MaterialLib.textured("flagstone", Color.WHITE, 0.5)
	add_child(floor)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, -150, 0)
	rim.light_color = Color(1.0, 0.6, 0.3)
	rim.light_energy = 1.2
	add_child(rim)
	var weapon := &"clapper" if style == &"warden" else (&"rusted_sword" if style == &"thrall" else &"longsword")
	for i in poses.size():
		var rig: KnightRig = CreatureRig.new() if style == &"hound" else KnightRig.new()
		add_child(rig)
		rig.build(style, weapon)
		rig.position = Vector3((i - (poses.size() - 1) * 0.5) * 1.6, 0, 0)
		rig.rotation_degrees.y = {"front": 0.0, "side": -90.0, "back": 180.0, "three": -35.0}[view] + 180.0
		var pose_name := String(poses[i])
		if pose_name.ends_with("+hood"):
			pose_name = pose_name.trim_suffix("+hood")
			rig.set_appearance(&"set_ashen", &"hood")
		elif pose_name.ends_with("+vigil"):
			pose_name = pose_name.trim_suffix("+vigil")
			rig.set_appearance(&"set_vigil", &"helm_greathelm")
		rig.set_inscription_glow(1.2)
		rig.apply_pose(StringName(pose_name))
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.position = Vector3(0, 1.3, 2.4 + poses.size() * 1.05)
	cam.look_at(Vector3(0, 1.15, 0))
	for f in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	print("saved ", out)
	get_tree().quit()
