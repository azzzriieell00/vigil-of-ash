class_name WeatherController
extends Node
## Ashfall / rain / thunderstorm. Rain only renders where the player is outdoors; surfaces
## wet and dry gradually (shared wetness on every weathered material); lightning briefly lights
## the world through the moon and sky, followed by thunder delayed by "distance".
## Respects Settings "flash_effects" (photosensitivity) by softening flashes.

enum Kind { ASH, RAIN, STORM }

var kind: Kind = Kind.ASH
var outdoors := true
var auto_cycle := true
var wetness := 0.0
var moon: DirectionalLight3D
var env: Environment
var rain: GPUParticles3D
var _moon_base := 1.35
var _sky_base := 1.0
var _cycle_left := 120.0
var _bolt_left := 10.0
var _flash := 0.0
var _rng := RandomNumberGenerator.new()
var lightning_strikes := 0


func setup(world_env: Environment, moon_light: DirectionalLight3D, follow: Node3D) -> void:
	env = world_env
	moon = moon_light
	_moon_base = moon.light_energy
	_sky_base = env.background_energy_multiplier
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 1, 16)
	pm.direction = Vector3(0.05, -1, 0.02)
	pm.spread = 3.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -6, 0)
	pm.collision_mode = ParticleProcessMaterial.COLLISION_DISABLED
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.76, 0.85, 0.32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	rain = VFX.make_particles(1400, 1.0, m, 1.0, pm, false)
	(rain.draw_pass_1 as QuadMesh).size = Vector2(0.012, 0.55)
	rain.name = "Rain"
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-20, -25, -20), Vector3(40, 30, 40))
	rain.emitting = false
	follow.add_child(rain)
	rain.position = Vector3(0, 12, 0)
	_rng.randomize()


func set_weather(k: Kind) -> void:
	kind = k
	_bolt_left = _rng.randf_range(4.0, 9.0)
	_apply_ambience()


func _apply_ambience() -> void:
	var raining := kind != Kind.ASH and outdoors
	AudioManager.set_ambience(&"rain_loop", -4.0 if raining else (-18.0 if kind != Kind.ASH else -80.0), 3.0)


func set_outdoors(o: bool) -> void:
	if o != outdoors:
		outdoors = o
		_apply_ambience()


func _process(delta: float) -> void:
	if moon == null:
		return
	if auto_cycle:
		_cycle_left -= delta
		if _cycle_left <= 0.0:
			_cycle_left = _rng.randf_range(90.0, 180.0)
			set_weather([Kind.ASH, Kind.RAIN, Kind.STORM][_rng.randi() % 3])
	var raining := kind != Kind.ASH
	rain.emitting = raining and outdoors
	var target := 1.0 if raining else 0.0
	wetness = move_toward(wetness, target, delta / (25.0 if raining else 60.0))
	MaterialLib.set_wetness(wetness)
	if kind == Kind.STORM:
		_bolt_left -= delta
		if _bolt_left <= 0.0:
			strike()
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 6.0, 0.0)
	var flicker := _flash * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.08))
	var cap := 1.0 if Settings.values.get("flash_effects", true) else 0.25
	moon.light_energy = _moon_base + flicker * 7.0 * cap
	env.background_energy_multiplier = _sky_base + flicker * 5.0 * cap


func strike() -> void:
	_bolt_left = _rng.randf_range(8.0, 20.0)
	_flash = 1.0
	lightning_strikes += 1
	var delay := _rng.randf_range(0.4, 2.2)
	get_tree().create_timer(delay, false).timeout.connect(_thunder)


func _thunder() -> void:
	AudioManager.play_2d(&"thunder", -6.0 if outdoors else -14.0)
	EventBus.camera_shake.emit(0.08)
