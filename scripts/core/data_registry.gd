class_name DataRegistry
extends RefCounted
## Loads data resources (weapons, items, enemies, bosses) by id from res://resources.
## Handles the ".remap" suffix that exported builds use.

const DIRS := {
	&"weapons": "res://resources/weapons/",
	&"items": "res://resources/items/",
	&"enemies": "res://resources/enemies/",
	&"bosses": "res://resources/bosses/",
}

static var _cache: Dictionary = {}


static func _load_dir(kind: StringName) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var out := {}
	var dir := DirAccess.open(DIRS[kind])
	if dir == null:
		push_error("DataRegistry: missing directory %s" % DIRS[kind])
		_cache[kind] = out
		return out
	for f in dir.get_files():
		var fname := f.trim_suffix(".remap")
		if not fname.ends_with(".tres"):
			continue
		var res := load(DIRS[kind] + fname)
		if res and "id" in res:
			out[StringName(res.id)] = res
	_cache[kind] = out
	return out


static func weapon(id: StringName) -> WeaponData:
	return _load_dir(&"weapons").get(id) as WeaponData


static func item(id: StringName) -> ItemData:
	return _load_dir(&"items").get(id) as ItemData


static func enemy(id: StringName) -> EnemyData:
	return _load_dir(&"enemies").get(id) as EnemyData


static func boss(id: StringName) -> BossData:
	return _load_dir(&"bosses").get(id) as BossData


static func all(kind: StringName) -> Dictionary:
	return _load_dir(kind)


static func clear_cache() -> void:
	_cache.clear()
