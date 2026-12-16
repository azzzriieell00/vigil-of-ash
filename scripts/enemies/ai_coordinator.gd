class_name AICoordinator
extends RefCounted
## Attack tokens: limits how many enemies swing at the player at the same time,
## so groups pressure the player without unreadable simultaneous attacks.

static var max_attackers := 1
static var _holders: Array[Node] = []


static func request(e: Node) -> bool:
	_holders = _holders.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and not n.is_dead())
	if _holders.has(e):
		return true
	if _holders.size() < max_attackers:
		_holders.append(e)
		return true
	return false


static func release(e: Node) -> void:
	_holders.erase(e)


static func holders() -> int:
	return _holders.size()


static func clear() -> void:
	_holders.clear()
