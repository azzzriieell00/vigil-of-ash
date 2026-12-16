class_name AttackData
extends Resource
## One attack: frame data, costs, damage and the poses its animation is built from.
## Animation timing is generated FROM these numbers, so the visible swing always
## matches the hitbox window (see RigAnimations.build_attack).

enum HitboxMode { WEAPON, AREA }

@export var id: StringName = &"attack"
@export_group("Frame data (seconds)")
@export var startup: float = 0.35
@export var active: float = 0.15
@export var recovery: float = 0.4
## Time from start after which the next buffered action may cancel this one.
@export var cancel_after: float = 0.65
## Extra hold at full windup (delayed attacks). Included in startup.
@export var delay_hold: float = 0.0
@export_group("Animation poses")
@export var windup_pose: StringName = &"l1_windup"
@export var strike_pose: StringName = &"l1_strike"
@export var follow_pose: StringName = &"l1_follow"
@export var rest_pose: StringName = &"idle"
## Animation begins already at windup (charged release, combo continuations).
@export var starts_from_windup: bool = false
@export_group("Damage")
@export var damage_mult: float = 1.0
@export var poise_damage: float = 20.0
@export var posture_damage: float = 10.0
@export var knockback: float = 2.0
@export var fire_mult: float = 0.0
@export var status_buildup: float = 0.0
@export var hyperarmor: bool = false
@export_group("Costs and motion")
@export var stamina_cost: float = 18.0
@export var lunge_speed: float = 2.0
## Max turn speed (rad/s) while winding up. Tracking ends when the swing goes active.
@export var tracking: float = 6.0
@export_group("Hitbox")
@export var hitbox_mode: HitboxMode = HitboxMode.WEAPON
@export var area_radius: float = 2.0
@export var area_offset: Vector3 = Vector3(0, 0.5, -1.5)
@export_group("AI selection")
@export var range_min: float = 0.0
@export var range_max: float = 2.5
@export var ai_weight: float = 1.0
@export var phase_min: int = 1
## AI chains straight into this attack id when this one reaches cancel_after.
@export var follow_up: StringName = &""
@export_group("Feedback")
@export var swing_sound: StringName = &"swing_light"
@export var spawn_effect: StringName = &""


func total_time() -> float:
	return startup + active + recovery


func is_active_at(t: float) -> bool:
	return t >= startup and t < startup + active


func phase_at(t: float) -> StringName:
	if t < startup:
		return &"startup"
	if t < startup + active:
		return &"active"
	if t < total_time():
		return &"recovery"
	return &"done"


func anim_name() -> StringName:
	return StringName("atk_" + String(id))


func validate() -> PackedStringArray:
	var errs := PackedStringArray()
	if startup <= 0.0 or active <= 0.0 or recovery < 0.0:
		errs.append("%s: frame data must be positive" % id)
	if delay_hold >= startup:
		errs.append("%s: delay_hold must be shorter than startup" % id)
	if cancel_after < startup + active:
		errs.append("%s: cancel window opens before the swing finishes" % id)
	if damage_mult <= 0.0:
		errs.append("%s: damage_mult must be > 0" % id)
	return errs
