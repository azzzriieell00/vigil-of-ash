extends TestCase
## Versioned saves: round trip, backup recovery, tamper/corruption, validation, migration.


func before_each() -> void:
	SaveManager.save_dir = "user://test_saves/"
	SaveManager.delete_save(0)
	GameState.new_game()


func after_each() -> void:
	SaveManager.delete_save(0)


func test_round_trip() -> void:
	GameState.add_embers(1234)
	GameState.attributes[&"vigor"] = 20
	GameState.inventory.add(&"ember_shard", 3)
	GameState.set_flag(&"gate_courtyard_east")
	GameState.player_position = Vector3(4.5, 0.0, -12.25)
	GameState.player_yaw = 1.5
	GameState.picked_items.append(&"court_shard")
	GameState.discover_lantern(&"belfry_lantern")
	GameState.weapon_upgrades[&"longsword"] = 2
	GameState.drop_remnant(Vector3(1, 0, -3))
	GameState.add_embers(50)
	assert_true(SaveManager.save_game(), "save succeeded")
	GameState.new_game()
	assert_true(SaveManager.load_game(), "load succeeded: " + SaveManager.last_error)
	assert_eq(GameState.embers, 50)
	assert_eq(GameState.attributes[&"vigor"], 20)
	assert_eq(GameState.inventory.count(&"ember_shard"), 3)
	assert_true(GameState.has_flag(&"gate_courtyard_east"))
	assert_almost(GameState.player_position.z, -12.25, 0.001)
	assert_almost(GameState.player_yaw, 1.5, 0.001)
	assert_true(GameState.picked_items.has(&"court_shard"))
	assert_true(GameState.discovered_lanterns.has(&"belfry_lantern"))
	assert_eq(GameState.weapon_upgrade(&"longsword"), 2)
	assert_eq(GameState.remnant_position(), Vector3(1, 0, -3))


func test_backup_recovers_from_corruption() -> void:
	GameState.add_embers(100)
	SaveManager.save_game()
	GameState.add_embers(100)
	SaveManager.save_game()  # previous (100) becomes .bak
	var f := FileAccess.open(SaveManager.slot_path(0), FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	var p := SaveManager.read_payload(0)
	assert_false(p.is_empty(), "fell back to backup")
	assert_eq(int(p["embers"]), 100, "backup holds the previous save")


func test_tamper_detected() -> void:
	SaveManager.save_game()
	var text := FileAccess.get_file_as_string(SaveManager.slot_path(0))
	var doc: Dictionary = JSON.parse_string(text)
	doc["payload"] = str(doc["payload"]).replace("\"embers\":0", "\"embers\":999999")
	var f := FileAccess.open(SaveManager.slot_path(0), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	DirAccess.remove_absolute(SaveManager.slot_path(0) + ".bak")
	assert_true(SaveManager.read_payload(0).is_empty(), "checksum mismatch rejected")
	assert_true(SaveManager.last_error.contains("checksum"), "reason reported: " + SaveManager.last_error)


func test_missing_file_is_graceful() -> void:
	assert_false(SaveManager.has_save(0))
	assert_false(SaveManager.load_game(0), "no crash, returns false")


func test_validation_rejects_bad_payloads() -> void:
	var good := GameState.to_dict()
	assert_true(SaveManager.validate(good).is_empty(), "current payload valid: %s" % [SaveManager.validate(good)])
	var bad := good.duplicate(true)
	bad.erase("inventory")
	assert_false(SaveManager.validate(bad).is_empty(), "missing key")
	bad = good.duplicate(true)
	bad["attributes"]["vigor"] = 5000
	assert_false(SaveManager.validate(bad).is_empty(), "attribute out of range")
	bad = good.duplicate(true)
	bad["player"]["position"] = [1, 2]
	assert_false(SaveManager.validate(bad).is_empty(), "malformed position")
	bad = good.duplicate(true)
	bad["embers"] = -5
	assert_false(SaveManager.validate(bad).is_empty(), "negative embers")


func test_migration_v1() -> void:
	var v1 := GameState.to_dict()
	v1.erase("flask")
	v1.erase("weapon_upgrades")
	v1.erase("deaths")
	v1["flask_charges"] = 2
	var migrated := SaveManager.migrate(v1, 1)
	assert_true(SaveManager.validate(migrated).is_empty(), "migrated v1 validates")
	assert_eq(int(migrated["flask"]["charges"]), 2, "flask charges carried over")


func test_newer_version_rejected() -> void:
	SaveManager.save_game()
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_path(0)))
	doc["version"] = SaveManager.VERSION + 5
	var f := FileAccess.open(SaveManager.slot_path(0), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc))
	f.close()
	DirAccess.remove_absolute(SaveManager.slot_path(0) + ".bak")
	assert_true(SaveManager.read_payload(0).is_empty(), "future save refused rather than misread")
