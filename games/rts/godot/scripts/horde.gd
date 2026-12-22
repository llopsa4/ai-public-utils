extends RefCounted

const FlowField = preload("res://scripts/flow_field.gd")

# One dense array per attribute keeps movement and rendering independent of scene nodes.
var positions := PackedVector2Array()
var _ids := PackedInt32Array()
var _next_id := 0
var _cells := PackedInt32Array()
var _offsets := PackedVector2Array()
var _speeds := PackedFloat32Array()
var _hp := PackedInt32Array()


func spawn(flow: FlowField, cell: Vector2i, offset: Vector2, speed: float) -> void:
	positions.append(_center(cell) + offset)
	_ids.append(_next_id)
	_next_id += 1
	_cells.append(flow.index(cell))
	_offsets.append(offset)
	_speeds.append(speed)
	_hp.append(2)


func hurt(slot: int) -> void:
	_hp[slot] -= 1
	if _hp[slot] > 0:
		return
	var last := positions.size() - 1
	positions[slot] = positions[last]
	_ids[slot] = _ids[last]
	_cells[slot] = _cells[last]
	_offsets[slot] = _offsets[last]
	_speeds[slot] = _speeds[last]
	_hp[slot] = _hp[last]
	positions.resize(last)
	_ids.resize(last)
	_cells.resize(last)
	_offsets.resize(last)
	_speeds.resize(last)
	_hp.resize(last)


func id_at(slot: int) -> int:
	return _ids[slot]


func slot_for(id: int) -> int:
	return _ids.find(id)


## Return the number of attackers in contact with HQ (x) and the barricade (y).
func advance(flow: FlowField, headquarters: Rect2i, barricade: Vector2i, delta: float) -> Vector2i:
	var attackers := Vector2i.ZERO
	for i in positions.size():
		var origin := flow.cell_at(_cells[i])
		var neighbor := flow.next[_cells[i]]
		if neighbor == FlowField.NO_INDEX:
			continue
		var target := flow.cell_at(neighbor)
		var at_hq := headquarters.has_point(target)
		var at_barricade := target == barricade
		var waypoint := _center(target) + _offsets[i]
		if at_hq or at_barricade:
			waypoint -= Vector2(target - origin) * 0.72
		positions[i] = positions[i].move_toward(waypoint, _speeds[i] * delta)
		if not positions[i].is_equal_approx(waypoint):
			continue
		if at_hq:
			attackers.x += 1
		elif at_barricade:
			attackers.y += 1
		else:
			_cells[i] = neighbor
	return attackers


func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)
