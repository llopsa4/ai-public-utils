extends RefCounted

const Horde = preload("res://scripts/horde.gd")
const NO_TARGET := -1

var target_id := NO_TARGET


func order(horde: Horde, slot: int, origin: Vector2, radius: float) -> bool:
	if not _in_range(horde, slot, origin, radius):
		return false
	target_id = horde.id_at(slot)
	return true


func resolve(horde: Horde, origin: Vector2, radius: float) -> int:
	if target_id == NO_TARGET:
		return NO_TARGET
	var slot := horde.slot_for(target_id)
	if _in_range(horde, slot, origin, radius):
		return slot
	target_id = NO_TARGET
	return NO_TARGET


func _in_range(horde: Horde, slot: int, origin: Vector2, radius: float) -> bool:
	return slot >= 0 and slot < horde.positions.size() and origin.distance_squared_to(horde.positions[slot]) <= radius * radius
