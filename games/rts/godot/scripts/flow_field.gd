extends RefCounted

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1),
]
const UNREACHABLE := 0x7fffffff
const NO_INDEX := -1

var bounds: Rect2i
var distance := PackedInt32Array()
var next := PackedInt32Array()
var _terrain: PackedByteArray


func _init(map_bounds: Rect2i, terrain: PackedByteArray) -> void:
	bounds = map_bounds
	_terrain = terrain
	distance.resize(terrain.size())
	next.resize(terrain.size())


func index(cell: Vector2i) -> int:
	return cell.y * bounds.size.x + cell.x


func cell_at(slot: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(slot % bounds.size.x, slot / bounds.size.x)


func rebuild(headquarters: Rect2i, barricade: Vector2i, breach_cost: int) -> void:
	distance.fill(UNREACHABLE)
	next.fill(NO_INDEX)
	var barricade_index := index(barricade) if bounds.has_point(barricade) else NO_INDEX
	var solid := _terrain.duplicate()
	if barricade_index != NO_INDEX:
		solid[barricade_index] = 1

	# Reverse Dijkstra. Small integer step costs let a circular queue replace a heap.
	var buckets: Array[Array] = []
	var bucket_count := 15 + breach_cost
	for i in bucket_count:
		buckets.append([])
	var pending := 0
	for y in range(headquarters.position.y, headquarters.end.y):
		for x in range(headquarters.position.x, headquarters.end.x):
			var target := index(Vector2i(x, y))
			distance[target] = 0
			solid[target] = 1
			buckets[0].append(target)
			pending += 1

	var cost := 0
	while pending > 0:
		var bucket: Array = buckets[cost % bucket_count]
		while not bucket.is_empty():
			var current: int = bucket.pop_back()
			pending -= 1
			if distance[current] != cost:
				continue
			var cell := cell_at(current)
			var enter := breach_cost if current == barricade_index else 0
			for i in DIRECTIONS.size():
				var offset := DIRECTIONS[i]
				var neighbor := cell + offset
				if not bounds.has_point(neighbor):
					continue
				var slot := index(neighbor)
				if _terrain[slot] != 0:
					continue
				var diagonal := i >= 4
				if diagonal and (solid[index(Vector2i(neighbor.x, cell.y))] != 0
						or solid[index(Vector2i(cell.x, neighbor.y))] != 0):
					continue
				var newer := cost + enter + (14 if diagonal else 10)
				if newer < distance[slot]:
					distance[slot] = newer
					next[slot] = current
					buckets[newer % bucket_count].append(slot)
					pending += 1
		cost += 1
