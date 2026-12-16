extends TestCase
## Inventory, equipment, leveling, upgrades, flasks and ember remnants.


func before_each() -> void:
	GameState.new_game()


func test_inventory_stacks_and_serializes() -> void:
	var inv := Inventory.new()
	assert_eq(inv.add(&"ember_shard", 5), 5)
	assert_eq(inv.add(&"ember_shard", 30), 15, "stack limit (20) respected")
	assert_eq(inv.count(&"ember_shard"), 20)
	assert_true(inv.remove(&"ember_shard", 20))
	assert_eq(inv.count(&"ember_shard"), 0)
	assert_false(inv.remove(&"ember_shard", 1), "cannot remove what is not held")
	inv.add(&"keepers_remnant", 2)
	inv.add(&"longsword", 1)
	var copy := Inventory.from_dict(inv.to_dict())
	assert_eq(copy.count(&"keepers_remnant"), 2, "round trip")
	assert_eq(copy.of_category(ItemData.Category.WEAPON).size(), 1, "category filter")
	assert_eq(copy.of_category(ItemData.Category.WEAPON)[0], &"longsword", "category filter id")


func test_equipment() -> void:
	assert_false(GameState.equip_weapon(&"penitent_dagger"), "cannot equip unowned weapon")
	GameState.inventory.add(&"penitent_dagger")
	assert_true(GameState.equip_weapon(&"penitent_dagger"))
	assert_eq(GameState.weapon().id, &"penitent_dagger")
	GameState.inventory.add(&"vigil_cuirass")
	GameState.unequip_armor(ItemData.ArmorSlot.CHEST)  # new games start armoured; measure from bare chest
	var before := GameState.armor_totals()
	assert_true(GameState.equip_armor(&"vigil_cuirass"))
	var after := GameState.armor_totals()
	assert_gt(after["physical"], before["physical"], "armour adds defence")
	assert_gt(after["absorb_physical"], before["absorb_physical"], "armour adds absorption")
	assert_false(GameState.equip_armor(&"ember_shard"), "non-armour cannot be worn")


func test_level_up() -> void:
	var lvl := GameState.level()
	assert_false(GameState.try_level_up(&"vigor"), "needs embers")
	GameState.add_embers(10000)
	var hp := GameState.max_health()
	var cost := Progression.level_cost(lvl)
	assert_true(GameState.try_level_up(&"vigor"))
	assert_eq(GameState.level(), lvl + 1)
	assert_eq(GameState.embers, 10000 - cost, "cost deducted")
	assert_gt(GameState.max_health(), hp)
	assert_false(GameState.try_level_up(&"charisma"), "unknown attribute rejected")


func test_weapon_upgrade() -> void:
	GameState.add_embers(5000)
	assert_false(GameState.try_upgrade_weapon(&"longsword"), "needs an Ember Shard")
	GameState.inventory.add(&"ember_shard", 1)
	var ar: float = GameState.attack_rating()["physical"]
	assert_true(GameState.try_upgrade_weapon(&"longsword"))
	assert_eq(GameState.weapon_upgrade(&"longsword"), 1)
	assert_eq(GameState.inventory.count(&"ember_shard"), 0, "shard consumed")
	assert_gt(GameState.attack_rating()["physical"], ar)


func test_flasks_and_remnant() -> void:
	for i in GameState.flask_max:
		assert_true(GameState.use_flask())
	assert_false(GameState.use_flask(), "empty flask")
	GameState.refill_flasks()
	assert_eq(GameState.flask_charges, GameState.flask_max)
	GameState.add_embers(777)
	GameState.drop_remnant(Vector3(1, 2, 3))
	assert_eq(GameState.embers, 0, "embers dropped on death")
	assert_eq(GameState.remnant_position(), Vector3(1, 2, 3))
	assert_eq(GameState.recover_remnant(), 777, "reclaimed")
	assert_eq(GameState.embers, 777)
	GameState.drop_remnant(Vector3.ZERO)
	GameState.drop_remnant(Vector3.ONE)
	assert_eq(GameState.recover_remnant(), 0, "dying twice loses the first remnant")
