class_name ItemPickup
extends Interactable
## A glowing ember on the ground holding an item. Picked state is saved.

var pickup_id: StringName
var item_id: StringName
var count := 1


func setup(id: StringName, item: StringName, amount := 1) -> void:
	pickup_id = id
	item_id = item
	count = amount
	name = "Pickup_" + String(id)


func _ready() -> void:
	radius = 1.2
	super._ready()
	if GameState.picked_items.has(pickup_id):
		queue_free()
		return
	var core := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.12
	core.mesh = s
	core.material_override = MaterialLib.emissive(Color(1.0, 0.8, 0.5), 8.0)
	core.position = Vector3(0, 0.25, 0)
	add_child(core)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.45)
	l.light_energy = 0.8
	l.omni_range = 2.5
	l.position = Vector3(0, 0.4, 0)
	add_child(l)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.15
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3.ZERO
	pm.color_ramp = VFX._ramp(Color(1, 0.85, 0.6, 1), Color(1, 0.5, 0.2, 0))
	var p := VFX.make_particles(16, 1.6, VFX._billboard(Color(1, 0.8, 0.5), 4.0), 0.04, pm, false)
	add_child(p)
	p.position = Vector3(0, 0.25, 0)
	p.emitting = true


func prompt() -> String:
	return "Pick up"


func interact(player: Player) -> void:
	var data := DataRegistry.item(item_id)
	GameState.inventory.add(item_id, count)
	GameState.picked_items.append(pickup_id)
	AudioManager.play_2d(&"item_pickup", -2.0)
	var nm := data.display_name if data else String(item_id)
	EventBus.notification.emit(nm + ("  x%d" % count if count > 1 else ""), data.rarity_name() if data else "")
	EventBus.item_acquired.emit(item_id, count)
	disable()
	player.refresh_prompt()
	queue_free()
