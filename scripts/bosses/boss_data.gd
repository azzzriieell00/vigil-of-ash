class_name BossData
extends EnemyData
## Boss-only data: phases, presentation and rewards.

@export_group("Boss")
@export var title: String = ""
@export var phase2_threshold: float = 0.5
@export var phase2_speed_mult: float = 1.18
@export var phase2_attacks: Array[AttackData] = []
@export var reward_item: StringName = &""
@export var defeated_flag: StringName = &"boss_defeated"
@export_multiline var intro_line: String = ""
@export_multiline var phase2_line: String = ""
@export_multiline var death_line: String = ""
