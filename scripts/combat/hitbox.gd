class_name Hitbox
extends Area3D
## Damage volume. Active only during an attack's active frames; each target is
## hit at most once per activation. The owning actor must implement
## `build_damage_info(attack) -> DamageInfo` and may implement
## `on_hit_result(outcome, target_actor, info)`.

signal hit_landed(target: Node3D, outcome: DamageInfo.Outcome, info: DamageInfo)

var actor: Node3D
var attack: AttackData
var _hit_actors: Array[Node] = []
var _active := false


func setup(owner_actor: Node3D, team: Layers.Team) -> void:
	actor = owner_actor
	collision_layer = 0
	collision_mask = Layers.hitbox_mask(team)
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)


func add_shape(shape: Shape3D, xform: Transform3D) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	add_child(cs)
	return cs


func activate(with_attack: AttackData) -> void:
	attack = with_attack
	_hit_actors.clear()
	_active = true
	# Areas already overlapping when we switch on would not fire area_entered.
	for a in get_overlapping_areas():
		_on_area_entered(a)


func deactivate() -> void:
	_active = false
	attack = null


func is_active() -> bool:
	return _active


func _physics_process(_delta: float) -> void:
	if _active:
		for a in get_overlapping_areas():
			_on_area_entered(a)


func _on_area_entered(area: Area3D) -> void:
	if not _active or not (area is Hurtbox):
		return
	var hb := area as Hurtbox
	if hb.actor == null or hb.actor == actor or _hit_actors.has(hb.actor):
		return
	if actor.has_method("can_hit") and not actor.can_hit(hb.actor):
		return
	_hit_actors.append(hb.actor)
	var info: DamageInfo = actor.build_damage_info(attack)
	info.hit_position = (global_position + hb.global_position) * 0.5 + Vector3.UP * 0.4
	info.direction = (hb.actor.global_position - actor.global_position).normalized()
	var outcome := hb.receive_hit(info)
	if actor.has_method("on_hit_result"):
		actor.on_hit_result(outcome, hb.actor, info)
	hit_landed.emit(hb.actor, outcome, info)
