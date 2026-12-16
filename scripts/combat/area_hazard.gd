class_name AreaHazard
extends Node3D
## Short-lived damage volumes spawned by attacks: shockwave rings and travelling
## fire waves. They reuse Hitbox, so resolution (i-frames, guarding) is identical
## to weapon hits -- but area attacks cannot be parried, only rolled, jumped or blocked.

var hitbox: Hitbox
var velocity := Vector3.ZERO
var lifetime := 0.2
var _age := 0.0
var _source: Node3D


static func _area_attack(a: AttackData, mult: float) -> AttackData:
	var copy := a.duplicate() as AttackData
	copy.hitbox_mode = AttackData.HitboxMode.AREA
	copy.damage_mult = a.damage_mult * mult
	return copy


## Low cylinder: can be jumped at the apex, rolled through, or blocked.
static func spawn_ring(world: Node, source: Node3D, a: AttackData, at: Vector3, radius: float, life: float) -> AreaHazard:
	var h := AreaHazard.new()
	h.lifetime = life
	h._source = source
	world.add_child(h)
	h.global_position = at
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 0.7
	h._make_hitbox(source, _area_attack(a, 0.7), shape, Vector3(0, 0.35, 0))
	return h


static func spawn_wave(world: Node, source: Node3D, a: AttackData, at: Vector3, dir: Vector3) -> AreaHazard:
	var h := AreaHazard.new()
	h.lifetime = 1.5
	h.velocity = dir.normalized() * 9.0
	h._source = source
	world.add_child(h)
	h.global_position = at
	var shape := CylinderShape3D.new()
	shape.radius = 0.75
	shape.height = 1.4
	h._make_hitbox(source, _area_attack(a, 0.55), shape, Vector3(0, 0.7, 0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.6
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 3.5
	pm.gravity = Vector3(0, 2.0, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.6
	pm.color_ramp = VFX._ramp(Color(1, 0.7, 0.25, 1), Color(0.5, 0.08, 0.02, 0))
	var p := VFX.make_particles(70, 0.6, VFX._billboard(Color(1, 0.5, 0.15), 5.0), 0.35, pm, false)
	h.add_child(p)
	p.position = Vector3(0, 0.4, 0)
	p.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.5, 0.2)
	light.light_energy = 2.5
	light.omni_range = 4.0
	h.add_child(light)
	light.position = Vector3(0, 1, 0)
	return h


func _make_hitbox(source: Node3D, a: AttackData, shape: Shape3D, offset: Vector3) -> void:
	hitbox = Hitbox.new()
	hitbox.setup(source, Layers.Team.ENEMY)
	hitbox.add_shape(shape, Transform3D(Basis.IDENTITY, offset))
	add_child(hitbox)
	hitbox.activate.call_deferred(a)


func _physics_process(delta: float) -> void:
	_age += delta
	global_position += velocity * delta
	if _age >= lifetime or not is_instance_valid(_source):
		queue_free()
