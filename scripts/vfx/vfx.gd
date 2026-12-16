class_name VFX
extends RefCounted
## Effect factory: GPU particle bursts, weapon trails, shockwaves and status auras.
## Particle counts scale with the graphics preset (MaterialLib.particle_quality).

static var _mats: Dictionary = {}


static func _billboard(color: Color, energy: float, soft := true) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(), energy, soft]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if energy > 0.0 else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	if soft:
		m.albedo_texture = _soft_dot()
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _soft_dot() -> Texture2D:
	if _mats.has("soft_dot"):
		return _mats["soft_dot"]
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_mats["soft_dot"] = t
	return t


static func _ramp(c0: Color, c1: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func make_particles(amount: int, lifetime: float, mat: Material, size: float, pm: ParticleProcessMaterial, one_shot := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, int(amount * MaterialLib.particle_quality))
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 1.0 if one_shot else 0.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _spawn_one_shot(parent: Node, p: GPUParticles3D, at: Vector3) -> GPUParticles3D:
	if parent == null or not parent.is_inside_tree():
		return p
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)  # bound method: no dangling lambda if the level unloads first
	return p


static func sparks(parent: Node, at: Vector3, normal: Vector3, intensity := 1.0) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = normal if normal.length() > 0.1 else Vector3.UP
	pm.spread = 55.0
	pm.initial_velocity_min = 3.0 * intensity
	pm.initial_velocity_max = 8.0 * intensity
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.3
	pm.scale_max = 1.0
	pm.color_ramp = _ramp(Color(1, 0.85, 0.5, 1), Color(1, 0.3, 0.05, 0))
	var p := make_particles(int(26 * intensity), 0.45, _billboard(Color(1, 0.7, 0.3), 6.0), 0.05, pm)
	_spawn_one_shot(parent, p, at)
	_flash_light(parent, at, Color(1, 0.7, 0.35), 2.5 * intensity, 0.08)


static func blood(parent: Node, at: Vector3, dir: Vector3) -> void:
	# deliberately restrained: dark, short-lived droplets, no gore
	var pm := ParticleProcessMaterial.new()
	pm.direction = (dir + Vector3.UP * 0.4).normalized() if dir.length() > 0.1 else Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, -12, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.color_ramp = _ramp(Color(0.3, 0.02, 0.02, 0.9), Color(0.15, 0.01, 0.01, 0))
	var p := make_particles(14, 0.5, _billboard(Color(0.35, 0.03, 0.03), 0.0), 0.06, pm)
	_spawn_one_shot(parent, p, at)


static func dust(parent: Node, at: Vector3, scale := 1.0) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.4 * scale
	pm.emission_ring_inner_radius = 0.1
	pm.emission_ring_height = 0.05
	pm.direction = Vector3.UP
	pm.spread = 80.0
	pm.initial_velocity_min = 0.6 * scale
	pm.initial_velocity_max = 2.0 * scale
	pm.gravity = Vector3(0, 0.3, 0)
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.scale_min = 1.0
	pm.scale_max = 2.5
	pm.color_ramp = _ramp(Color(0.5, 0.47, 0.42, 0.45), Color(0.4, 0.38, 0.35, 0))
	var p := make_particles(int(24 * scale), 1.4, _billboard(Color(0.6, 0.57, 0.52), 0.0), 0.45 * scale, pm)
	_spawn_one_shot(parent, p, at + Vector3.UP * 0.1)


static func embers_burst(parent: Node, at: Vector3, amount := 40, radius := 0.5) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = radius
	pm.direction = Vector3.UP
	pm.spread = 40.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 2.5
	pm.gravity = Vector3(0, 1.2, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.scale_min = 0.4
	pm.scale_max = 1.0
	pm.color_ramp = _ramp(Color(1, 0.75, 0.3, 1), Color(1, 0.25, 0.05, 0))
	var p := make_particles(amount, 2.2, _billboard(Color(1, 0.55, 0.2), 5.0), 0.05, pm)
	_spawn_one_shot(parent, p, at)


static func shockwave(parent: Node, at: Vector3, radius: float, fiery := false) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 48
	ring.mesh = tm
	var col := Color(1.0, 0.5, 0.15) if fiery else Color(0.85, 0.8, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col, 0.8)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	ring.material_override = m
	parent.add_child(ring)
	ring.global_position = at + Vector3.UP * 0.15
	ring.scale = Vector3(0.3, 0.6, 0.3)
	var t := ring.create_tween().set_parallel(true)
	t.tween_property(ring, "scale", Vector3(radius, 0.3, radius), 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(m, "albedo_color:a", 0.0, 0.45)
	t.chain().tween_callback(ring.queue_free)
	dust(parent, at, radius * 0.6)
	if fiery:
		embers_burst(parent, at, 80, radius * 0.6)
	_flash_light(parent, at + Vector3.UP, col, 6.0, 0.2)


static func _flash_light(parent: Node, at: Vector3, color: Color, energy: float, duration: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = 4.0
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = at
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, duration)
	t.tween_callback(l.queue_free)


static func heal_glow(target: Node3D) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.5
	pm.emission_ring_inner_radius = 0.3
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 5.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3.ZERO
	pm.color_ramp = _ramp(Color(1, 0.8, 0.45, 1), Color(1, 0.5, 0.2, 0))
	var p := make_particles(36, 1.1, _billboard(Color(1, 0.75, 0.4), 4.0), 0.07, pm)
	target.add_child(p)
	p.position = Vector3(0, 0.2, 0)
	p.emitting = true
	p.finished.connect(p.queue_free)


static func burn_on(target: Node3D) -> void:
	if target.has_node("BurnFX"):
		return
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.25, 0.8, 0.25)
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 1.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color_ramp = _ramp(Color(1, 0.6, 0.2, 0.9), Color(0.6, 0.1, 0.02, 0))
	var p := make_particles(48, 0.7, _billboard(Color(1, 0.45, 0.1), 4.0), 0.18, pm, false)
	p.name = "BurnFX"
	target.add_child(p)
	p.position = Vector3(0, 0.95, 0)
	p.emitting = true


static func burn_off(target: Node3D) -> void:
	var p := target.get_node_or_null("BurnFX")
	if p:
		p.queue_free()


static func trail_on(rig: KnightRig, length: float) -> void:
	if rig.grip.has_node("SwordTrail"):
		(rig.grip.get_node("SwordTrail") as SwordTrail).start()
		return
	var t := SwordTrail.new()
	t.name = "SwordTrail"
	t.base_offset = Vector3(0, 0, -0.25)
	t.tip_offset = Vector3(0, 0, -0.2 - length)
	rig.grip.add_child(t)
	t.start()


static func trail_off(rig: KnightRig) -> void:
	if rig and rig.grip and rig.grip.has_node("SwordTrail"):
		(rig.grip.get_node("SwordTrail") as SwordTrail).stop()


static func death_ash(parent: Node, at: Vector3, scale := 1.0) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.4, 0.9, 0.4) * scale
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 0.8, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.0
	pm.color_ramp = _ramp(Color(1, 0.6, 0.25, 1), Color(0.2, 0.18, 0.16, 0))
	var p := make_particles(int(90 * scale), 2.5, _billboard(Color(1, 0.55, 0.25), 3.0), 0.05 * scale, pm)
	_spawn_one_shot(parent, p, at + Vector3.UP * 0.9 * scale)


## Embers drawn in toward the blade while a charged attack builds.
static func charge_gather(parent: Node3D) -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE_SURFACE
	pm.emission_sphere_radius = 0.9
	pm.radial_accel_min = -6.0
	pm.radial_accel_max = -4.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.2
	pm.color_ramp = _ramp(Color(1, 0.65, 0.3, 0.0), Color(1, 0.5, 0.15, 1.0))
	var p := make_particles(40, 0.55, _billboard(Color(1, 0.55, 0.2), 5.0), 0.035, pm, false)
	p.name = "ChargeGather"
	p.emitting = false
	parent.add_child(p)
	return p


## Material-aware impact: what a blade or body striking a surface throws off.
static func impact(parent: Node, at: Vector3, normal: Vector3, surface: StringName) -> void:
	match surface:
		&"wood":
			_debris(parent, at, normal, Color(0.42, 0.3, 0.18), 14, 0.04, 3.0)
			AudioManager.play_3d(&"wood_break", at, -10.0, 0.25)
		&"metal":
			sparks(parent, at, normal, 1.2)
			AudioManager.play_3d(&"wall_clang", at, -2.0)
		&"earth":
			dust(parent, at, 0.5)
			_debris(parent, at, normal, Color(0.3, 0.27, 0.24), 10, 0.03, 2.5)
		_:
			sparks(parent, at, normal, 0.6)
			dust(parent, at, 0.4)
			_debris(parent, at, normal, Color(0.55, 0.53, 0.5), 12, 0.035, 3.5)
			AudioManager.play_3d(&"wall_clang", at, -4.0)


static func _debris(parent: Node, at: Vector3, normal: Vector3, color: Color, amount: int, size: float, speed: float) -> void:
	var pm := ParticleProcessMaterial.new()
	pm.direction = normal if normal.length() > 0.1 else Vector3.UP
	pm.spread = 50.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -12, 0)
	pm.angular_velocity_min = -400.0
	pm.angular_velocity_max = 400.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var p := make_particles(amount, 0.8, m, size, pm)
	p.draw_pass_1 = BoxMesh.new()
	(p.draw_pass_1 as BoxMesh).size = Vector3.ONE * size
	(p.draw_pass_1 as BoxMesh).material = m
	_spawn_one_shot(parent, p, at)
