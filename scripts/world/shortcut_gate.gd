class_name ShortcutGate
extends Interactable
## Iron portcullis opened by a lever on one side only. Opening is permanent (saved).

var flag: StringName
var gate_body: StaticBody3D
var gate_visual: Node3D
var lever_side := Vector3.RIGHT
var width := 3.0
var height := 4.0
var _lever: MeshInstance3D


func setup(id: StringName, gate_width: float, gate_height: float, side: Vector3) -> void:
	flag = StringName("gate_" + String(id))
	width = gate_width
	height = gate_height
	lever_side = side.normalized()
	name = "Gate_" + String(id)


func _ready() -> void:
	radius = 1.6
	super._ready()
	var iron := MaterialLib.armor("steel", Color(0.22, 0.2, 0.19), 0.3)
	gate_body = StaticBody3D.new()
	gate_body.collision_layer = Layers.WORLD
	add_child(gate_body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, height, width)
	cs.shape = box
	cs.position = Vector3(0, height * 0.5, 0)
	gate_body.add_child(cs)
	gate_visual = Node3D.new()
	gate_body.add_child(gate_visual)
	var bars := int(width / 0.3)
	for i in bars + 1:
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = height
		b.mesh = cm
		b.material_override = iron
		b.position = Vector3(0, height * 0.5, -width * 0.5 + i * width / bars)
		gate_visual.add_child(b)
	for y in [0.4, height * 0.5, height - 0.3]:
		var h := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.1, width)
		h.mesh = bm
		h.material_override = iron
		h.position = Vector3(0, y, 0)
		gate_visual.add_child(h)
	# lever on the opening side
	var post := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.25, 1.0, 0.25)
	post.mesh = pb
	post.material_override = MaterialLib.textured("castle_wall", Color.WHITE, 2.0, 0.0, false)
	post.position = lever_side * 1.3 + Vector3(0, 0.5, width * 0.5 + 0.4)
	add_child(post)
	_lever = MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.03
	lm.bottom_radius = 0.04
	lm.height = 0.7
	_lever.mesh = lm
	_lever.material_override = iron
	_lever.position = post.position + Vector3(0, 0.6, 0)
	_lever.rotation_degrees = Vector3(0, 0, 35)
	add_child(_lever)
	if GameState.has_flag(flag):
		_set_open(false)


func prompt() -> String:
	if GameState.has_flag(flag):
		return ""
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p and (p.global_position - global_position).dot(global_basis * lever_side) > 0.0:
		return "Pull the lever"
	return "Will not open from this side"


func interact(player: Player) -> void:
	if GameState.has_flag(flag):
		return
	if (player.global_position - global_position).dot(global_basis * lever_side) <= 0.0:
		EventBus.notification.emit("It will not budge", "Opens from the other side")
		return
	GameState.set_flag(flag)
	_set_open(true)
	EventBus.notification.emit("A shortcut has opened", "")
	SaveManager.save_game()
	player.refresh_prompt()


func _set_open(animate: bool) -> void:
	_lever.rotation_degrees = Vector3(0, 0, -35)
	gate_body.collision_layer = 0
	if animate:
		AudioManager.play_3d(&"gate_open", global_position + Vector3.UP * 2.0, 2.0)
		var t := create_tween()
		t.tween_property(gate_visual, "position:y", height - 0.4, 2.4).set_trans(Tween.TRANS_SINE)
	else:
		gate_visual.position.y = height - 0.4
	disable()


func is_open() -> bool:
	return GameState.has_flag(flag)
