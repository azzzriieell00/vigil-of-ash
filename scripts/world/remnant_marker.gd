class_name RemnantMarker
extends Interactable
## Embers lost on death, waiting where the player fell. Dying again before
## recovering them destroys them (handled by GameState.drop_remnant).


func _ready() -> void:
	radius = 1.3
	super._ready()
	add_to_group(&"remnant")
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3.UP
	pm.spread = 15.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0, 0.4, 0)
	pm.turbulence_enabled = true
	pm.color_ramp = VFX._ramp(Color(0.6, 1.0, 0.7, 1), Color(0.2, 0.8, 0.5, 0))
	var p := VFX.make_particles(40, 1.8, VFX._billboard(Color(0.5, 1.0, 0.7), 4.0), 0.06, pm, false)
	add_child(p)
	p.position = Vector3(0, 0.4, 0)
	p.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color(0.5, 1.0, 0.7)
	l.light_energy = 1.0
	l.omni_range = 3.0
	l.position = Vector3(0, 0.6, 0)
	add_child(l)


func prompt() -> String:
	return "Reclaim your embers"


func interact(player: Player) -> void:
	var amount := GameState.recover_remnant()
	AudioManager.play_2d(&"item_pickup", 0.0)
	EventBus.notification.emit("Embers reclaimed", "+%d" % amount)
	disable()
	player.refresh_prompt()
	queue_free()
