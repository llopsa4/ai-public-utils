extends RefCounted
## The battle map as data: a grid of tile kinds, with no drawing. Row 0 is north.
## Tile (x, y) covers world x and z from tile * tile_size to (tile + 1) * tile_size.

const TILES_PATH := "res://data/maps/tiles.json"
const NEIGHBOURS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const NO_TILE := Vector2i(-1, -1)

var size := Vector2i.ZERO
var tile_size := 1.0
var max_step := 0.0
var kinds := {}
## Each roof in tiles; it lies at the height of the "wall" kind.
var roofs: Array[Rect2i] = []
## Team name to Array[Vector2i].
var starts := {}

var _cells: Array[String] = []


static func read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(parsed is Dictionary, "Cannot read " + path)
	return parsed


func load_from(path: String) -> void:
	var tiles := read_json(TILES_PATH)
	tile_size = tiles.tile_size
	max_step = tiles.max_step
	kinds = tiles.kinds
	var by_char := {}
	for kind: String in kinds:
		by_char[kinds[kind].char] = kind

	var data := read_json(path)
	size = Vector2i(String(data.rows[0]).length(), data.rows.size())
	_cells.clear()
	for row: String in data.rows:
		assert(row.length() == size.x, "Uneven row in " + path)
		for letter in row:
			assert(by_char.has(letter), "Unknown tile '%s' in %s" % [letter, path])
			_cells.append(by_char[letter])
	roofs.clear()
	for roof: Dictionary in data.roofs:
		var r: Array = roof.rect
		roofs.append(Rect2i(r[0], r[1], r[2], r[3]))
	starts.clear()
	for team: String in data.starts:
		var team_tiles: Array[Vector2i] = []
		for t: Array in data.starts[team]:
			team_tiles.append(Vector2i(t[0], t[1]))
		starts[team] = team_tiles


func has_tile(tile: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(tile)


func kind_at(tile: Vector2i) -> String:
	return _cells[tile.y * size.x + tile.x]


## Changes a tile, for example when a gabion is shot to rubble. Rebuild the view after.
func set_kind(tile: Vector2i, kind: String) -> void:
	assert(kinds.has(kind))
	_cells[tile.y * size.x + tile.x] = kind


func is_walkable(tile: Vector2i) -> bool:
	return has_tile(tile) and kinds[kind_at(tile)].get("walkable", false)


## World height of the ground in a tile; trenches are below zero.
func floor_height(tile: Vector2i) -> float:
	return kinds[kind_at(tile)].get("floor", 0.0)


## World height of the top of whatever stands in the tile, or of its floor.
func top_height(tile: Vector2i) -> float:
	return floor_height(tile) + float(kinds[kind_at(tile)].get("height", 0.0))


## The cover an obstacle in this tile gives to a neighbour: "", "half" or "full".
func cover_of(tile: Vector2i) -> String:
	return kinds[kind_at(tile)].get("cover", "")


## Whether a unit can walk between two neighbouring tiles (trench sides need a step).
func can_step(from: Vector2i, to: Vector2i) -> bool:
	return is_walkable(from) and is_walkable(to) \
			and absf(floor_height(from) - floor_height(to)) <= max_step


func world_size() -> Vector2:
	return Vector2(size) * tile_size


func roof_height() -> float:
	return kinds.wall.height


## The roof over a world position, or crossed at it; -1 for none.
func roof_over(at: Vector3) -> int:
	for i in roofs.size():
		if roofs[i].has_point(world_to_tile(at)):
			return i
	return -1


func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3((tile.x + 0.5) * tile_size, floor_height(tile), (tile.y + 0.5) * tile_size)


func world_to_tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / tile_size), floori(at.z / tile_size))


## The tile whose floor a downward ray meets first, looking through walls and cover.
func pick(origin: Vector3, direction: Vector3) -> Vector2i:
	const STRIDE := 0.05
	const LOWEST := -3.0
	if direction.y >= -0.01:
		return NO_TILE
	var at := origin + direction * maxf(0.0, (origin.y - STRIDE) / -direction.y)
	while at.y > LOWEST:
		var tile := world_to_tile(at)
		if has_tile(tile) and at.y <= floor_height(tile):
			return tile
		at += direction * STRIDE
	return NO_TILE
