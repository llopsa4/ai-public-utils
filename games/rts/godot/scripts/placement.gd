extends RefCounted

const NO_CELL := Vector2i(-1, -1)
const PLACEABLE := ".f="

var bounds: Rect2i
var headquarters: Rect2i
var barricade_cell := NO_CELL
var watchtower_cell := NO_CELL
var trap_cell := NO_CELL
var _rows: PackedStringArray


func _init(rows: PackedStringArray, headquarters_footprint: Rect2i) -> void:
	_rows = rows
	bounds = Rect2i(0, 0, rows[0].length(), rows.size())
	headquarters = headquarters_footprint


func terrain_at(cell: Vector2i) -> String:
	return _rows[cell.y][cell.x] if bounds.has_point(cell) else ""


func blocked_reason(cell: Vector2i, piece := "barricade") -> String:
	if not bounds.has_point(cell):
		return "Outside the map"
	if headquarters.has_point(cell):
		return "Headquarters occupies this cell"
	if not terrain_at(cell) in PLACEABLE:
		return "Choose grass, a field, or a road"
	if cell == barricade_cell and piece not in ["barricade", "reinforcement"]:
		return "Barricade occupies this cell"
	if cell == watchtower_cell and piece != "watchtower":
		return "Watchtower occupies this cell"
	if cell == trap_cell and piece != "trap":
		return "Trap occupies this cell"
	return ""


func place_or_move(cell: Vector2i) -> bool:
	if not blocked_reason(cell).is_empty():
		return false
	barricade_cell = cell
	return true


func undo() -> void:
	barricade_cell = NO_CELL
