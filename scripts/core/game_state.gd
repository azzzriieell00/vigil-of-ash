extends Node
## Single source of truth for persistent player/world progress.
## Everything here round-trips through to_dict()/from_dict() for saving.

const STARTING_ITEMS := {&"longsword": 1, &"ashen_visor": 1, &"ashen_plate": 1, &"ashen_gauntlets": 1, &"ashen_greaves": 1,
	&"vigil_helm": 1, &"vigil_cuirass": 1}
const STARTING_ARMOR := {ItemData.ArmorSlot.HEAD: &"ashen_visor", ItemData.ArmorSlot.CHEST: &"ashen_plate",
	ItemData.ArmorSlot.HANDS: &"ashen_gauntlets", ItemData.ArmorSlot.LEGS: &"ashen_greaves"}

var attributes: Dictionary = {}
var embers: int = 0
var inventory: Inventory = Inventory.new()
var equipped_weapon: StringName = &"longsword"
var weapon_upgrades: Dictionary = {}
var equipped_armor: Dictionary = {}
var flask_max: int = 4
var flask_charges: int = 4
var flask_level: int = 0
var last_lantern: StringName = &"courtyard_lantern"
var discovered_lanterns: Array[StringName] = []
var world_flags: Dictionary = {}
var picked_items: Array[StringName] = []
var remnant: Dictionary = {}
var player_position: Vector3 = Vector3.INF
var player_yaw: float = 0.0
var playtime: float = 0.0
var deaths: int = 0
## Bestiary knowledge: enemy id -> {"seen": bool, "kills": int}. Entries reveal more with kills.
var bestiary: Dictionary = {}
var session_active := false


func _ready() -> void:
	new_game()


func _process(delta: float) -> void:
	if session_active and not get_tree().paused:
		playtime += delta


func new_game() -> void:
	attributes = Progression.START_ATTRIBUTES.duplicate()
	embers = 0
	inventory = Inventory.new()
	for id: StringName in STARTING_ITEMS:
		if STARTING_ITEMS[id] > 0:
			inventory.add(id, STARTING_ITEMS[id])
	equipped_weapon = &"longsword"
	weapon_upgrades = {}
	equipped_armor = {}
	for slot in STARTING_ARMOR:
		equipped_armor[int(slot)] = STARTING_ARMOR[slot]
	flask_max = 4
	flask_charges = 4
	flask_level = 0
	last_lantern = &"courtyard_lantern"
	discovered_lanterns = [&"courtyard_lantern"]
	world_flags = {}
	picked_items = []
	remnant = {}
	player_position = Vector3.INF
	player_yaw = 0.0
	playtime = 0.0
	deaths = 0
	bestiary = {}


func record_sighting(id: StringName) -> void:
	var e: Dictionary = bestiary.get(id, {"seen": false, "kills": 0})
	if not e["seen"]:
		e["seen"] = true
		bestiary[id] = e
		var d := DataRegistry.enemy(id)
		if d == null:
			d = DataRegistry.boss(id)
		if d:
			EventBus.notification.emit("Bestiary: " + d.display_name, "New entry")


func record_kill(id: StringName) -> void:
	var e: Dictionary = bestiary.get(id, {"seen": true, "kills": 0})
	e["seen"] = true
	e["kills"] = int(e["kills"]) + 1
	bestiary[id] = e


## 0 unknown, 1 seen (appearance, habitat), 2 slain once (behaviour), 3 slain 3x (weakness, lore)
func bestiary_tier(id: StringName) -> int:
	if not bestiary.has(id):
		return 0
	var k := int(bestiary[id]["kills"])
	return 3 if k >= 3 else (2 if k >= 1 else 1)


# ---------------------------------------------------------------- derived stats
func level() -> int:
	return Progression.level_from_attributes(attributes)


func max_health() -> float:
	return Progression.max_health(int(attributes[&"vigor"]))


func max_stamina() -> float:
	return Progression.max_stamina(int(attributes[&"endurance"]))


func weapon() -> WeaponData:
	return DataRegistry.weapon(equipped_weapon)


func weapon_upgrade(id: StringName) -> int:
	return int(weapon_upgrades.get(id, 0))


func attack_rating() -> Dictionary:
	return Progression.attack_rating(weapon(), attributes, weapon_upgrade(equipped_weapon))


func armor_totals() -> Dictionary:
	var t := {"physical": 40.0, "fire": 30.0, "absorb_physical": 0.0, "absorb_fire": 0.0, "poise": 0.0}
	for slot in equipped_armor:
		var item := DataRegistry.item(equipped_armor[slot])
		if item:
			t["physical"] += item.defense_physical
			t["absorb_physical"] = 1.0 - (1.0 - t["absorb_physical"]) * (1.0 - item.absorb_physical)
			t["absorb_fire"] = 1.0 - (1.0 - t["absorb_fire"]) * (1.0 - item.absorb_fire)
			t["poise"] += item.poise
	t["fire"] += float(attributes.get(&"devotion", 9)) * 1.5
	return t


## Equip load: weapon + worn armour against capacity from Endurance.
func equip_load() -> float:
	var total := 0.0
	var w := weapon()
	if w:
		total += w.weight
	for slot in equipped_armor:
		var it := DataRegistry.item(equipped_armor[slot])
		if it:
			total += it.weight
	return total


func max_equip_load() -> float:
	return 40.0 + float(attributes.get(&"endurance", 10)) * 1.5


## light < 30%  <= medium < 70% <= heavy
func load_tier() -> StringName:
	var r := equip_load() / max_equip_load()
	if r < 0.3:
		return &"light"
	if r < 0.7:
		return &"medium"
	return &"heavy"


func flask_heal() -> float:
	return Progression.flask_heal(int(attributes[&"devotion"]), flask_level)


# ---------------------------------------------------------------- mutations
func add_embers(amount: int) -> void:
	embers = maxi(embers + amount, 0)
	EventBus.embers_changed.emit(embers)


func try_level_up(attribute: StringName) -> bool:
	if not Progression.ATTRIBUTES.has(attribute):
		return false
	if int(attributes[attribute]) >= Progression.MAX_ATTRIBUTE:
		return false
	var cost := Progression.level_cost(level())
	if embers < cost:
		return false
	add_embers(-cost)
	attributes[attribute] = int(attributes[attribute]) + 1
	return true


func try_upgrade_weapon(id: StringName) -> bool:
	var w := DataRegistry.weapon(id)
	if w == null:
		return false
	var cur := weapon_upgrade(id)
	if cur >= w.max_upgrade or inventory.count(&"ember_shard") < 1:
		return false
	var cost := Progression.upgrade_cost(cur + 1)
	if embers < cost:
		return false
	inventory.remove(&"ember_shard", 1)
	add_embers(-cost)
	weapon_upgrades[id] = cur + 1
	return true


func equip_weapon(id: StringName) -> bool:
	if inventory.count(id) <= 0 or DataRegistry.weapon(id) == null:
		return false
	equipped_weapon = id
	return true


func equip_armor(id: StringName) -> bool:
	var item := DataRegistry.item(id)
	if item == null or item.category != ItemData.Category.ARMOR or inventory.count(id) <= 0:
		return false
	equipped_armor[int(item.armor_slot)] = id
	return true


func unequip_armor(slot: int) -> void:
	equipped_armor.erase(slot)


## Which appearance slots the character shows, derived from equipment.
func appearance() -> Dictionary:
	var body := &"set_ashen"
	var chest := DataRegistry.item(equipped_armor.get(int(ItemData.ArmorSlot.CHEST), &""))
	if chest and chest.visual != &"":
		body = chest.visual
	var head := &"hood"
	var helm := DataRegistry.item(equipped_armor.get(int(ItemData.ArmorSlot.HEAD), &""))
	if helm and helm.visual != &"" and not has_flag(&"helmet_hidden"):
		head = helm.visual
	return {"body": body, "head": head}


func set_flag(flag: StringName, value: Variant = true) -> void:
	world_flags[flag] = value


func has_flag(flag: StringName) -> bool:
	return bool(world_flags.get(flag, false))


func refill_flasks() -> void:
	flask_charges = flask_max
	EventBus.flask_changed.emit(flask_charges, flask_max)


func use_flask() -> bool:
	if flask_charges <= 0:
		return false
	flask_charges -= 1
	EventBus.flask_changed.emit(flask_charges, flask_max)
	return true


func discover_lantern(id: StringName) -> void:
	if not discovered_lanterns.has(id):
		discovered_lanterns.append(id)
		EventBus.lantern_discovered.emit(id)


## Called when the player dies: carried embers stay where they fell.
func drop_remnant(at: Vector3) -> void:
	remnant = {"position": [at.x, at.y, at.z], "embers": embers} if embers > 0 else {}
	embers = 0
	deaths += 1
	EventBus.embers_changed.emit(embers)


func recover_remnant() -> int:
	if remnant.is_empty():
		return 0
	var amount := int(remnant.get("embers", 0))
	remnant = {}
	add_embers(amount)
	return amount


func remnant_position() -> Vector3:
	if remnant.is_empty():
		return Vector3.INF
	var p: Array = remnant["position"]
	return Vector3(p[0], p[1], p[2])


# ---------------------------------------------------------------- serialization
func to_dict() -> Dictionary:
	return {
		"attributes": _sn_keys_to_str(attributes),
		"embers": embers,
		"inventory": inventory.to_dict(),
		"equipped_weapon": String(equipped_weapon),
		"weapon_upgrades": _sn_keys_to_str(weapon_upgrades),
		"equipped_armor": equipped_armor.duplicate(),
		"flask": {"max": flask_max, "charges": flask_charges, "level": flask_level},
		"last_lantern": String(last_lantern),
		"discovered_lanterns": discovered_lanterns.map(func(s): return String(s)),
		"world_flags": _sn_keys_to_str(world_flags),
		"picked_items": picked_items.map(func(s): return String(s)),
		"remnant": remnant.duplicate(true),
		"player": {"position": [player_position.x, player_position.y, player_position.z] if player_position != Vector3.INF else [], "yaw": player_yaw},
		"playtime": playtime,
		"deaths": deaths,
		"bestiary": _sn_keys_to_str(bestiary),
	}


## Applies a *validated* dictionary (see SaveManager.validate).
func from_dict(d: Dictionary) -> void:
	new_game()
	for k in d["attributes"]:
		if Progression.ATTRIBUTES.has(StringName(k)):
			attributes[StringName(k)] = clampi(int(d["attributes"][k]), 1, Progression.MAX_ATTRIBUTE)
	embers = maxi(int(d["embers"]), 0)
	inventory = Inventory.from_dict(d["inventory"])
	equipped_weapon = StringName(d["equipped_weapon"])
	if inventory.count(equipped_weapon) <= 0:
		equipped_weapon = &"longsword"
		inventory.add(&"longsword", 1)
	weapon_upgrades = {}
	for k in d.get("weapon_upgrades", {}):
		weapon_upgrades[StringName(k)] = int(d["weapon_upgrades"][k])
	equipped_armor = {}
	for k in d.get("equipped_armor", {}):
		equipped_armor[int(k)] = StringName(d["equipped_armor"][k])
	var f: Dictionary = d["flask"]
	flask_max = clampi(int(f["max"]), 1, 20)
	flask_charges = clampi(int(f["charges"]), 0, flask_max)
	flask_level = clampi(int(f.get("level", 0)), 0, 10)
	last_lantern = StringName(d["last_lantern"])
	discovered_lanterns.clear()
	for s in d["discovered_lanterns"]:
		discovered_lanterns.append(StringName(s))
	world_flags = {}
	for k in d["world_flags"]:
		world_flags[StringName(k)] = d["world_flags"][k]
	picked_items.clear()
	for s in d["picked_items"]:
		picked_items.append(StringName(s))
	remnant = d.get("remnant", {})
	var p: Array = d["player"]["position"]
	player_position = Vector3(p[0], p[1], p[2]) if p.size() == 3 else Vector3.INF
	player_yaw = float(d["player"].get("yaw", 0.0))
	playtime = float(d.get("playtime", 0.0))
	deaths = int(d.get("deaths", 0))
	bestiary = {}
	var b: Variant = d.get("bestiary", {})
	if typeof(b) == TYPE_DICTIONARY:
		for k in b:
			if typeof(b[k]) == TYPE_DICTIONARY:
				bestiary[StringName(k)] = {"seen": bool(b[k].get("seen", true)), "kills": maxi(int(b[k].get("kills", 0)), 0)}


static func _sn_keys_to_str(src: Dictionary) -> Dictionary:
	var out := {}
	for k in src:
		out[String(k)] = src[k]
	return out
