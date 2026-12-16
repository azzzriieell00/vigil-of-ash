class_name WeaponData
extends Resource
## A weapon's stats, scaling and moveset.

@export var id: StringName = &"weapon"
@export var display_name: String = "Weapon"
@export_multiline var description: String = ""
@export var weapon_class: StringName = &"longsword"
@export_range(0, 4) var rarity: int = 0
@export_group("Damage")
@export var base_physical: float = 100.0
@export var base_fire: float = 0.0
## Scaling coefficients (0 = none, ~1.0 = "A").
@export var scaling_str: float = 0.5
@export var scaling_dex: float = 0.5
@export var scaling_int: float = 0.0
@export var req_str: int = 8
@export var req_dex: int = 8
@export var max_upgrade: int = 5
@export_group("Guard")
@export var block_absorb: float = 0.6
@export var guard_stability: float = 35.0
@export_group("Moveset")
@export var light_combo: Array[AttackData] = []
@export var heavy: AttackData
@export var charged: AttackData
@export var critical: AttackData
@export_group("Visual")
@export var mesh_style: StringName = &"longsword"
@export var blade_length: float = 1.0
@export var hitbox_radius: float = 0.12
@export var two_handed: bool = false
@export var weight: float = 4.0


func all_attacks() -> Array[AttackData]:
	var out: Array[AttackData] = []
	out.append_array(light_combo)
	for a: AttackData in [heavy, charged, critical]:
		if a:
			out.append(a)
	return out


static func scaling_letter(v: float) -> String:
	if v >= 1.4: return "S"
	if v >= 1.0: return "A"
	if v >= 0.75: return "B"
	if v >= 0.5: return "C"
	if v >= 0.25: return "D"
	if v > 0.0: return "E"
	return "-"
