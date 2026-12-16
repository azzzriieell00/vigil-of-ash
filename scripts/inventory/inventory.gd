class_name Inventory
extends RefCounted
## Item id -> count, respecting each item's max_stack.

signal changed

var _items: Dictionary = {}


func add(id: StringName, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	var limit := 99
	var data := DataRegistry.item(id)
	if data:
		limit = data.max_stack
	var before := count(id)
	var after := mini(before + amount, limit)
	_items[id] = after
	changed.emit()
	return after - before


func remove(id: StringName, amount: int = 1) -> bool:
	if count(id) < amount:
		return false
	_items[id] = count(id) - amount
	if _items[id] <= 0:
		_items.erase(id)
	changed.emit()
	return true


func count(id: StringName) -> int:
	return int(_items.get(id, 0))


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for k in _items:
		out.append(k)
	out.sort_custom(func(a, b): return String(a) < String(b))
	return out


func of_category(cat: ItemData.Category) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in ids():
		var d := DataRegistry.item(id)
		if d and d.category == cat:
			out.append(id)
	return out


func to_dict() -> Dictionary:
	var d := {}
	for k in _items:
		d[String(k)] = _items[k]
	return d


static func from_dict(d: Dictionary) -> Inventory:
	var inv := Inventory.new()
	for k in d:
		var n := int(d[k])
		if n > 0:
			inv._items[StringName(k)] = n
	return inv
