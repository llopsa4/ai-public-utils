extends RefCounted
## Works out which tall tiles and roofs stand between the camera and the units.
## Built once per map state: make a new one after map.set_kind.

const BattleMap := preload("res://src/map/battle_map.gd")

## Obstacles lower than this leave a unit's head in view, so they never fade.
const MIN_HEIGHT := 1.5
const HALF_WIDTH := 0.4
const BODY_HEIGHT := 1.7
## Tiles; at the flattest camera tilt no wall farther away than this can hide a unit.
const REACH := 4

var map: BattleMap
## Tall tile to its box, widened by half a unit.
var _boxes := {}
var _roof_boxes: Array[AABB] = []
## Unit tile to the Array of tall tiles within reach, filled as needed.
var _near := {}


func _init(for_map: BattleMap) -> void:
	map = for_map
	var side := map.tile_size
	for y in map.size.y:
		for x in map.size.x:
			var tile := Vector2i(x, y)
			if is_tall(tile):
				var bottom := map.floor_height(tile)
				_boxes[tile] = AABB(
						Vector3(x * side - HALF_WIDTH, bottom, y * side - HALF_WIDTH),
						Vector3(side + HALF_WIDTH * 2.0, map.top_height(tile) - bottom, side + HALF_WIDTH * 2.0))
	for roof in map.roofs:
		_roof_boxes.append(AABB(
				Vector3(roof.position.x * side - HALF_WIDTH, map.roof_height(), roof.position.y * side - HALF_WIDTH),
				Vector3(roof.size.x * side + HALF_WIDTH * 2.0, 0.3, roof.size.y * side + HALF_WIDTH * 2.0)))


func is_tall(tile: Vector2i) -> bool:
	return map.top_height(tile) - map.floor_height(tile) >= MIN_HEIGHT


## Returns {"tiles": {Vector2i: true}, "roofs": {int: true}} for units with feet at `units`.
func hidden_by(camera: Vector3, units: Array[Vector3]) -> Dictionary:
	var tiles := {}
	var roofs := {}
	for feet in units:
		for tile: Vector2i in _tall_near(map.world_to_tile(feet)):
			if not tiles.has(tile) and _boxes[tile].intersects_segment(feet, camera) != null:
				tiles[tile] = true
		var head := feet + Vector3.UP * BODY_HEIGHT
		var inside := map.roof_over(feet)
		for i in _roof_boxes.size():
			if i == inside:
				roofs[i] = true
				_open_front(map.roofs[i], camera, tiles)
			elif not roofs.has(i) and (_roof_boxes[i].intersects_segment(feet, camera) != null
					or _roof_boxes[i].intersects_segment(head, camera) != null):
				roofs[i] = true
	return {"tiles": tiles, "roofs": roofs}


## With somebody inside, the whole near side of a house opens so the room can be read.
func _open_front(house: Rect2i, camera: Vector3, tiles: Dictionary) -> void:
	var last := house.end - Vector2i.ONE
	var middle := (Vector2(house.position) + Vector2(house.size) * 0.5) * map.tile_size
	var x := last.x if camera.x > middle.x else house.position.x
	var y := last.y if camera.z > middle.y else house.position.y
	for i in range(house.position.x, house.end.x):
		if _boxes.has(Vector2i(i, y)):
			tiles[Vector2i(i, y)] = true
	for i in range(house.position.y, house.end.y):
		if _boxes.has(Vector2i(x, i)):
			tiles[Vector2i(x, i)] = true


func _tall_near(center: Vector2i) -> Array:
	if not _near.has(center):
		var found: Array[Vector2i] = []
		for y in range(center.y - REACH, center.y + REACH + 1):
			for x in range(center.x - REACH, center.x + REACH + 1):
				if _boxes.has(Vector2i(x, y)):
					found.append(Vector2i(x, y))
		_near[center] = found
	return _near[center]
