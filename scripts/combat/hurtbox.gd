class_name Hurtbox
extends Area3D
## Receives hits and forwards them to the owning actor, which must implement
## `receive_hit(info: DamageInfo) -> DamageInfo.Outcome`.

var actor: Node3D


func setup(owner_actor: Node3D, team: Layers.Team, shape: Shape3D, offset: Vector3) -> void:
	actor = owner_actor
	name = "Hurtbox"
	collision_layer = Layers.hurtbox_layer(team)
	collision_mask = 0
	monitoring = false
	monitorable = true
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = offset
	add_child(cs)


func receive_hit(info: DamageInfo) -> DamageInfo.Outcome:
	if actor and actor.has_method("receive_hit"):
		return actor.receive_hit(info)
	return DamageInfo.Outcome.IGNORED
