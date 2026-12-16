extends SceneTree
## Regenerates every data resource (.tres) and the audio bus layout.
## Run:  godot --headless --path . --script res://tools/generate_data.gd
## The .tres files are the source of truth for tuning afterwards (edit them in
## the Godot inspector); this script documents the original balance pass.


func _init() -> void:
	var ok := true
	ok = _weapons() and ok
	ok = _enemies() and ok
	ok = _boss() and ok
	ok = _items() and ok
	ok = _bus_layout() and ok
	print("generate_data: ", "OK" if ok else "FAILED")
	quit(0 if ok else 1)


func _save(res: Resource, path: String) -> bool:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("save failed %s: %s" % [path, error_string(err)])
		return false
	print("  wrote ", path)
	return true


static func atk(id: String, poses: Array, startup: float, active: float, recovery: float, opts := {}) -> AttackData:
	var a := AttackData.new()
	a.id = StringName(id)
	a.windup_pose = poses[0]
	a.strike_pose = poses[1]
	a.follow_pose = poses[2]
	a.startup = startup
	a.active = active
	a.recovery = recovery
	a.cancel_after = startup + active + recovery * 0.55
	for k in opts:
		a.set(k, opts[k])
	return a


const L1 := [&"l1_windup", &"l1_strike", &"l1_follow"]
const L2 := [&"l2_windup", &"l2_strike", &"l2_follow"]
const THRUST := [&"thrust_windup", &"thrust_strike", &"thrust_follow"]
const HEAVY := [&"heavy_windup", &"heavy_strike", &"heavy_follow"]
const SWEEP := [&"sweep_windup", &"sweep_strike", &"sweep_follow"]
const LEAP := [&"crouch_windup", &"heavy_strike", &"heavy_follow"]
const CHARGED := [&"charge_hold", &"heavy_strike", &"heavy_follow"]


func _weapons() -> bool:
	var ok := true
	var ls := WeaponData.new()
	ls.id = &"longsword"
	ls.display_name = "Vigil Longsword"
	ls.description = "Issued to the last watch of Oremund's lantern-keepers. Balanced, honest steel.\n\nThe pommel is hollow; keepers sealed a pinch of lantern ash inside, so that some part of the flame would go wherever they fell."
	ls.weapon_class = &"longsword"
	ls.base_physical = 110.0
	ls.scaling_str = 0.45
	ls.scaling_dex = 0.55
	ls.req_str = 10
	ls.req_dex = 10
	ls.block_absorb = 0.62
	ls.guard_stability = 38.0
	ls.mesh_style = &"longsword"
	ls.blade_length = 1.05
	ls.light_combo = [
		atk("ls_light_1", L1, 0.28, 0.14, 0.42, {"damage_mult": 1.0, "poise_damage": 18, "posture_damage": 12, "stamina_cost": 16, "lunge_speed": 2.6, "tracking": 9.0}),
		atk("ls_light_2", L2, 0.24, 0.14, 0.44, {"damage_mult": 1.0, "poise_damage": 18, "posture_damage": 12, "stamina_cost": 16, "lunge_speed": 2.6, "tracking": 9.0, "starts_from_windup": true}),
		atk("ls_light_3", THRUST, 0.32, 0.12, 0.52, {"damage_mult": 1.15, "poise_damage": 24, "posture_damage": 16, "stamina_cost": 20, "lunge_speed": 4.2, "tracking": 7.0}),
	]
	ls.heavy = atk("ls_heavy", HEAVY, 0.55, 0.16, 0.6, {"damage_mult": 1.55, "poise_damage": 42, "posture_damage": 30, "stamina_cost": 30, "lunge_speed": 2.2, "tracking": 5.0, "hyperarmor": true, "swing_sound": &"swing_heavy", "knockback": 4.0})
	ls.charged = atk("ls_charged", CHARGED, 0.16, 0.16, 0.62, {"damage_mult": 2.15, "poise_damage": 65, "posture_damage": 48, "stamina_cost": 10, "lunge_speed": 3.0, "tracking": 2.0, "hyperarmor": true, "starts_from_windup": true, "swing_sound": &"swing_heavy", "knockback": 6.0})
	ls.critical = atk("ls_critical", THRUST, 0.38, 0.12, 0.9, {"damage_mult": 1.0, "poise_damage": 999, "posture_damage": 0, "stamina_cost": 0, "lunge_speed": 0.0, "tracking": 12.0, "hyperarmor": true})
	ok = _save(ls, "res://resources/weapons/longsword.tres") and ok

	var dg := WeaponData.new()
	dg.id = &"penitent_dagger"
	dg.display_name = "Penitent's Mercy"
	dg.description = "A narrow blade carried by penitents of the Bell. Meant for the gap beneath a gorget.\n\nThose who confessed to the Warden were handed one, so the bell would not be the last thing they heard."
	dg.weapon_class = &"dagger"
	dg.rarity = 1
	dg.base_physical = 74.0
	dg.scaling_str = 0.15
	dg.scaling_dex = 0.95
	dg.req_str = 6
	dg.req_dex = 12
	dg.block_absorb = 0.4
	dg.guard_stability = 18.0
	dg.mesh_style = &"dagger"
	dg.blade_length = 0.5
	dg.light_combo = [
		atk("dg_light_1", L1, 0.18, 0.1, 0.3, {"damage_mult": 1.0, "poise_damage": 10, "posture_damage": 8, "stamina_cost": 11, "lunge_speed": 3.0, "tracking": 10.0}),
		atk("dg_light_2", L2, 0.16, 0.1, 0.3, {"damage_mult": 1.0, "poise_damage": 10, "posture_damage": 8, "stamina_cost": 11, "lunge_speed": 3.0, "tracking": 10.0, "starts_from_windup": true}),
		atk("dg_light_3", THRUST, 0.2, 0.1, 0.36, {"damage_mult": 1.1, "poise_damage": 14, "posture_damage": 10, "stamina_cost": 13, "lunge_speed": 5.0, "tracking": 8.0}),
	]
	dg.heavy = atk("dg_heavy", THRUST, 0.4, 0.12, 0.45, {"damage_mult": 1.45, "poise_damage": 26, "posture_damage": 20, "stamina_cost": 22, "lunge_speed": 6.0, "tracking": 6.0})
	dg.charged = atk("dg_charged", CHARGED, 0.14, 0.14, 0.5, {"damage_mult": 1.9, "poise_damage": 40, "posture_damage": 30, "stamina_cost": 8, "lunge_speed": 4.0, "tracking": 2.0, "starts_from_windup": true})
	dg.critical = atk("dg_critical", THRUST, 0.3, 0.12, 0.7, {"damage_mult": 1.25, "poise_damage": 999, "stamina_cost": 0, "lunge_speed": 0.0, "tracking": 12.0, "hyperarmor": true})
	ok = _save(dg, "res://resources/weapons/penitent_dagger.tres") and ok

	var gs := WeaponData.new()
	gs.id = &"keepers_greatsword"
	gs.display_name = "Greatsword of the Last Watch"
	gs.description = "Too heavy for most keepers; carried by the watch-captain on the walls. Swung in wide arcs that clear a stair or a doorway.\n\nIts edge was never sharpened. It was not meant to cut, only to hold a line."
	gs.weapon_class = &"greatsword"
	gs.rarity = 2
	gs.base_physical = 168.0
	gs.scaling_str = 0.95
	gs.scaling_dex = 0.25
	gs.req_str = 16
	gs.req_dex = 9
	gs.block_absorb = 0.75
	gs.guard_stability = 55.0
	gs.mesh_style = &"greatsword"
	gs.blade_length = 1.45
	gs.hitbox_radius = 0.14
	gs.two_handed = true
	gs.weight = 12.0
	gs.light_combo = [
		atk("gs_light_1", SWEEP, 0.5, 0.2, 0.62, {"damage_mult": 1.0, "poise_damage": 38, "posture_damage": 22, "stamina_cost": 26, "lunge_speed": 1.8, "tracking": 6.0, "swing_sound": &"swing_heavy", "knockback": 3.0}),
		atk("gs_light_2", HEAVY, 0.55, 0.18, 0.66, {"damage_mult": 1.1, "poise_damage": 42, "posture_damage": 26, "stamina_cost": 28, "lunge_speed": 1.6, "tracking": 5.0, "swing_sound": &"swing_heavy", "knockback": 3.5}),
	]
	gs.heavy = atk("gs_heavy", HEAVY, 0.8, 0.2, 0.8, {"damage_mult": 1.6, "poise_damage": 70, "posture_damage": 45, "stamina_cost": 38, "lunge_speed": 2.0, "tracking": 4.0, "hyperarmor": true, "swing_sound": &"swing_heavy", "knockback": 6.0})
	gs.charged = atk("gs_charged", CHARGED, 0.2, 0.2, 0.85, {"damage_mult": 2.3, "poise_damage": 95, "posture_damage": 65, "stamina_cost": 14, "lunge_speed": 2.4, "tracking": 2.0, "hyperarmor": true, "starts_from_windup": true, "swing_sound": &"swing_heavy", "knockback": 7.0})
	gs.critical = atk("gs_critical", THRUST, 0.45, 0.14, 1.0, {"damage_mult": 1.1, "poise_damage": 999, "stamina_cost": 0, "lunge_speed": 0.0, "tracking": 12.0, "hyperarmor": true})
	ok = _save(gs, "res://resources/weapons/keepers_greatsword.tres") and ok

	var tw := WeaponData.new()
	tw.id = &"thrall_blade"
	tw.display_name = "Notched Thrall Blade"
	tw.mesh_style = &"rusted_sword"
	tw.blade_length = 0.9
	ok = _save(tw, "res://resources/weapons/thrall_blade.tres") and ok

	var cl := WeaponData.new()
	cl.id = &"warden_clapper"
	cl.display_name = "Clapper of the Stilled Bell"
	cl.mesh_style = &"clapper"
	cl.blade_length = 1.75
	cl.hitbox_radius = 0.26
	cl.two_handed = true
	ok = _save(cl, "res://resources/weapons/warden_clapper.tres") and ok
	return ok


func _thrall_attacks() -> Array[AttackData]:
	return [
		atk("th_slash", L1, 0.55, 0.16, 0.7, {"damage_mult": 1.0, "poise_damage": 22, "lunge_speed": 2.2, "tracking": 5.0, "range_max": 2.4, "ai_weight": 3.0, "knockback": 2.5}),
		atk("th_backhand", L2, 0.5, 0.16, 0.65, {"damage_mult": 0.95, "poise_damage": 20, "lunge_speed": 2.0, "tracking": 5.0, "range_max": 2.3, "ai_weight": 2.0, "follow_up": &"th_slash"}),
		atk("th_overhead", HEAVY, 0.85, 0.18, 0.9, {"damage_mult": 1.4, "poise_damage": 40, "lunge_speed": 1.6, "tracking": 4.0, "range_max": 2.6, "ai_weight": 1.5, "swing_sound": &"swing_heavy", "knockback": 4.0}),
		atk("th_lunge", THRUST, 0.62, 0.22, 0.95, {"damage_mult": 1.15, "poise_damage": 28, "lunge_speed": 6.5, "tracking": 3.5, "range_min": 2.6, "range_max": 5.5, "ai_weight": 2.0}),
		atk("th_delayed", HEAVY, 1.3, 0.18, 0.9, {"delay_hold": 0.5, "damage_mult": 1.35, "poise_damage": 40, "lunge_speed": 1.4, "tracking": 3.0, "range_max": 2.5, "ai_weight": 0.8, "swing_sound": &"swing_heavy"}),
	]


func _enemies() -> bool:
	var e := EnemyData.new()
	e.id = &"hollow_thrall"
	e.display_name = "Hollow Thrall"
	e.rig_style = &"thrall"
	e.max_health = 360.0
	e.max_poise = 45.0
	e.max_posture = 130.0
	e.defense_physical = 60.0
	e.absorb_physical = 0.08
	e.embers_reward = 180
	e.walk_speed = 1.7
	e.run_speed = 4.3
	e.sight_range = 16.0
	e.sight_half_angle = 60.0
	e.aggression = 0.6
	e.block_chance = 0.3
	e.dodge_chance = 0.2
	e.attack_power = 78.0
	e.attacks = _thrall_attacks()
	e.weapon = load("res://resources/weapons/thrall_blade.tres")
	e.bestiary_appearance = "A corpse of Oremund in rusted mail and a rotting hood. Two embers burn where its eyes were."
	e.bestiary_habitat = "Everywhere the Vesper's toll no longer reaches: courtyards, naves, corridors."
	e.bestiary_behaviour = "Patrols as it did in life. Sees in a narrow cone, hears armour and running feet, shouts to rouse its kin. Takes turns attacking; may raise its guard or step back when you wind up."
	e.bestiary_weakness = "Slow, readable swings. Parry the slash; strike its back while it searches."
	e.bestiary_lore = "Thralls are not wicked. They are tired, and the bell that let them rest has stopped."
	var ok := _save(e, "res://resources/enemies/hollow_thrall.tres")

	var v := e.duplicate(true) as EnemyData
	v.id = &"thrall_vanguard"
	v.display_name = "Thrall Vanguard"
	v.max_health = 520.0
	v.max_poise = 70.0
	v.max_posture = 170.0
	v.embers_reward = 320
	v.model_scale = 1.1
	v.aggression = 0.85
	v.block_chance = 0.45
	v.dodge_chance = 0.1
	v.attack_power = 92.0
	v.run_speed = 4.6
	v.attacks = _thrall_attacks()
	v.bestiary_appearance = "A broad thrall in heavier plate, still wearing a sergeant's sash."
	v.bestiary_habitat = "The Nave of the Stilled Bell, walking the aisle it once guarded."
	v.bestiary_behaviour = "Relentless and quick to guard. Presses the attack and rarely retreats."
	v.bestiary_weakness = "Guard breaks under heavy blows; ripostes end it quickly."
	v.bestiary_lore = "Some old orders outlive the mind that obeyed them."
	ok = _save(v, "res://resources/enemies/thrall_vanguard.tres") and ok

	var jaws := WeaponData.new()
	jaws.id = &"hound_jaws"
	jaws.display_name = "Tallow Jaws"
	jaws.mesh_style = &""
	jaws.blade_length = 0.55
	jaws.hitbox_radius = 0.28
	ok = _save(jaws, "res://resources/weapons/hound_jaws.tres") and ok
	var h := EnemyData.new()
	h.id = &"tallow_hound"
	h.display_name = "Tallow Hound"
	h.rig_style = &"hound"
	h.body_shape = &"quadruped"
	h.max_health = 240.0
	h.max_poise = 22.0
	h.max_posture = 90.0
	h.defense_physical = 35.0
	h.absorb_physical = 0.0
	h.absorb_fire = -0.35
	h.embers_reward = 140
	h.walk_speed = 1.8
	h.run_speed = 6.2
	h.turn_speed = 9.0
	h.sight_range = 14.0
	h.sight_half_angle = 70.0
	h.hearing_mult = 1.4
	h.aggression = 0.8
	h.block_chance = 0.0
	h.dodge_chance = 0.35
	h.retreat_health_ratio = 0.2
	h.preferred_range = 3.2
	h.attack_power = 55.0
	h.ambush = true
	h.weak_point_back = 1.5
	h.vocal_alert = &"hound_howl"
	h.vocal_attack = &"hound_snarl"
	h.vocal_death = &"hound_growl"
	h.weapon = jaws
	h.attacks = [
		atk("hd_snap", [&"bite_wind", &"bite", &"bite_follow"], 0.45, 0.14, 0.55, {"damage_mult": 0.85, "poise_damage": 15, "lunge_speed": 3.0, "tracking": 7.0, "range_max": 2.0, "ai_weight": 3.0, "swing_sound": &"hound_bite"}),
		atk("hd_lunge", [&"crouch", &"bite", &"bite_follow"], 0.6, 0.2, 0.8, {"damage_mult": 1.0, "poise_damage": 25, "lunge_speed": 8.0, "tracking": 4.0, "range_min": 2.5, "range_max": 6.5, "ai_weight": 2.5, "swing_sound": &"hound_bite"}),
		atk("hd_claw", [&"rear", &"claw", &"bite_follow"], 0.7, 0.18, 0.75, {"damage_mult": 1.15, "poise_damage": 30, "lunge_speed": 2.0, "tracking": 5.0, "range_max": 2.4, "ai_weight": 2.0, "knockback": 4.0, "swing_sound": &"swing_light"}),
		atk("hd_pounce", [&"crouch", &"air", &"claw"], 0.95, 0.3, 1.0, {"damage_mult": 1.3, "poise_damage": 45, "lunge_speed": 9.0, "tracking": 3.0, "range_min": 4.0, "range_max": 9.0, "ai_weight": 1.5, "knockback": 5.0, "swing_sound": &"hound_snarl"}),
	]
	h.bestiary_appearance = "A gaunt, eyeless hound of grave-wax slumped over charred bone. Candle wicks still burn along its spine."
	h.bestiary_habitat = "Graveyards. It lies curled among the headstones like a heap of melted candles."
	h.bestiary_behaviour = "Lies dormant until something comes close or makes noise, then howls to wake the pack. Circles, darts in to bite, leaps from far away, and springs back out of reach."
	h.bestiary_weakness = "Its burning wick-spine: blows to the back cut deep. Wax does not love fire. Staggers easily."
	h.bestiary_lore = "Mourners left candles on the graves of the Vigil. When the dead rose, the wax followed them -- warm, shapeless and hungry for the heat of the living."
	ok = _save(h, "res://resources/enemies/tallow_hound.tres") and ok
	return ok


func _boss() -> bool:
	var b := BossData.new()
	b.id = &"calvaine"
	b.display_name = "Calvaine, the Bell-Warden"
	b.title = "Keeper of the Stilled Bell"
	b.rig_style = &"warden"
	b.model_scale = 2.3
	b.max_health = 2600.0
	b.max_poise = 150.0
	b.max_posture = 460.0
	b.defense_physical = 80.0
	b.absorb_physical = 0.1
	b.absorb_fire = 0.5
	b.embers_reward = 3200
	b.walk_speed = 2.2
	b.run_speed = 5.4
	b.turn_speed = 3.2
	b.sight_range = 60.0
	b.sight_half_angle = 180.0
	b.aggression = 0.7
	b.attack_power = 118.0
	b.weapon = load("res://resources/weapons/warden_clapper.tres")
	b.attacks = [
		atk("b_sweep", SWEEP, 0.95, 0.3, 1.0, {"damage_mult": 1.0, "poise_damage": 60, "lunge_speed": 1.5, "tracking": 2.2, "range_max": 6.0, "ai_weight": 3.0, "knockback": 6.0, "swing_sound": &"swing_boss"}),
		atk("b_slam", HEAVY, 1.1, 0.2, 1.3, {"damage_mult": 1.4, "poise_damage": 80, "lunge_speed": 2.0, "tracking": 2.6, "range_max": 5.0, "ai_weight": 2.5, "knockback": 7.0, "swing_sound": &"swing_boss", "spawn_effect": &"shockwave", "area_radius": 3.4, "area_offset": Vector3(0, 0.3, -4.0)}),
		atk("b_charge", THRUST, 0.95, 0.38, 1.1, {"damage_mult": 1.2, "poise_damage": 70, "lunge_speed": 10.0, "tracking": 1.8, "range_min": 6.0, "range_max": 13.0, "ai_weight": 2.0, "knockback": 8.0, "swing_sound": &"swing_boss"}),
		atk("b_delayed_slam", HEAVY, 1.75, 0.2, 1.3, {"delay_hold": 0.75, "damage_mult": 1.5, "poise_damage": 80, "lunge_speed": 2.0, "tracking": 2.0, "range_max": 5.0, "ai_weight": 1.0, "knockback": 7.0, "swing_sound": &"swing_boss", "spawn_effect": &"shockwave", "area_radius": 3.4, "area_offset": Vector3(0, 0.3, -4.0)}),
		atk("b_sweep_return", L2, 0.6, 0.28, 1.0, {"damage_mult": 0.9, "poise_damage": 50, "lunge_speed": 1.0, "tracking": 2.0, "range_max": 6.0, "ai_weight": 0.0, "knockback": 5.0, "swing_sound": &"swing_boss"}),
	]
	b.attacks[0].follow_up = &"b_sweep_return"
	b.phase2_attacks = [
		atk("b_leap", LEAP, 1.25, 0.25, 1.4, {"damage_mult": 1.6, "poise_damage": 90, "lunge_speed": 0.0, "tracking": 3.0, "range_min": 6.0, "range_max": 18.0, "ai_weight": 2.5, "phase_min": 2, "knockback": 8.0, "swing_sound": &"swing_boss", "spawn_effect": &"leap_shockwave", "area_radius": 4.2, "area_offset": Vector3(0, 0.3, -3.5)}),
		atk("b_ember_wake", HEAVY, 1.05, 0.2, 1.2, {"damage_mult": 1.2, "fire_mult": 0.5, "status_buildup": 45.0, "poise_damage": 70, "lunge_speed": 1.5, "tracking": 2.6, "range_min": 2.5, "range_max": 15.0, "ai_weight": 2.2, "phase_min": 2, "knockback": 6.0, "swing_sound": &"swing_boss", "spawn_effect": &"fire_wave", "area_radius": 3.0, "area_offset": Vector3(0, 0.3, -4.0)}),
		atk("b_burning_sweep", SWEEP, 0.85, 0.3, 0.9, {"damage_mult": 1.05, "fire_mult": 0.35, "status_buildup": 30.0, "poise_damage": 60, "lunge_speed": 2.0, "tracking": 2.4, "range_max": 6.0, "ai_weight": 2.5, "phase_min": 2, "knockback": 6.0, "swing_sound": &"swing_boss", "follow_up": &"b_slam"}),
	]
	b.phase2_threshold = 0.5
	b.phase2_speed_mult = 1.15
	b.reward_item = &"stilled_clapper"
	b.defeated_flag = &"calvaine_defeated"
	b.intro_line = "Another lantern come to gutter in my belfry. Kneel. The bell will not ring for you."
	b.phase2_line = "You would wake it? Then burn, as the city burned when it last tolled!"
	b.death_line = "...so quiet. Was it always... this quiet..."
	b.bestiary_appearance = "A towering warden in blackened bronze and crimson, a small bell worn as a helm, the torn clapper of the great bell in her hands."
	b.bestiary_habitat = "The Belfry atop the cathedral of Oremund, beside the fallen Vesper."
	b.bestiary_behaviour = "Wide sweeps and crushing slams that crack the stone into shockwaves. Wounded, she roars, sets the clapper alight, leaps across the belfry and drives waves of fire along the floor."
	b.bestiary_weakness = "Shockwaves are low: jump them or roll through. Her charge commits her; her slams leave long openings."
	b.bestiary_lore = "She silenced the Vesper so that the deep would stop answering. Every walking corpse in Oremund is the price she chose to pay."
	return _save(b, "res://resources/bosses/calvaine.tres")


static func item(id: String, nm: String, cat: ItemData.Category, desc: String, opts := {}) -> ItemData:
	var it := ItemData.new()
	it.id = StringName(id)
	it.display_name = nm
	it.category = cat
	it.description = desc
	for k in opts:
		it.set(k, opts[k])
	return it


func _items() -> bool:
	var items: Array[ItemData] = [
		item("longsword", "Vigil Longsword", ItemData.Category.WEAPON, "Standard arms of the lantern-keepers. See weapon details.", {"weapon": load("res://resources/weapons/longsword.tres"), "icon_color": Color(0.8, 0.8, 0.85)}),
		item("penitent_dagger", "Penitent's Mercy", ItemData.Category.WEAPON, "A narrow blade carried by penitents of the Bell.", {"weapon": load("res://resources/weapons/penitent_dagger.tres"), "rarity": 1, "icon_color": Color(0.75, 0.7, 0.6)}),
		item("keepers_greatsword", "Greatsword of the Last Watch", ItemData.Category.WEAPON, "A watch-captain's greatsword.", {"weapon": load("res://resources/weapons/keepers_greatsword.tres"), "rarity": 2, "icon_color": Color(0.7, 0.7, 0.72)}),
		item("ember_shard", "Ember Shard", ItemData.Category.UPGRADE, "A sliver of a lantern that went out with its keeper still inside. Tempers a weapon at a lantern.", {"max_stack": 20, "rarity": 1, "icon_color": Color(1.0, 0.55, 0.2)}),
		item("ashen_vial", "Ashen Vial", ItemData.Category.UPGRADE, "Ash from the first lantern, sealed in glass. Rest at a lantern to add one charge to the Ember Flask.", {"max_stack": 5, "rarity": 2, "icon_color": Color(0.85, 0.8, 0.7)}),
		item("keepers_remnant", "Keeper's Remnant", ItemData.Category.CONSUMABLE, "The banked embers of a fallen keeper. Crush it to claim 450 embers.", {"max_stack": 10, "embers_value": 450, "icon_color": Color(0.95, 0.65, 0.3)}),
		item("rusted_key", "Rusted Chapel Key", ItemData.Category.KEY, "Opens a side door in the Nave of the Stilled Bell.", {"icon_color": Color(0.6, 0.45, 0.3)}),
		item("wardens_psalter", "The Warden's Psalter", ItemData.Category.LORE, "A hymnal with every verse struck through but one, written in the Warden's hand:\n\n\"Ring, and the deep remembers us. Be silent, and the dead forget to lie down. There is no third bell.\"\n\nSealed behind a wall that was never there.", {"rarity": 2, "icon_color": Color(0.7, 0.6, 0.45)}),
		item("stilled_clapper", "Clapper of the Stilled Bell", ItemData.Category.LORE, "The tongue of the great bell of Oremund, torn out by its own warden.\n\nWhile the bell rang, the dead of the city slept. Calvaine silenced it to spare the living its terrible voice -- and the dead have walked ever since.", {"rarity": 3, "icon_color": Color(0.9, 0.6, 0.3)}),
		item("ashen_visor", "Visor of the Ashen Vigil", ItemData.Category.ARMOR, "Blackened steel drawn to a point over the face. The eye-slits hold no eyes, only embers.\n\nThe last keepers sealed their oaths into their armour with gold and fire. The words are still burning.", {"weight": 4.5, "armor_slot": ItemData.ArmorSlot.HEAD, "visual": &"helm_visor", "rarity": 3, "defense_physical": 8, "absorb_physical": 0.06, "absorb_fire": 0.05, "poise": 5, "icon_color": Color(0.85, 0.65, 0.35)}),
		item("ashen_plate", "Plate of the Ashen Vigil", ItemData.Category.ARMOR, "Layered blackened plate inlaid with gold filigree and a band of oath-runes. Heavy, and heavier with every name it carries.", {"weight": 11.0, "armor_slot": ItemData.ArmorSlot.CHEST, "visual": &"set_ashen", "rarity": 3, "defense_physical": 16, "absorb_physical": 0.13, "absorb_fire": 0.1, "poise": 14, "icon_color": Color(0.85, 0.65, 0.35)}),
		item("ashen_gauntlets", "Gauntlets of the Ashen Vigil", ItemData.Category.ARMOR, "Gold-banded gauntlets. The knuckles are worn smooth.", {"weight": 3.5, "armor_slot": ItemData.ArmorSlot.HANDS, "rarity": 3, "defense_physical": 5, "absorb_physical": 0.04, "absorb_fire": 0.03, "poise": 3, "icon_color": Color(0.85, 0.65, 0.35)}),
		item("ashen_greaves", "Greaves of the Ashen Vigil", ItemData.Category.ARMOR, "Spurred knee-guards and pointed sabatons.", {"weight": 6.5, "armor_slot": ItemData.ArmorSlot.LEGS, "rarity": 3, "defense_physical": 9, "absorb_physical": 0.07, "absorb_fire": 0.05, "poise": 8, "icon_color": Color(0.85, 0.65, 0.35)}),
		item("vigil_helm", "Vigil Greathelm", ItemData.Category.ARMOR, "Lantern-keeper's helm. The slit is narrow; keepers were taught to listen.", {"weight": 3.5, "visual": &"helm_greathelm", "armor_slot": ItemData.ArmorSlot.HEAD, "defense_physical": 6, "absorb_physical": 0.05, "absorb_fire": 0.03, "poise": 4, "icon_color": Color(0.7, 0.7, 0.75)}),
		item("vigil_cuirass", "Vigil Cuirass", ItemData.Category.ARMOR, "Plate over mail, chased with a single ember sigil.", {"weight": 9.0, "visual": &"set_vigil", "armor_slot": ItemData.ArmorSlot.CHEST, "defense_physical": 14, "absorb_physical": 0.12, "absorb_fire": 0.08, "poise": 12, "icon_color": Color(0.7, 0.7, 0.75)}),
		item("vigil_gauntlets", "Vigil Gauntlets", ItemData.Category.ARMOR, "Articulated steel gauntlets.", {"weight": 2.5, "armor_slot": ItemData.ArmorSlot.HANDS, "defense_physical": 4, "absorb_physical": 0.03, "absorb_fire": 0.02, "poise": 3, "icon_color": Color(0.7, 0.7, 0.75)}),
		item("vigil_greaves", "Vigil Greaves", ItemData.Category.ARMOR, "Greaves and sabatons. Heavy on stairs, worse in mud.", {"weight": 5.0, "armor_slot": ItemData.ArmorSlot.LEGS, "defense_physical": 8, "absorb_physical": 0.07, "absorb_fire": 0.05, "poise": 7, "icon_color": Color(0.7, 0.7, 0.75)}),
		item("ring_of_the_wick", "Ring of the Long Wick", ItemData.Category.ARMOR, "A ring of braided wick. Its wearer's breath comes slow and even. Increases stamina recovery.", {"armor_slot": ItemData.ArmorSlot.RING, "rarity": 2, "icon_color": Color(0.95, 0.85, 0.55)}),
	]
	var ok := true
	for it in items:
		ok = _save(it, "res://resources/items/%s.tres" % it.id) and ok
	return ok


func _bus_layout() -> bool:
	var layout := AudioBusLayout.new()
	# Build via AudioServer then snapshot, so the layout format is exactly what Godot expects.
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(1)
	var names := ["Music", "SFX", "Ambience", "UI", "Voice", "CathedralReverb"]
	for n in names:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, n)
		AudioServer.set_bus_send(idx, &"Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.85
	rev.damping = 0.45
	rev.spread = 0.8
	rev.wet = 0.45
	rev.dry = 0.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("CathedralReverb"), rev)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -12.0
	comp.ratio = 3.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("SFX"), comp)
	var lim := AudioEffectHardLimiter.new()
	AudioServer.add_bus_effect(0, lim)
	layout = AudioServer.generate_bus_layout()
	return _save(layout, "res://assets/audio/default_bus_layout.tres")
