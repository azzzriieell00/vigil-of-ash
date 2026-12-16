extends Node
## Versioned, validated, crash-safe JSON saves.
##
## File layout: {"format": "vigil-of-ash-save", "version": N, "checksum": sha256(payload), "payload": "<json text>"}
## The payload is stored as an exact JSON string so the checksum is computed over
## the very bytes that are read back (JSON number re-formatting cannot break it).
## Writes go to <slot>.tmp first, the previous good save is rotated to <slot>.bak,
## then the tmp file is renamed into place. Loading falls back to .bak when the
## main file is missing, unparsable, fails its checksum or fails validation.
## No personal or sensitive data is stored -- only game progress.

const FORMAT := "vigil-of-ash-save"
const VERSION := 2
const SAVE_DIR := "user://saves/"

var save_dir: String = SAVE_DIR
var last_error: String = ""


func slot_path(slot: int) -> String:
	return save_dir + "slot_%d.json" % slot


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(slot_path(slot) + ".bak")


func save_game(slot: int = 0) -> bool:
	return write_payload(GameState.to_dict(), slot)


func write_payload(payload: Dictionary, slot: int = 0) -> bool:
	DirAccess.make_dir_recursive_absolute(save_dir)
	var payload_json := JSON.stringify(payload, "", true)
	var doc := {
		"format": FORMAT,
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(true),
		"checksum": payload_json.sha256_text(),
		"payload": payload_json,
	}
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "cannot open %s (%s)" % [tmp, error_string(FileAccess.get_open_error())]
		push_error("SaveManager: " + last_error)
		return false
	f.store_string(JSON.stringify(doc, "\t", true))
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		last_error = "rename failed: %s" % error_string(err)
		push_error("SaveManager: " + last_error)
		return false
	EventBus.game_saved.emit()
	return true


func load_game(slot: int = 0) -> bool:
	var payload := read_payload(slot)
	if payload.is_empty():
		return false
	GameState.from_dict(payload)
	return true


## Returns a validated, migrated payload or {} (with last_error set).
func read_payload(slot: int = 0) -> Dictionary:
	var path := slot_path(slot)
	var main := _try_read(path)
	if not main.is_empty():
		return main
	var main_error := last_error
	var bak := _try_read(path + ".bak")
	if not bak.is_empty():
		push_warning("SaveManager: main save unusable (%s); recovered from backup" % main_error)
		last_error = main_error
		return bak
	# report why the primary file failed, plus the backup's reason
	last_error = main_error + " | backup: " + last_error
	return {}


func _try_read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		last_error = "missing: " + path
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "corrupt json: " + path
		return {}
	var doc: Dictionary = parsed
	if doc.get("format", "") != FORMAT or typeof(doc.get("payload")) != TYPE_STRING:
		last_error = "wrong format: " + path
		return {}
	var payload_text: String = doc["payload"]
	if payload_text.sha256_text() != str(doc.get("checksum", "")):
		last_error = "checksum mismatch: " + path
		return {}
	var inner: Variant = JSON.parse_string(payload_text)
	if typeof(inner) != TYPE_DICTIONARY:
		last_error = "corrupt payload: " + path
		return {}
	var payload: Dictionary = inner
	var version := int(doc.get("version", 0))
	if version > VERSION:
		last_error = "save is from a newer game version (%d)" % version
		return {}
	payload = migrate(payload, version)
	var problems := validate(payload)
	if not problems.is_empty():
		last_error = "invalid save: " + "; ".join(problems)
		return {}
	return payload


## Upgrades older payloads in place, one version at a time.
static func migrate(payload: Dictionary, from_version: int) -> Dictionary:
	var p := payload.duplicate(true)
	if from_version < 2:
		# v1 stored a flat "flask_charges" int and no weapon upgrades / deaths.
		if not p.has("flask"):
			var c := int(p.get("flask_charges", 4))
			p["flask"] = {"max": 4, "charges": c, "level": 0}
		p.erase("flask_charges")
		if not p.has("weapon_upgrades"):
			p["weapon_upgrades"] = {}
		if not p.has("deaths"):
			p["deaths"] = 0
	return p


static func validate(p: Dictionary) -> PackedStringArray:
	var errs := PackedStringArray()
	var required := {
		"attributes": TYPE_DICTIONARY, "embers": TYPE_FLOAT, "inventory": TYPE_DICTIONARY,
		"equipped_weapon": TYPE_STRING, "flask": TYPE_DICTIONARY, "last_lantern": TYPE_STRING,
		"discovered_lanterns": TYPE_ARRAY, "world_flags": TYPE_DICTIONARY, "picked_items": TYPE_ARRAY,
		"player": TYPE_DICTIONARY,
	}
	for key: String in required:
		if not p.has(key):
			errs.append("missing '%s'" % key)
			continue
		var t := typeof(p[key])
		var want: int = required[key]
		if want == TYPE_FLOAT and t == TYPE_INT:
			continue
		if t != want:
			errs.append("'%s' has wrong type" % key)
	if not errs.is_empty():
		return errs
	for a in Progression.ATTRIBUTES:
		var v: Variant = p["attributes"].get(String(a))
		if v == null or not (typeof(v) in [TYPE_INT, TYPE_FLOAT]):
			errs.append("attribute '%s' missing" % a)
		elif int(v) < 1 or int(v) > Progression.MAX_ATTRIBUTE:
			errs.append("attribute '%s' out of range" % a)
	if float(p["embers"]) < 0.0:
		errs.append("negative embers")
	for k in p["inventory"]:
		if not (typeof(p["inventory"][k]) in [TYPE_INT, TYPE_FLOAT]) or int(p["inventory"][k]) < 0:
			errs.append("bad inventory count for %s" % k)
	var f: Dictionary = p["flask"]
	if not (f.has("max") and f.has("charges")):
		errs.append("flask incomplete")
	var pos: Variant = p["player"].get("position", [])
	if typeof(pos) != TYPE_ARRAY or not (pos.size() == 0 or pos.size() == 3):
		errs.append("bad player position")
	else:
		for c in pos:
			if not (typeof(c) in [TYPE_INT, TYPE_FLOAT]) or is_nan(float(c)) or absf(float(c)) > 100000.0:
				errs.append("player position out of range")
				break
	return errs


func delete_save(slot: int = 0) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(slot_path(slot) + suffix):
			DirAccess.remove_absolute(slot_path(slot) + suffix)
