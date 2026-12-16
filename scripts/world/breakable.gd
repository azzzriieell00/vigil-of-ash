class_name Breakable
extends StaticBody3D
## Destructible prop (crate / barrel) and illusory walls. Takes player weapon hits through a
## Hurtbox; on breaking it swaps itself for a handful of short-lived RigidBody fragments.
## Controlled destruction only: fragments are few, small, and freed after a few seconds.

signal broken(b: Breakable)

enum Kind { CRATE, BARREL, ILLUSORY_WALL }

var kind: Kind = Kind.CRATE
var size := Vector3(0.9, 0.9, 0.9)
var hits_to_break := 1
var drop_embers := 0
var flag: StringName = &""
var _hits := 0
var _visual: Node3D
var _hurtbox: Hurtbox
var _mat: Material


func setup(k: Kind, s: Vector3, id: StringName = &"", embers := 0) -> void:
	kind = k
	size = s
	flag = StringName("broken_" + String(id)) if id != &"" else &""
	drop_embers = embers
	hits_to_break = 2 if k == Kind.BARREL else 1


func _ready() -> void:
	add_to_group(&"breakables")
	collision_layer = Layers.WORLD
	set_meta(&"surface", &"stone" if kind == Kind.ILLUSORY_WALL else &"wood")
	if flag != &"" and GameState.has_flag(flag):
		queue_free()
		return
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	add_child(cs)
	_visual = Node3D.new()
	add_child(_visual)
	match kind:
		Kind.CRATE:
			_mat = MaterialLib.weathered("old_wood", Color(0.8, 0.72, 0.62), 1.4, &"wood")
			_add_box(size, Vector3(0, size.y * 0.5, 0))
			for y in [0.1, size.y - 0.1]:
				_add_box(Vector3(size.x + 0.02, 0.08, size.z + 0.02), Vector3(0, y, 0))
		Kind.BARREL:
			_mat = MaterialLib.weathered("old_wood", Color(0.75, 0.62, 0.5), 1.6, &"wood")
			var m := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = size.x * 0.42
			cm.bottom_radius = size.x * 0.42
			cm.height = size.y
			m.mesh = cm
			m.material_override = _mat
			m.position = Vector3(0, size.y * 0.5, 0)
			_visual.add_child(m)
			var mid := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = size.x * 0.5
			cm2.bottom_radius = size.x * 0.5
			cm2.height = size.y * 0.5
			mid.mesh = cm2
			mid.material_override = _mat
			mid.position = Vector3(0, size.y * 0.5, 0)
			_visual.add_child(mid)
			for y in [0.15, size.y * 0.5, size.y - 0.15]:
				var band := MeshInstance3D.new()
				var tm := TorusMesh.new()
				tm.inner_radius = size.x * 0.47
				tm.outer_radius = size.x * 0.53
				band.mesh = tm
				band.material_override = MaterialLib.weathered("steel", Color(0.3, 0.28, 0.26), 2.0, &"metal")
				band.position = Vector3(0, y, 0)
				_visual.add_child(band)
		Kind.ILLUSORY_WALL:
			_mat = MaterialLib.weathered("cathedral_stone", Color(0.8, 0.77, 0.72), 0.3)
			_add_box(size, Vector3(0, size.y * 0.5, 0))
	_hurtbox = Hurtbox.new()
	var hs := BoxShape3D.new()
	hs.size = size + Vector3.ONE * 0.1
	_hurtbox.setup(self, Layers.Team.ENEMY, hs, Vector3(0, size.y * 0.5, 0))
	add_child(_hurtbox)


func _add_box(s: Vector3, p: Vector3) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	m.mesh = bm
	m.material_override = _mat
	m.position = p
	_visual.add_child(m)


## Called by Hitbox via the Hurtbox (same path as enemies take damage).
func receive_hit(info: DamageInfo) -> DamageInfo.Outcome:
	if is_queued_for_deletion() or (info.attacker and not info.attacker.is_in_group(&"player")):
		return DamageInfo.Outcome.IGNORED
	_hits += 1
	VFX.dust(get_parent(), global_position + Vector3.UP * size.y * 0.5, 0.6)
	if _hits < hits_to_break:
		AudioManager.play_3d(&"wood_break", global_position, -8.0, 0.2)
		var t := create_tween()
		t.tween_property(_visual, "scale", Vector3(1.06, 0.94, 1.06), 0.05)
		t.tween_property(_visual, "scale", Vector3.ONE, 0.1)
		return DamageInfo.Outcome.HIT
	shatter(info.direction if info.direction.length() > 0.1 else Vector3.FORWARD)
	return DamageInfo.Outcome.KILLED


func shatter(dir: Vector3) -> void:
	if flag != &"":
		GameState.set_flag(flag)
	var world := get_parent()
	var count := 10 if kind == Kind.ILLUSORY_WALL else 7
	for i in count:
		var rb := RigidBody3D.new()
		rb.collision_layer = 0
		rb.collision_mask = Layers.WORLD
		rb.mass = 2.0
		var piece := Vector3(size.x * randf_range(0.15, 0.35), size.y * randf_range(0.1, 0.3), size.z * randf_range(0.15, 0.35))
		if kind == Kind.ILLUSORY_WALL:
			piece = Vector3(0.35, 0.25, 0.25)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = piece
		cs.shape = bs
		rb.add_child(cs)
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = piece
		m.mesh = bm
		m.material_override = _mat
		rb.add_child(m)
		world.add_child(rb)
		rb.global_position = global_position + Vector3(randf_range(-0.4, 0.4) * size.x, randf_range(0.2, 0.9) * size.y, randf_range(-0.4, 0.4) * size.z)
		rb.rotation = Vector3(randf(), randf(), randf()) * TAU
		rb.apply_central_impulse((dir * 3.0 + Vector3(randf_range(-2, 2), randf_range(1.5, 4.0), randf_range(-2, 2))) * rb.mass)
		var timer := Timer.new()
		timer.wait_time = 4.0 + randf()
		timer.one_shot = true
		timer.autostart = true
		timer.timeout.connect(rb.queue_free)
		rb.add_child(timer)
	VFX.dust(world, global_position + Vector3.UP * 0.4, 1.2 if kind != Kind.ILLUSORY_WALL else 2.0)
	if kind == Kind.ILLUSORY_WALL:
		AudioManager.play_3d(&"fog_enter", global_position + Vector3.UP * 1.5, 2.0)
		EventBus.notification.emit("The wall was an illusion", "")
	else:
		AudioManager.play_3d(&"wood_break", global_position + Vector3.UP * 0.5, 0.0)
		VFX.sparks(world, global_position + Vector3.UP * 0.5, Vector3.UP, 0.3)
	if drop_embers > 0:
		GameState.add_embers(drop_embers)
		VFX.embers_burst(world, global_position + Vector3.UP * 0.5, 30, 0.3)
	broken.emit(self)
	queue_free()


func is_dead() -> bool:
	return is_queued_for_deletion()
