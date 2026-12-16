class_name EnemyData
extends Resource
## Stats, perception and personality of an enemy archetype.

@export var id: StringName = &"enemy"
@export var display_name: String = "Enemy"
@export var rig_style: StringName = &"thrall"
@export var model_scale: float = 1.0
@export_group("Vitals")
@export var max_health: float = 300.0
@export var max_poise: float = 40.0
@export var max_posture: float = 100.0
@export var defense_physical: float = 60.0
@export var absorb_physical: float = 0.1
@export var absorb_fire: float = 0.0
@export var embers_reward: int = 120
@export_group("Movement")
@export var walk_speed: float = 1.6
@export var run_speed: float = 4.2
@export var turn_speed: float = 7.0
@export_group("Perception")
@export var sight_range: float = 15.0
@export_range(10, 180) var sight_half_angle: float = 60.0
@export var hearing_mult: float = 1.0
@export var leash_range: float = 28.0
@export_group("Personality")
## 0 = cautious, 1 = relentless
@export_range(0.0, 1.0) var aggression: float = 0.6
@export_range(0.0, 1.0) var block_chance: float = 0.35
@export_range(0.0, 1.0) var dodge_chance: float = 0.2
@export var retreat_health_ratio: float = 0.25
@export var preferred_range: float = 2.6
@export_group("Anatomy and behaviour")
## upright (humanoid capsule) or quadruped (horizontal body)
@export var body_shape: StringName = &"upright"
## Damage multiplier for hits landing on the back (1.0 = no weak point)
@export var weak_point_back: float = 1.0
## Lies dormant (no vision cone) until the player comes close, makes noise, or strikes it
@export var ambush: bool = false
@export var ambush_wake_range: float = 6.5
@export var vocal_alert: StringName = &"enemy_grunt"
@export var vocal_attack: StringName = &"enemy_grunt"
@export var vocal_death: StringName = &"enemy_death"
@export_group("Bestiary")
@export_multiline var bestiary_appearance: String = ""
@export var bestiary_habitat: String = ""
@export_multiline var bestiary_behaviour: String = ""
@export var bestiary_weakness: String = ""
@export_multiline var bestiary_lore: String = ""
@export_group("Combat")
@export var attack_power: float = 70.0
@export var attacks: Array[AttackData] = []
@export var weapon: WeaponData
