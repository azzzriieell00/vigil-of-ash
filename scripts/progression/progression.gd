class_name Progression
extends RefCounted
## Leveling, derived stats and weapon scaling. Pure functions -> unit tested.

const ATTRIBUTES: Array[StringName] = [&"vigor", &"endurance", &"strength", &"dexterity", &"intellect", &"devotion"]
const ATTRIBUTE_INFO := {
	&"vigor": "Maximum health.",
	&"endurance": "Maximum stamina.",
	&"strength": "Physical attack with heavy weapons.",
	&"dexterity": "Physical attack with precise weapons.",
	&"intellect": "Fire attack of ember-touched weapons.",
	&"devotion": "Flask potency and resistance to burning.",
}
const START_ATTRIBUTES := {&"vigor": 12, &"endurance": 11, &"strength": 12, &"dexterity": 11, &"intellect": 8, &"devotion": 9}
const MAX_ATTRIBUTE := 99


static func level_from_attributes(attrs: Dictionary) -> int:
	var sum := 0
	for a: StringName in ATTRIBUTES:
		sum += int(attrs.get(a, 0))
	var base := 0
	for a: StringName in ATTRIBUTES:
		base += int(START_ATTRIBUTES[a])
	return 1 + sum - base


## Embers required to go from `level` to `level + 1`.
static func level_cost(level: int) -> int:
	var l := float(maxi(level, 1))
	return int(round(140.0 + 22.0 * l + 1.7 * l * l))


static func max_health(vigor: int) -> float:
	# 12 vigor ~= 455 HP; diminishing returns past 30 and 50
	var v := float(vigor)
	var hp := 250.0 + 17.0 * minf(v, 30.0)
	hp += 9.0 * clampf(v - 30.0, 0.0, 20.0)
	hp += 3.0 * maxf(v - 50.0, 0.0)
	return roundf(hp)


static func max_stamina(endurance: int) -> float:
	var e := float(endurance)
	return roundf(70.0 + 3.0 * minf(e, 35.0) + 1.0 * maxf(e - 35.0, 0.0))


## Saturating curve 0..~1 used for weapon scaling.
static func stat_factor(stat: int) -> float:
	return 1.0 - exp(-float(maxi(stat, 0)) / 30.0)


static func flask_heal(devotion: int, flask_level: int) -> float:
	return roundf(220.0 + 40.0 * flask_level + 4.0 * maxf(devotion - 9, 0))


static func upgrade_mult(upgrade: int) -> float:
	return 1.0 + 0.09 * clampi(upgrade, 0, 10)


static func upgrade_cost(next_level: int) -> int:
	return 400 * next_level + 150 * next_level * next_level


## Attack rating of a weapon for a set of attributes.
static func attack_rating(w: WeaponData, attrs: Dictionary, upgrade: int = 0) -> Dictionary:
	if w == null:
		return {"physical": 20.0, "fire": 0.0}
	var str_v := int(attrs.get(&"strength", 10))
	var dex_v := int(attrs.get(&"dexterity", 10))
	var int_v := int(attrs.get(&"intellect", 8))
	var um := upgrade_mult(upgrade)
	var phys := w.base_physical * um * (1.0 + w.scaling_str * stat_factor(str_v) + w.scaling_dex * stat_factor(dex_v))
	if str_v < w.req_str or dex_v < w.req_dex:
		phys *= 0.6  # unmet requirements: weapon is unwieldy
	var fire := 0.0
	if w.base_fire > 0.0:
		fire = w.base_fire * um * (1.0 + w.scaling_int * stat_factor(int_v))
	return {"physical": roundf(phys), "fire": roundf(fire)}
