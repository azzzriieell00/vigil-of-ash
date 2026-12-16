class_name FogVeil
extends Interactable
## The Ash Veil across a boss doorway. Solid until traversed; seals behind the player.

var arena: BossArena
var width := 5.0
var height := 5.0
var _wall: StaticBody3D
var _mat: ShaderMaterial
var _sealed := false


func _ready() -> void:
	radius = 2.2
	super._ready()
	_wall = StaticBody3D.new()
	_wall.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(width, height, 0.4)
	cs.shape = b
	cs.position = Vector3(0, height * 0.5, 0)
	_wall.add_child(cs)
	add_child(_wall)
	var plane := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	plane.mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/ash_veil.gdshader")
	plane.material_override = _mat
	plane.position = Vector3(0, height * 0.5, 0)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.5, height * 0.5, 0.2)
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, -0.3, 0)
	pm.turbulence_enabled = true
	pm.color_ramp = VFX._ramp(Color(0.9, 0.8, 0.65, 0.8), Color(0.6, 0.55, 0.5, 0))
	var p := VFX.make_particles(60, 3.0, VFX._billboard(Color(0.9, 0.82, 0.7), 1.5), 0.06, pm, false)
	p.position = Vector3(0, height * 0.5, 0)
	add_child(p)
	p.emitting = true


func prompt() -> String:
	return "" if _sealed else "Pass through the Ash Veil"


func interact(player: Player) -> void:
	if _sealed or arena == null:
		return
	disable()
	player.set_busy(true)
	AudioManager.play_3d(&"fog_enter", global_position + Vector3.UP * 1.5, 2.0)
	var through := -global_basis.z
	var target := player.global_position + through * 2.6
	_wall.collision_layer = 0  # let the player pass; physics would otherwise push them back out
	var t := create_tween()
	t.tween_property(player, "global_position", Vector3(target.x, player.global_position.y, target.z), 1.1)
	await t.finished
	_wall.collision_layer = Layers.WORLD
	player.refresh_prompt()
	arena.begin_fight(player)


func seal() -> void:
	_sealed = true
	_mat.set_shader_parameter("color_b", Color(1.0, 0.45, 0.2))


func unseal() -> void:
	_sealed = false
	collision_layer = Layers.INTERACTABLE
	set_deferred("monitorable", true)
	_mat.set_shader_parameter("color_b", Color(1.0, 0.62, 0.3))


func dissolve() -> void:
	_wall.collision_layer = 0
	disable()
	var t := create_tween()
	t.tween_method(func(v): _mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 2.0)
	t.tween_callback(queue_free)
