class_name Player
extends CharacterBody3D
## Third-person Soulslike character controller.
## Locomotion, stamina, attacks (light combo / heavy / charged / critical),
## dodge roll with i-frames, backstep, guard, parry, flask, jumping, fall damage,
## hit reactions and death. Gameplay timing drives the AnimationTree, never the reverse.

enum State { FREE, ATTACK, CHARGING, ROLL, BACKSTEP, PARRY, HIT, STAGGER, DRINK, LAND, DEAD, BUSY }

const WALK_SPEED := 2.0
const RUN_SPEED := 4.4
const SPRINT_SPEED := 6.8
const LOCK_SPEED := 3.3
const GUARD_SPEED := 1.8
const ACCEL := 14.0
const AIR_ACCEL := 2.5
const DECEL := 18.0
const GRAVITY := 24.0
const JUMP_VELOCITY := 6.4
const TURN_RATE := 12.0
const SPRINT_DRAIN := 14.0
const ROLL_TIME := 0.66
const ROLL_IFRAMES := Vector2(0.06, 0.44)
const ROLL_COST := 18.0
const BACKSTEP_TIME := 0.45
const BACKSTEP_IFRAMES := Vector2(0.04, 0.22)
const PARRY_TIME := 0.5
const PARRY_WINDOW := Vector2(0.06, 0.28)
const PERFECT_PARRY_WINDOW := Vector2(0.06, 0.14)
const PARRY_COST := 14.0
const DRINK_TIME := 1.1
const DRINK_HEAL_AT := 0.55
const BUFFER_TIME := 0.32
const SAFE_FALL := 4.5
const LETHAL_FALL := 12.0
const CHARGE_MAX := 1.2
const CHARGE_MIN := 0.32
const CRIT_RANGE := 1.7

var state: State = State.FREE
var state_time := 0.0
var rig: KnightRig
var model: Node3D
var camera_rig: CameraRig
var health: HealthComponent
var stamina: StaminaComponent
var poise: BalanceMeter
var status: StatusComponent
var hitbox: Hitbox
var hurtbox: Hurtbox
var weapon: WeaponData

var current_attack: AttackData
var combo_index := 0
## Increments every time an attack starts (lets AI react once per swing).
var attack_serial := 0
var guarding := false
var _guard_blend := 0.0
var _queued: StringName = &""
var _queued_at := -10.0
var _clock := 0.0
var _roll_dir := Vector3.FORWARD
var _air_peak_y := 0.0
var _was_on_floor := true
var _drink_healed := false
var _knockback := Vector3.ZERO
var _step_accum := 0.0
var _noise_accum := 0.0
var _crit_target: Node3D
var _crit_applied := false
var _last_safe_pos := Vector3.ZERO
var _interactables: Array[Node] = []
var input_enabled := true
## Equip-load tier changes how the keeper rolls: light = quick & long i-frames, heavy = a slow tumble.
var load_tier: StringName = &"medium"
const ROLL_TIERS := {&"light": [1.12, 0.92, 1.1, 0.85], &"medium": [1.0, 1.0, 1.0, 1.0], &"heavy": [0.72, 1.25, 0.7, 1.4]}  # speed, duration, iframe scale, stamina
## Test hook: when set, replaces analog movement input.
var debug_move_input := Vector2.ZERO
var use_debug_input := false


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = Layers.PLAYER_BODY
	collision_mask = Layers.WORLD | Layers.ENEMY_BODY
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.45
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	add_child(col)

	model = Node3D.new()
	model.name = "Model"
	add_child(model)
	rig = KnightRig.new()
	model.add_child(rig)
	rig.build(&"ashen_lord", &"")
	_build_signature_fx()

	# The keeper's ember sigil glows faintly: keeps the character readable in the dark.
	var glow := OmniLight3D.new()
	glow.name = "SigilGlow"
	glow.light_color = Color(1.0, 0.68, 0.4)
	glow.light_energy = 0.7
	glow.omni_range = 4.5
	glow.omni_attenuation = 1.5
	glow.shadow_enabled = false
	glow.position = Vector3(0, 1.45, -0.45)
	model.add_child(glow)

	health = HealthComponent.new()
	health.name = "Health"
	add_child(health)
	stamina = StaminaComponent.new()
	stamina.name = "Stamina"
	add_child(stamina)
	poise = BalanceMeter.new()
	poise.name = "Poise"
	add_child(poise)
	status = StatusComponent.new()
	status.name = "Status"
	add_child(status)
	status.damage_callback = func(a: float): _take_raw_damage(a)
	status.buildup_changed.connect(func(s, v, m): EventBus.status_buildup_changed.emit(s, v, m))
	status.proc_started.connect(func(_s): VFX.burn_on(self))
	status.proc_ended.connect(func(_s): VFX.burn_off(self))
	health.changed.connect(func(c, m): EventBus.player_health_changed.emit(c, m))
	stamina.changed.connect(func(c, m): EventBus.player_stamina_changed.emit(c, m))
	health.died.connect(_on_died)

	hurtbox = Hurtbox.new()
	var hcap := CapsuleShape3D.new()
	hcap.radius = 0.4
	hcap.height = 1.75
	hurtbox.setup(self, Layers.Team.PLAYER, hcap, Vector3(0, 0.9, 0))
	add_child(hurtbox)

	var detector := Area3D.new()
	detector.name = "InteractDetector"
	detector.collision_layer = 0
	detector.collision_mask = Layers.INTERACTABLE
	var ds := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.6
	ds.shape = sph
	ds.position = Vector3(0, 0.9, 0)
	detector.add_child(ds)
	detector.area_entered.connect(func(a): _interactables.append(a); _update_prompt())
	detector.area_exited.connect(func(a): _interactables.erase(a); _update_prompt())
	add_child(detector)

	apply_stats(true)
	equip_weapon(GameState.equipped_weapon)
	refresh_appearance()
	_last_safe_pos = global_position


# ------------------------------------------------------------------ signature look and glow
var _glow_flash := 0.0
var _weapon_glow := 0.0
var _charge_fx: GPUParticles3D
## Recoil when a swing strikes a wall (weapons never pass through level geometry).
var _recoil_checked := false
var _inscription_light: OmniLight3D
var _cloak_ash: GPUParticles3D


func _build_signature_fx() -> void:
	_inscription_light = OmniLight3D.new()
	_inscription_light.name = "InscriptionLight"
	_inscription_light.light_color = Color(1.0, 0.5, 0.18)
	_inscription_light.omni_range = 3.0
	_inscription_light.light_energy = 0.0
	_inscription_light.shadow_enabled = false
	_inscription_light.position = Vector3(0, 1.3, -0.3)
	model.add_child(_inscription_light)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.35, 0.05, 0.05)
	pm.direction = Vector3(0, 0.5, 1)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0, 0.4, 0)
	pm.turbulence_enabled = true
	pm.color_ramp = VFX._ramp(Color(0.55, 0.52, 0.48, 0.8), Color(0.3, 0.28, 0.26, 0))
	_cloak_ash = VFX.make_particles(40, 1.6, VFX._billboard(Color(0.6, 0.56, 0.5), 0.0), 0.035, pm, false)
	_cloak_ash.local_coords = false
	_cloak_ash.emitting = false
	if not rig.cloak_segments.is_empty():
		rig.cloak_segments[-1].add_child(_cloak_ash)
		_cloak_ash.position = Vector3(0, -0.5, 0)


func refresh_appearance() -> void:
	var a := GameState.appearance()
	rig.set_appearance(a["body"], a["head"])


func toggle_helmet() -> void:
	GameState.set_flag(&"helmet_hidden", not GameState.has_flag(&"helmet_hidden"))
	refresh_appearance()


## Inscriptions breathe slowly at rest, gather while charging, flare on criticals and perfect parries.
func flare_inscriptions(amount := 4.5) -> void:
	_glow_flash = maxf(_glow_flash, amount)


func _update_signature(delta: float) -> void:
	_glow_flash = move_toward(_glow_flash, 0.0, delta * 4.0)
	var base := 0.3 + 0.12 * sin(_clock * 1.6)
	if state == State.CHARGING:
		base = lerpf(0.6, 3.2, clampf(state_time / CHARGE_MAX, 0.0, 1.0))
	var e := maxf(base, _glow_flash)
	rig.set_inscription_glow(e)
	_inscription_light.light_energy = maxf(e - 0.4, 0.0) * 0.45
	var blade := 0.0
	if state == State.CHARGING:
		blade = lerpf(0.5, 5.0, clampf(state_time / CHARGE_MAX, 0.0, 1.0))
	elif state == State.ATTACK and current_attack and current_attack.phase_at(state_time) != &"recovery":
		blade = 2.5 + _glow_flash
	_weapon_glow = move_toward(_weapon_glow, blade, delta * 14.0)
	if rig.weapon_model and rig.weapon_model.has_meta(&"rune_material"):
		(rig.weapon_model.get_meta(&"rune_material") as StandardMaterial3D).emission_energy_multiplier = _weapon_glow
		var bl := rig.weapon_model.get_node_or_null("BladeLight") as OmniLight3D
		if bl:
			bl.light_energy = _weapon_glow * 0.35
	if _charge_fx == null and rig.grip:
		_charge_fx = VFX.charge_gather(rig.grip)
		_charge_fx.position = Vector3(0, 0, -0.6)
	if _charge_fx:
		_charge_fx.emitting = state == State.CHARGING
	if _cloak_ash:
		_cloak_ash.emitting = Vector2(velocity.x, velocity.z).length() > RUN_SPEED + 0.5


func attach_camera(cam: CameraRig) -> void:
	camera_rig = cam


## Re-derive health/stamina/poise from GameState (after level-up, equipment change).
func apply_stats(fill: bool) -> void:
	health.setup(GameState.max_health(), fill)
	stamina.setup(GameState.max_stamina())
	if GameState.equipped_armor.values().has(&"ring_of_the_wick"):
		stamina.regen_per_sec = 58.0
	var armor := GameState.armor_totals()
	poise.setup(20.0 + float(armor["poise"]), false)
	load_tier = GameState.load_tier()
	status.resistance = clampf(float(GameState.attributes.get(&"devotion", 9)) * 0.02, 0.0, 0.6)


func equip_weapon(id: StringName) -> void:
	weapon = DataRegistry.weapon(id)
	if weapon == null:
		push_error("Player: unknown weapon %s" % id)
		return
	if rig.weapon_model:
		rig.weapon_model.queue_free()
	rig.weapon_model = WeaponVisual.build(weapon.mesh_style)
	rig.grip.add_child(rig.weapon_model)
	if rig.anim_tree == null:
		var attacks: Array[AttackData] = []
		for wid in DataRegistry.all(&"weapons").keys():
			var w := DataRegistry.weapon(wid)
			if w:
				attacks.append_array(w.all_attacks())
		rig.setup_animations(attacks)
	for a in weapon.all_attacks():
		rig.ensure_attack(a)
	if hitbox:
		hitbox.queue_free()
	hitbox = Hitbox.new()
	hitbox.name = "WeaponHitbox"
	hitbox.setup(self, Layers.Team.PLAYER)
	var cap := CapsuleShape3D.new()
	cap.radius = weapon.hitbox_radius
	cap.height = weapon.blade_length
	var xf := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90)), Vector3(0, 0, -0.15 - weapon.blade_length * 0.5))
	hitbox.add_shape(cap, xf)
	rig.grip.add_child(hitbox)
	rig.meshes.clear()
	rig._collect_meshes(rig)


# ------------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
	_clock += delta
	state_time += delta
	stamina.guarding = guarding
	if state != State.DEAD:
		stamina.tick(delta)
		poise.tick(delta)
		status.tick(delta)
	_read_buffered_input()
	match state:
		State.FREE: _state_free(delta)
		State.ATTACK: _state_attack(delta)
		State.CHARGING: _state_charging(delta)
		State.ROLL: _state_roll(delta)
		State.BACKSTEP: _state_backstep(delta)
		State.PARRY: _state_timed(delta, PARRY_TIME)
		State.HIT: _state_timed(delta, 0.42)
		State.STAGGER: _state_timed(delta, 1.05)
		State.LAND: _state_timed(delta, 0.45)
		State.DRINK: _state_drink(delta)
		State.DEAD, State.BUSY: _decelerate(delta, DECEL)
	_apply_gravity_and_move(delta)
	_update_guard_visual(delta)
	_update_signature(delta)
	_footsteps(delta)


func _move_input() -> Vector2:
	if not input_enabled:
		return Vector2.ZERO
	if use_debug_input:
		return debug_move_input
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func _world_dir(inp: Vector2) -> Vector3:
	var b := camera_rig.move_basis() if camera_rig else Basis.IDENTITY
	var d := b * Vector3(inp.x, 0, inp.y)
	d.y = 0.0
	return d.normalized() * minf(inp.length(), 1.0) if d.length() > 0.001 else Vector3.ZERO


func _read_buffered_input() -> void:
	if not input_enabled or get_tree().paused:
		return
	for action in [&"attack_light", &"attack_heavy", &"dodge", &"parry", &"use_item", &"jump"]:
		if Input.is_action_just_pressed(action):
			queue_action(action)
	if Input.is_action_just_pressed("lock_on") and camera_rig:
		camera_rig.toggle_lock()
	if Input.is_action_just_pressed("interact") and state == State.FREE:
		interact()
	if Input.is_action_just_pressed("switch_weapon") and state == State.FREE:
		_cycle_weapon()
	if Input.is_action_just_pressed("toggle_helmet") and state == State.FREE:
		toggle_helmet()
	guarding = Input.is_action_pressed("block") and state in [State.FREE] and is_on_floor()


func queue_action(action: StringName) -> void:
	_queued = action
	_queued_at = _clock


func _take_queued() -> StringName:
	if _queued != &"" and _clock - _queued_at <= BUFFER_TIME:
		var a := _queued
		_queued = &""
		return a
	_queued = &""
	return &""


func _peek_queued() -> StringName:
	return _queued if _clock - _queued_at <= BUFFER_TIME else &""


func _set_state(s: State) -> void:
	state = s
	state_time = 0.0
	if s != State.ATTACK and hitbox:
		hitbox.deactivate()


# ------------------------------------------------------------------ FREE
func _state_free(delta: float) -> void:
	var inp := _move_input()
	var dir := _world_dir(inp)
	var locked := camera_rig != null and camera_rig.lock_target != null
	var sprinting := Input.is_action_pressed("sprint") and inp.length() > 0.3 and is_on_floor() and stamina.can_act() and not guarding
	if use_debug_input:
		sprinting = false
	var walking := Input.is_action_pressed("walk")
	var speed := RUN_SPEED
	if guarding:
		speed = GUARD_SPEED
	elif sprinting:
		speed = SPRINT_SPEED
		if not stamina.drain(SPRINT_DRAIN, delta):
			sprinting = false
		_noise_accum += delta
		if _noise_accum > 0.5:
			_noise_accum = 0.0
			EventBus.noise_emitted.emit(global_position, 9.0, self)
	elif locked:
		speed = LOCK_SPEED
	elif walking or inp.length() < 0.5:
		speed = WALK_SPEED * maxf(inp.length() * 2.0, 0.5) if not walking else WALK_SPEED
	var target := dir * speed
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(target, (accel if target.length() > 0.01 else DECEL) * speed * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	# facing
	if locked and not sprinting:
		_face_towards(camera_rig.lock_target.global_position, delta, TURN_RATE)
	elif dir.length() > 0.05:
		_face_dir(dir, delta, TURN_RATE)
	# locomotion blend in model space
	var local := model.global_basis.inverse() * hv
	var bx := clampf(local.x / LOCK_SPEED, -1.0, 1.0) * 0.6
	var by := -local.z / RUN_SPEED
	if sprinting:
		by = 1.7
	rig.set_locomotion(Vector2(bx, clampf(by, -0.6, 1.7)))
	if not is_on_floor():
		if rig.current_state() != &"fall" and global_position.y < _air_peak_y - 1.2:
			rig.play(&"fall")
	elif rig.current_state() != &"loco":
		rig.play(&"loco")
	# actions
	var q := _peek_queued()
	if q == &"":
		return
	if not is_on_floor():
		return
	_take_queued()
	match q:
		&"attack_light": try_light_attack()
		&"attack_heavy": try_heavy_attack()
		&"dodge": try_dodge()
		&"parry": try_parry()
		&"use_item": try_drink()
		&"jump": try_jump()


func _face_dir(dir: Vector3, delta: float, rate: float) -> void:
	var target_yaw := atan2(-dir.x, -dir.z)
	model.rotation.y = lerp_angle(model.rotation.y, target_yaw, 1.0 - exp(-rate * delta))


func _face_towards(p: Vector3, delta: float, rate: float) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() > 0.05:
		_face_dir(to.normalized(), delta, rate)


func model_yaw() -> float:
	return model.rotation.y


func forward() -> Vector3:
	return -model.global_basis.z


func _decelerate(delta: float, rate: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, rate * delta * 6.0)
	velocity.x = hv.x
	velocity.z = hv.z


# ------------------------------------------------------------------ actions
func try_light_attack() -> bool:
	if not stamina.can_act() or weapon == null:
		return false
	var crit := _find_critical_target()
	if crit:
		_start_critical(crit)
		return true
	combo_index = 0
	return _start_attack(weapon.light_combo[0])


func try_heavy_attack() -> bool:
	if not stamina.can_act() or weapon == null:
		return false
	_set_state(State.CHARGING)
	rig.play(&"charge")
	return true


func _start_attack(a: AttackData) -> bool:
	if a == null or not stamina.spend(a.stamina_cost):
		return false
	current_attack = a
	attack_serial += 1
	_recoil_checked = false
	_set_state(State.ATTACK)
	rig.play(a.anim_name(), true)
	return true


func try_dodge() -> bool:
	if not stamina.can_act():
		return false
	var inp := _move_input()
	stamina.spend(ROLL_COST)
	if inp.length() < 0.2:
		_set_state(State.BACKSTEP)
		rig.play(&"backstep", true)
		AudioManager.play_3d(&"footstep_stone", global_position, -4.0)
		return true
	stamina.spend(ROLL_COST * (float(ROLL_TIERS[load_tier][3]) - 1.0))
	_roll_dir = _world_dir(inp).normalized()
	model.rotation.y = atan2(-_roll_dir.x, -_roll_dir.z)
	_set_state(State.ROLL)
	rig.play(&"roll", true)
	AudioManager.play_3d(&"roll", global_position, -2.0)
	return true


func try_parry() -> bool:
	if not stamina.can_act():
		return false
	stamina.spend(PARRY_COST)
	_set_state(State.PARRY)
	rig.play(&"parry", true)
	return true


func try_drink() -> bool:
	if not GameState.use_flask():
		AudioManager.play_2d(&"ui_back", -8.0)
		return false
	_drink_healed = false
	_set_state(State.DRINK)
	rig.play(&"drink", true)
	return true


func try_jump() -> bool:
	if not is_on_floor() or not stamina.can_act():
		return false
	stamina.spend(12.0)
	velocity.y = JUMP_VELOCITY
	rig.play(&"fall")
	return true


func interact() -> void:
	_interactables = _interactables.filter(func(n): return is_instance_valid(n))
	if _interactables.is_empty():
		return
	var best: Node = _interactables[0]
	for n in _interactables:
		if (n as Node3D).global_position.distance_to(global_position) < (best as Node3D).global_position.distance_to(global_position):
			best = n
	if best.has_method("interact"):
		best.interact(self)
	_update_prompt()


func _update_prompt() -> void:
	_interactables = _interactables.filter(func(n): return is_instance_valid(n))
	var text := ""
	for n in _interactables:
		if n.has_method("prompt") and n.prompt() != "":
			text = n.prompt()
			break
	EventBus.interaction_prompt.emit(text)


func refresh_prompt() -> void:
	_update_prompt()


func _cycle_weapon() -> void:
	var weapons := GameState.inventory.of_category(ItemData.Category.WEAPON)
	if weapons.size() < 2:
		return
	var i := weapons.find(GameState.equipped_weapon)
	var next := weapons[(i + 1) % weapons.size()]
	if GameState.equip_weapon(next):
		equip_weapon(next)
		EventBus.notification.emit(DataRegistry.item(next).display_name, "Equipped")


# ------------------------------------------------------------------ ATTACK
func _state_attack(delta: float) -> void:
	var a := current_attack
	var t := state_time
	var phase := a.phase_at(t)
	if phase == &"startup":
		var target := _tracking_point()
		if target != Vector3.INF:
			_face_towards(target, delta, a.tracking)
	var lunge := 0.0
	if t < a.startup + a.active:
		lunge = a.lunge_speed * clampf(t / maxf(a.startup, 0.01), 0.0, 1.0)
	var hv := forward() * lunge
	velocity.x = move_toward(velocity.x, hv.x, 30.0 * delta)
	velocity.z = move_toward(velocity.z, hv.z, 30.0 * delta)
	if not _crit_target and a.is_active_at(t) and _check_blade_against_world(a):
		return
	if _crit_target:
		_process_critical(t)
	elif a.is_active_at(t):
		if not hitbox.is_active():
			hitbox.activate(a)
			AudioManager.play_3d(a.swing_sound, global_position + Vector3.UP, -3.0)
			VFX.trail_on(rig, weapon.blade_length)
	elif hitbox.is_active():
		hitbox.deactivate()
		VFX.trail_off(rig)
	if t >= a.cancel_after:
		var q := _peek_queued()
		if q == &"attack_light" and not _crit_target and weapon.light_combo.size() > 0 and stamina.can_act():
			_take_queued()
			combo_index = (combo_index + 1) % weapon.light_combo.size()
			_start_attack(weapon.light_combo[combo_index])
			return
		elif q in [&"dodge", &"attack_heavy", &"parry", &"use_item"]:
			_finish_attack()
			_take_queued()
			match q:
				&"dodge": try_dodge()
				&"attack_heavy": try_heavy_attack()
				&"parry": try_parry()
				&"use_item": try_drink()
			return
	if t >= a.total_time():
		_finish_attack()
		combo_index = 0


## Ray from hilt to tip against level geometry. Walls stop the swing with a recoil; floors and
## the like only throw sparks/dust (a heavy blow may touch the ground in its follow-through).
func _check_blade_against_world(a: AttackData) -> bool:
	if rig.grip == null or weapon == null:
		return false
	# cast from the chest (never inside a wall even when pressed against one) to the blade tip
	var from := global_position + Vector3.UP * 1.3
	var to := rig.grip.global_transform * Vector3(0, 0, -0.15 - weapon.blade_length)
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	q.exclude = [get_rid()]
	q.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var collider := hit["collider"] as Node
	if collider and collider.is_in_group(&"breakables"):
		return false  # crates are meant to be smashed: let the hitbox handle them
	var surface: StringName = collider.get_meta(&"surface", &"stone") if collider else &"stone"
	var n: Vector3 = hit["normal"]
	if _recoil_checked:
		return false
	_recoil_checked = true
	VFX.impact(get_parent(), hit["position"], n, surface)
	if absf(n.y) > 0.7 or a.hyperarmor:
		return false
	# deflected: the blade bounces off the wall and the keeper staggers back
	hitbox.deactivate()
	VFX.trail_off(rig)
	current_attack = null
	_set_state(State.HIT)
	state_time = 0.05
	rig.play(&"guard_hit", true)
	_knockback = -forward() * 2.0
	EventBus.camera_shake.emit(0.2)
	EventBus.noise_emitted.emit(global_position, 10.0, self)
	recoil_count += 1
	return true


var recoil_count := 0


func _finish_attack() -> void:
	hitbox.deactivate()
	VFX.trail_off(rig)
	_crit_target = null
	current_attack = null
	_set_state(State.FREE)
	rig.play(&"loco")


func _tracking_point() -> Vector3:
	if camera_rig and camera_rig.lock_target and is_instance_valid(camera_rig.lock_target):
		return camera_rig.lock_target.global_position
	var dir := _world_dir(_move_input())
	if dir.length() > 0.2:
		return global_position + dir
	return Vector3.INF


func _state_charging(delta: float) -> void:
	_decelerate(delta, DECEL)
	var target := _tracking_point()
	if target != Vector3.INF:
		_face_towards(target, delta, 5.0)
	var held := Input.is_action_pressed("attack_heavy") and not use_debug_input
	if use_debug_input:
		held = state_time < debug_charge_time
	if held and state_time < CHARGE_MAX:
		return
	var a: AttackData = weapon.charged if state_time >= CHARGE_MIN else weapon.heavy
	if a == weapon.charged:
		flare_inscriptions(3.5)
	if a == weapon.heavy:
		_set_state(State.FREE)
	if not _start_attack(a):
		_set_state(State.FREE)
		rig.play(&"loco")


var debug_charge_time := 0.0


# ------------------------------------------------------------------ critical hits
func _find_critical_target() -> Node3D:
	for e in get_tree().get_nodes_in_group(&"enemies"):
		var n := e as Node3D
		if not is_instance_valid(n) or not n.has_method("critical_kind"):
			continue
		var to := n.global_position - global_position
		to.y = 0
		if to.length() > CRIT_RANGE:
			continue
		var kind: StringName = n.critical_kind(self)
		if kind != &"":
			return n
	return null


func _start_critical(target: Node3D) -> void:
	if weapon.critical == null:
		return
	_crit_target = target
	_crit_applied = false
	var to := target.global_position - global_position
	to.y = 0
	model.rotation.y = atan2(-to.x, -to.z)
	# step into a consistent striking distance
	global_position = target.global_position - to.normalized() * 1.15
	target.begin_critical(self)
	flare_inscriptions(5.0)
	current_attack = weapon.critical
	_set_state(State.ATTACK)
	rig.play(current_attack.anim_name(), true)
	EventBus.camera_shake.emit(0.25)


func _process_critical(t: float) -> void:
	if not _crit_applied and t >= current_attack.startup:
		_crit_applied = true
		if is_instance_valid(_crit_target):
			var info := build_damage_info(current_attack)
			info.critical = true
			info.hit_position = _crit_target.global_position + Vector3.UP * 1.2
			info.direction = forward()
			_crit_target.receive_hit(info)
			AudioManager.play_3d(&"hit_flesh", info.hit_position, 2.0)
			VFX.blood(get_parent(), info.hit_position, forward())
			EventBus.hit_stop.emit(0.12)
			EventBus.camera_shake.emit(0.5)


# ------------------------------------------------------------------ evasion / misc states
func roll_time() -> float:
	return ROLL_TIME * float(ROLL_TIERS[load_tier][1])


func _state_roll(delta: float) -> void:
	var tier: Array = ROLL_TIERS[load_tier]
	var t := state_time / roll_time()
	var speed := lerpf(7.6, 2.4, clampf(t * 1.3, 0.0, 1.0)) * float(tier[0]) if t < 0.85 else 0.0
	velocity.x = _roll_dir.x * speed
	velocity.z = _roll_dir.z * speed
	if state_time >= roll_time() * 0.78:
		var q := _peek_queued()
		if q == &"attack_light":
			_take_queued()
			_set_state(State.FREE)
			try_light_attack()
			return
	if state_time >= roll_time():
		_set_state(State.FREE)
		rig.play(&"loco")


func _state_backstep(delta: float) -> void:
	var speed := 5.5 if state_time < 0.25 else 0.0
	var back := -forward()
	velocity.x = back.x * speed
	velocity.z = back.z * speed
	if state_time >= BACKSTEP_TIME:
		_set_state(State.FREE)
		rig.play(&"loco")


func _state_timed(delta: float, duration: float) -> void:
	if _knockback.length() > 0.05:
		velocity.x = _knockback.x
		velocity.z = _knockback.z
		_knockback = _knockback.move_toward(Vector3.ZERO, 14.0 * delta)
	else:
		_decelerate(delta, DECEL)
	if state_time >= duration:
		_set_state(State.FREE)
		rig.play(&"loco")


func _state_drink(delta: float) -> void:
	var dir := _world_dir(_move_input())
	velocity.x = dir.x * 1.2
	velocity.z = dir.z * 1.2
	if not _drink_healed and state_time >= DRINK_HEAL_AT:
		_drink_healed = true
		health.heal(GameState.flask_heal())
		AudioManager.play_3d(&"flask_drink", global_position, -2.0)
		VFX.heal_glow(self)
	if state_time >= DRINK_TIME:
		_set_state(State.FREE)
		rig.play(&"loco")


func is_invulnerable() -> bool:
	match state:
		State.ROLL:
			return state_time >= ROLL_IFRAMES.x and state_time <= ROLL_IFRAMES.y * float(ROLL_TIERS[load_tier][2])
		State.BACKSTEP:
			return state_time >= BACKSTEP_IFRAMES.x and state_time <= BACKSTEP_IFRAMES.y
		State.DEAD, State.BUSY:
			return true
	return false


func parry_quality() -> int:
	if state != State.PARRY:
		return 0
	if state_time >= PERFECT_PARRY_WINDOW.x and state_time <= PERFECT_PARRY_WINDOW.y:
		return 2
	if state_time >= PARRY_WINDOW.x and state_time <= PARRY_WINDOW.y:
		return 1
	return 0


func _has_hyperarmor() -> bool:
	return state == State.ATTACK and current_attack != null and current_attack.hyperarmor \
		and state_time >= current_attack.startup * 0.4 and state_time < current_attack.startup + current_attack.active


# ------------------------------------------------------------------ damage
func build_damage_info(a: AttackData) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = self
	info.attack = a
	info.rating = GameState.attack_rating()
	info.poise_damage = a.poise_damage
	info.posture_damage = a.posture_damage
	info.knockback = a.knockback
	return info


func can_hit(target: Node) -> bool:
	return target != self and (target.is_in_group(&"enemies") or target.is_in_group(&"breakables"))


func on_hit_result(outcome: DamageInfo.Outcome, target: Node3D, info: DamageInfo) -> void:
	match outcome:
		DamageInfo.Outcome.HIT, DamageInfo.Outcome.KILLED:
			EventBus.hit_stop.emit(0.07 if not current_attack or not current_attack.hyperarmor else 0.1)
			EventBus.camera_shake.emit(0.18)
			EventBus.noise_emitted.emit(global_position, 14.0, self)
		DamageInfo.Outcome.BLOCKED:
			EventBus.camera_shake.emit(0.1)


func receive_hit(info: DamageInfo) -> DamageInfo.Outcome:
	if state == State.DEAD or is_invulnerable():
		return DamageInfo.Outcome.IGNORED
	var from_front := _is_in_front(info.attacker)
	var pq := parry_quality()
	if pq > 0 and from_front and info.attack and info.attack.hitbox_mode == AttackData.HitboxMode.WEAPON:
		AudioManager.play_3d(&"parry", info.hit_position, 2.0)
		VFX.sparks(get_parent(), info.hit_position, -info.direction, 2.0)
		EventBus.hit_stop.emit(0.14 if pq == 2 else 0.08)
		EventBus.camera_shake.emit(0.2)
		if pq == 2:
			stamina.restore(PARRY_COST)  # perfect timing refunds the parry's stamina
			flare_inscriptions(4.0)
		return DamageInfo.Outcome.PERFECT_PARRIED if pq == 2 else DamageInfo.Outcome.PARRIED
	var defense := GameState.armor_totals()
	var result := DamageCalculator.compute(_scaled_rating(info), info.attack.damage_mult if info.attack else 1.0, defense, info.critical)
	if guarding and from_front and state == State.FREE:
		var blocked := DamageCalculator.blocked(result.total, weapon.block_absorb, info.raw_total(), weapon.guard_stability)
		stamina.spend(blocked["stamina"])
		AudioManager.play_3d(&"block", info.hit_position, 0.0)
		VFX.sparks(get_parent(), info.hit_position, -info.direction, 1.0)
		_take_raw_damage(blocked["damage"])
		if health.is_dead:
			return DamageInfo.Outcome.KILLED
		if stamina.current <= 0.0:
			_guard_break(info)
		else:
			rig.play(&"guard_hit", true)
			_knockback = info.direction * minf(info.knockback * 0.5, 3.0)
			_set_state(State.HIT)
			state_time = 0.2
		return DamageInfo.Outcome.BLOCKED
	_take_raw_damage(result.total)
	if info.status_buildup > 0.0:
		status.add_buildup(StatusComponent.BURN, info.status_buildup)
	AudioManager.play_3d(&"hit_flesh", info.hit_position, 0.0)
	AudioManager.play_3d(&"hit_metal", info.hit_position, -4.0)
	VFX.blood(get_parent(), info.hit_position, info.direction)
	EventBus.camera_shake.emit(0.35)
	EventBus.hit_stop.emit(0.06)
	rig.flash()
	if health.is_dead:
		return DamageInfo.Outcome.KILLED
	var poise_broken := poise.apply(info.poise_damage)
	if _has_hyperarmor() and not poise_broken:
		return DamageInfo.Outcome.HIT
	_interrupt_actions()
	_knockback = info.direction * info.knockback
	if info.knockback >= 6.0:
		_set_state(State.STAGGER)
		rig.play(&"stagger", true)
	else:
		_set_state(State.HIT)
		rig.play(&"hit", true)
	return DamageInfo.Outcome.HIT


func _scaled_rating(info: DamageInfo) -> Dictionary:
	var r := info.rating.duplicate()
	if info.attack and info.attack.fire_mult > 0.0:
		r["fire"] = float(r.get("fire", 0.0)) + float(r.get("physical", 0.0)) * info.attack.fire_mult
		r["physical"] = float(r["physical"]) * (1.0 - info.attack.fire_mult)
	return r


func _guard_break(info: DamageInfo) -> void:
	_interrupt_actions()
	_set_state(State.STAGGER)
	rig.play(&"stagger", true)
	_knockback = info.direction * 2.0
	EventBus.camera_shake.emit(0.4)


func _interrupt_actions() -> void:
	if hitbox:
		hitbox.deactivate()
	VFX.trail_off(rig)
	_crit_target = null
	current_attack = null
	guarding = false


func _take_raw_damage(amount: float) -> void:
	health.apply_damage(amount)


func _is_in_front(attacker: Node3D) -> bool:
	if attacker == null:
		return true
	var to := attacker.global_position - global_position
	to.y = 0
	return to.length() < 0.01 or forward().dot(to.normalized()) > cos(deg_to_rad(70))


func _on_died() -> void:
	_interrupt_actions()
	_set_state(State.DEAD)
	rig.play(&"death", true)
	AudioManager.play_2d(&"death_sting", -2.0)
	status.clear()
	if camera_rig:
		camera_rig.set_lock(null)
	EventBus.player_died.emit()


func is_dead() -> bool:
	return state == State.DEAD


func last_safe_position() -> Vector3:
	return _last_safe_pos


func respawn_at(xform: Transform3D) -> void:
	global_position = xform.origin
	model.rotation.y = xform.basis.get_euler().y
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	apply_stats(true)
	health.revive(1.0)
	poise.reset()
	status.clear()
	GameState.refill_flasks()
	_set_state(State.FREE)
	rig.play(&"loco")
	_air_peak_y = global_position.y
	_last_safe_pos = global_position
	if camera_rig:
		camera_rig.snap_behind(model.rotation.y)
	EventBus.player_respawned.emit()


func set_busy(busy: bool, anim: StringName = &"") -> void:
	if busy:
		_interrupt_actions()
		_set_state(State.BUSY)
		if anim != &"":
			rig.play(anim, true)
	elif state == State.BUSY:
		_set_state(State.FREE)
		rig.play(&"loco")


# ------------------------------------------------------------------ physics, falling, feedback
func _apply_gravity_and_move(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		_air_peak_y = maxf(_air_peak_y, global_position.y)
	move_and_slide()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_on_landed(_air_peak_y - global_position.y)
	if on_floor:
		_air_peak_y = global_position.y
		if state == State.FREE and get_floor_normal().y > 0.8:
			_last_safe_pos = global_position
	_was_on_floor = on_floor
	if global_position.y < -40.0 and state != State.DEAD:
		health.apply_damage(health.current + 1.0)


func _on_landed(height: float) -> void:
	if height < 1.0:
		return
	AudioManager.play_3d(&"land", global_position, -2.0 + minf(height, 6.0))
	EventBus.noise_emitted.emit(global_position, 6.0 + height * 2.0, self)
	if height >= LETHAL_FALL:
		health.apply_damage(health.current + 1.0)
		return
	if height >= SAFE_FALL and state != State.DEAD:
		health.apply_damage((height - SAFE_FALL) * 70.0)
		VFX.dust(get_parent(), global_position, 1.5)
		if not health.is_dead:
			_set_state(State.LAND)
			rig.play(&"land", true)
			EventBus.camera_shake.emit(0.3)
	elif state == State.FREE:
		rig.play(&"loco")


func _update_guard_visual(delta: float) -> void:
	var target := 1.0 if guarding else 0.0
	_guard_blend = move_toward(_guard_blend, target, delta * 8.0)
	rig.set_guard(_guard_blend)


func _footsteps(delta: float) -> void:
	if not is_on_floor() or state in [State.DEAD, State.ROLL]:
		return
	var sp := Vector2(velocity.x, velocity.z).length()
	if sp < 0.5:
		_step_accum = 0.0
		return
	_step_accum += delta * sp
	var stride := 1.5 if sp < 5.0 else 1.9
	if _step_accum >= stride:
		_step_accum = 0.0
		AudioManager.play_3d(StringName("footstep_" + String(surface_below())), global_position, -10.0 + minf(sp, 7.0))
		if sp > 5.0:
			EventBus.noise_emitted.emit(global_position, 5.0, self)


## Surface under the feet: stone | earth | wood (from the collider's "surface" meta).
func surface_below() -> StringName:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.6, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit["collider"] == null:
		return &"stone"
	var s: StringName = (hit["collider"] as Node).get_meta(&"surface", &"stone")
	match s:
		&"earth", &"wood":
			return s
		&"floor":
			return &"stone"
	return &"stone"


func lock_point() -> Vector3:
	return global_position + Vector3.UP * 1.3
