extends Node
## Global signal hub. Systems emit here instead of holding references to each other.

@warning_ignore_start("unused_signal")
signal player_health_changed(current: float, maximum: float)
signal player_stamina_changed(current: float, maximum: float)
signal player_died
signal player_respawned
signal embers_changed(amount: int)
signal flask_changed(charges: int, maximum: int)
signal status_buildup_changed(status: StringName, value: float, maximum: float)

signal noise_emitted(position: Vector3, radius: float, source: Node)
signal enemy_killed(enemy: Node, embers: int)
signal damage_dealt(target: Node, amount: float, position: Vector3, critical: bool)

signal boss_encounter_started(boss: Node, display_name: String)
signal boss_health_changed(current: float, maximum: float)
signal boss_phase_changed(phase: int)
signal boss_defeated(boss_id: StringName)
signal boss_encounter_reset

signal lantern_rested(lantern_id: StringName)
signal lantern_discovered(lantern_id: StringName)
signal item_acquired(item_id: StringName, count: int)
signal notification(text: String, subtext: String)
signal banner(text: String, color: Color)
signal lock_on_changed(target: Node3D)
signal interaction_prompt(text: String)
signal camera_shake(strength: float)
signal hit_stop(duration: float)
signal cinematic_mode(active: bool)
signal subtitle(speaker: String, line: String, duration: float)
signal game_saved
@warning_ignore_restore("unused_signal")


## Release static caches (materials, data, VFX, theme) on shutdown so nothing leaks at exit.
func _exit_tree() -> void:
	MaterialLib._cache.clear()
	MaterialLib.weathered_materials.clear()
	DataRegistry.clear_cache()
	VFX._mats.clear()
	UITheme._theme = null
	UITheme._title_font = null
	UITheme._body_font = null
	AICoordinator.clear()
