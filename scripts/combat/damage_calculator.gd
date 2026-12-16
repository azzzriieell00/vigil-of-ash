class_name DamageCalculator
extends RefCounted
## Deterministic damage math -- no random rolls anywhere in combat.
##
## Per damage type:
##   raw      = attack_rating * attack.damage_mult * crit_mult
##   ratio    = raw / (raw + defense * DEFENSE_WEIGHT)
##   mitigated= raw * lerp(MIN_THROUGH, 1, ratio)      (flat defense, bounded)
##   final    = mitigated * (1 - absorption)          (percentage resistance)

const DEFENSE_WEIGHT := 1.5
const MIN_THROUGH := 0.1
const CRITICAL_MULT := 2.6


class Result:
	var physical: float = 0.0
	var fire: float = 0.0
	var total: float = 0.0


static func mitigate(raw: float, defense: float, absorption: float) -> float:
	if raw <= 0.0:
		return 0.0
	var ratio := raw / (raw + maxf(defense, 0.0) * DEFENSE_WEIGHT)
	var through := lerpf(MIN_THROUGH, 1.0, ratio)
	# negative absorption = weakness (e.g. wax creatures and fire), capped at double damage
	return raw * through * (1.0 - clampf(absorption, -1.0, 0.95))


## rating: {"physical": float, "fire": float}; defense: {"physical": float, "absorb_physical": float, "absorb_fire": float, "fire": float}
static func compute(rating: Dictionary, attack_mult: float, defense: Dictionary, critical: bool = false) -> Result:
	var r := Result.new()
	var mult := attack_mult * (CRITICAL_MULT if critical else 1.0)
	r.physical = mitigate(float(rating.get("physical", 0.0)) * mult, float(defense.get("physical", 0.0)), float(defense.get("absorb_physical", 0.0)))
	r.fire = mitigate(float(rating.get("fire", 0.0)) * mult, float(defense.get("fire", 0.0)), float(defense.get("absorb_fire", 0.0)))
	r.total = maxf(1.0, r.physical + r.fire) if (r.physical + r.fire) > 0.0 else 0.0
	return r


## Damage that leaks through a successful block, and the stamina it costs the defender.
static func blocked(damage: float, block_absorb: float, raw_attack: float, stability: float) -> Dictionary:
	var through := damage * (1.0 - clampf(block_absorb, 0.0, 1.0))
	var stamina := raw_attack * 0.35 * (1.0 - clampf(stability, 0.0, 99.0) / 100.0) + 8.0
	return {"damage": through, "stamina": stamina}
