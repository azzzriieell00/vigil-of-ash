class_name DamageInfo
extends RefCounted
## Everything a hurtbox needs to resolve one hit.

enum Outcome { HIT, BLOCKED, PARRIED, PERFECT_PARRIED, IGNORED, KILLED }

var attacker: Node3D
var attack: AttackData
## {"physical": float, "fire": float} after attacker scaling, before attack multiplier.
var rating: Dictionary = {"physical": 0.0, "fire": 0.0}
var poise_damage: float = 0.0
var posture_damage: float = 0.0
var status_buildup: float = 0.0
var knockback: float = 0.0
var critical: bool = false
var hit_position: Vector3
var direction: Vector3 = Vector3.FORWARD


func raw_total() -> float:
	var m := attack.damage_mult if attack else 1.0
	return (float(rating.get("physical", 0.0)) + float(rating.get("fire", 0.0))) * m
