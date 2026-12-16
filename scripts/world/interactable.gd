class_name Interactable
extends Area3D
## Base class for anything the player can use with the interact button.

@export var radius := 1.4


func _ready() -> void:
	collision_layer = Layers.INTERACTABLE
	collision_mask = 0
	monitorable = true
	monitoring = false
	var cs := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = radius
	cs.shape = s
	cs.position = Vector3(0, 0.9, 0)
	add_child(cs)


func prompt() -> String:
	return ""


func interact(_player: Player) -> void:
	pass


func disable() -> void:
	set_deferred("monitorable", false)
	collision_layer = 0
