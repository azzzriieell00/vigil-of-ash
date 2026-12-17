class_name Lantern
extends Interactable
## Ember Lantern -- the checkpoint. Kindle once, then rest to heal, refill flasks,
## level up, temper weapons and save. Resting also returns fallen enemies.

signal rested(lantern: Lantern)

var lantern_id: StringName
var display_name := "Lantern"
var _light: OmniLight3D
var _flame: MeshInstance3D
var _fx: GPUParticles3D
var _t := 0.0


func setup(id: StringName, nm: String) -> void:
	lantern_id = id
	display_name = nm
	name = String(id)


func _ready() -> void:
	super._ready()
	add_to_group(&"lanterns")
	var stone := MaterialLib.textured("cathedral_stone", Color(0.75, 0.72, 0.68), 1.4, 0.0, false)
	var iron := MaterialLib.armor("steel", Color(0.2, 0.19, 0.18), 0.25)
	_mesh(CylinderMesh.new(), stone, Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.9), func(m): m.top_radius = 0.42; m.bottom_radius = 0.5; m.height = 1.0)
	_mesh(CylinderMesh.new(), stone, Vector3(0, 0.75, 0), Vector3(0.6, 0.5, 0.6), func(m): m.top_radius = 0.35; m.bottom_radius = 0.42; m.height = 1.0)
	# iron cage: four bars, cap, ring
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		_mesh(BoxMesh.new(), iron, Vector3(cos(a) * 0.17, 1.27, sin(a) * 0.17), Vector3.ONE, func(m): m.size = Vector3(0.025, 0.55, 0.025))
	_mesh(CylinderMesh.new(), iron, Vector3(0, 1.58, 0), Vector3.ONE, func(m): m.top_radius = 0.04; m.bottom_radius = 0.24; m.height = 0.14)
	_mesh(CylinderMesh.new(), iron, Vector3(0, 1.0, 0), Vector3.ONE, func(m): m.top_radius = 0.24; m.bottom_radius = 0.24; m.height = 0.04)
	_mesh(TorusMesh.new(), iron, Vector3(0, 1.72, 0), Vector3(0.08, 0.08, 0.08), func(_m): pass).rotation_degrees.x = 90
	var flame_mat := ShaderMaterial.new()
	flame_mat.shader = preload("res://shaders/flame.gdshader")
	flame_mat.set_shader_parameter("intensity", 3.6)
	flame_mat.set_shader_parameter("seed", 0.61)
	_flame = _mesh(QuadMesh.new(), flame_mat, Vector3(0, 1.03, 0), Vector3.ONE, func(m): m.size = Vector2(0.17, 0.36); m.center_offset = Vector3(0, 0.17, 0))
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.32)
	_light.omni_range = 9.0
	_light.omni_attenuation = 1.4
	_light.shadow_enabled = true
	_light.position = Vector3(0, 1.3, 0)
	add_child(_light)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.12
	pm.direction = Vector3.UP
	pm.spread = 20.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 0.6, 0)
	pm.turbulence_enabled = true
	pm.color_ramp = VFX._ramp(Color(1, 0.75, 0.35, 1), Color(1, 0.3, 0.05, 0))
	_fx = VFX.make_particles(24, 2.5, VFX._billboard(Color(1, 0.6, 0.25), 5.0), 0.035, pm, false)
	add_child(_fx)
	_fx.position = Vector3(0, 1.25, 0)
	AudioManager.attach_loop(self, &"fire_loop", -14.0, 10.0)
	_refresh()


func _mesh(mesh: PrimitiveMesh, mat: Material, pos: Vector3, scl: Vector3, init: Callable) -> MeshInstance3D:
	init.call(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	add_child(mi)
	return mi


func is_lit() -> bool:
	return GameState.discovered_lanterns.has(lantern_id)


func _refresh() -> void:
	var lit := is_lit()
	_flame.visible = lit
	_fx.emitting = lit
	_light.light_energy = 2.2 if lit else 0.15


func _process(delta: float) -> void:
	_t += delta
	if is_lit():
		_light.light_energy = 2.2 + sin(_t * 9.0) * 0.15 + sin(_t * 23.0) * 0.1
		_flame.scale = Vector3(1, 1.0 + sin(_t * 12.0) * 0.05, 1)


func prompt() -> String:
	return "Rest at %s" % display_name if is_lit() else "Kindle the lantern"


func interact(player: Player) -> void:
	if not is_lit():
		GameState.discover_lantern(lantern_id)
		GameState.last_lantern = lantern_id
		AudioManager.play_3d(&"lantern_kindle", global_position + Vector3.UP, 2.0, 0.0)
		VFX.embers_burst(get_parent(), global_position + Vector3.UP * 1.2, 60, 0.3)
		EventBus.banner.emit("LANTERN KINDLED", Color(1.0, 0.7, 0.35))
		_refresh()
		SaveManager.save_game()
		player.refresh_prompt()
		return
	rested.emit(self)


func spawn_transform() -> Transform3D:
	var fwd := global_basis.z
	var pos := global_position + fwd * 1.6
	return Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), pos)
