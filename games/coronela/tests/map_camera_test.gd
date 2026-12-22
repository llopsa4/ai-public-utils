extends SceneTree
## Headless check of the greybox map (C4): map rules, camera turns and limits, wall fade.

const BattleMap := preload("res://src/map/battle_map.gd")
const WallFade := preload("res://src/map/wall_fade.gd")
const STEP := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = load("res://src/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.rig.set_process(false)
	_test_map(main.map)
	_test_camera(main.rig, main.map)
	_test_fade(main)
	print("map_camera_test: %s" % ("OK" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func _test_map(map: BattleMap) -> void:
	for tile in _tiles(map):
		if map.world_to_tile(map.tile_to_world(tile)) != tile:
			check(false, "tile %s survives the trip to world and back" % tile)
	for kind: String in map.kinds:
		check(map.kinds.has(map.kinds[kind].get("becomes", "ground")), "%s turns into a known kind" % kind)

	# Every unit can reach every other one, trenches and houses included.
	var first: Vector2i = map.starts.squad[0]
	var reached := {first: true}
	var queue: Array[Vector2i] = [first]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_back()
		for side in BattleMap.NEIGHBOURS:
			if not reached.has(tile + side) and map.can_step(tile, tile + side):
				reached[tile + side] = true
				queue.append(tile + side)
	for team: String in map.starts:
		for tile: Vector2i in map.starts[team]:
			check(reached.has(tile), "%s start %s is reachable" % [team, tile])

	check(not map.can_step(Vector2i(8, 5), Vector2i(8, 6)), "a trench side needs a step")
	check(map.can_step(Vector2i(9, 5), Vector2i(9, 6)), "a step leads into the trench")
	check(not map.is_walkable(BattleMap.NO_TILE), "outside the map is not walkable")

	var fresh := BattleMap.new()
	fresh.load_from("res://data/maps/trench_greybox.json")
	var gabion := Vector2i(18, 5)
	check(fresh.cover_of(gabion) == "full", "a tall gabion is full cover")
	fresh.set_kind(gabion, fresh.kinds[fresh.kind_at(gabion)].becomes)
	check(fresh.cover_of(gabion) == "half", "a shot gabion is half cover")


func _test_camera(rig: Node3D, map: BattleMap) -> void:
	var middle := Vector3(map.world_size().x, 0.0, map.world_size().y) * 0.5
	rig.look_at_point(middle)
	rig.snap()
	var before: Transform3D = rig.camera.global_transform
	var seen: Array[Vector3] = []
	for i in 4:
		seen.append(rig.camera.global_position - middle)
		rig.turn(1)
		rig.snap()
	for i in 4:
		check(seen[i].rotated(Vector3.UP, PI / 2.0).is_equal_approx(seen[(i + 1) % 4]),
				"turn %d is exactly 90 degrees" % i)
	check(rig.camera.global_transform.is_equal_approx(before), "four turns come full circle")

	rig.turns = 0
	rig.snap()
	rig.turn(1)
	for i in 60:
		rig.advance(STEP)
	check(absf(rig.rotation_degrees.y - 135.0) < 0.1, "a turn settles within a second")
	rig.turn(-1)
	for i in 120:
		rig.advance(STEP)
	check(rig.camera.global_position.distance_to(before.origin) < 0.01, "turning back undoes a turn")
	rig.snap()

	for i in 4:
		var start: Vector3 = rig.target
		rig.pan(Vector2(2.0, 0.0))
		check((rig.target - start).normalized().is_equal_approx(rig.camera.global_basis.x),
				"right stays right on screen at turn %d" % i)
		rig.look_at_point(middle)
		rig.snap()
		var from := Vector2(600, 300)
		var to := Vector2(700, 380)
		var grabbed := _ground(rig.camera, from)
		rig.drag(from, to)
		check(_ground(rig.camera, to).distance_to(grabbed) < 0.01, "drag holds the ground at turn %d" % i)
		rig.look_at_point(middle)
		rig.turn(1)
		rig.snap()

	for limit: String in ["near", "far"]:
		for i in 50:
			rig.zoom_by(0.1 if limit == "far" else -0.1)
		rig.snap()
		check(is_equal_approx(rig.distance(), rig.tuning["distance_" + limit]), "zoom stops at " + limit)
		check(rig.pitch() >= 50.0 and rig.pitch() <= 60.0, "tilt stays within 50-60 at " + limit)

	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for i in 100:
			rig.pan(way * 5.0)
		var at := Vector2(rig.target.x, rig.target.z)
		check(at.clamp(Vector2.ZERO, map.world_size()) == at, "the view stays over the map going %s" % way)
	rig.zoom = rig.tuning.start_zoom

	# Pointing at open ground, a trench floor and a room inside a house.
	for tile: Vector2i in [Vector2i(14, 19), Vector2i(17, 4), Vector2i(6, 16)]:
		var point := map.tile_to_world(tile)
		rig.look_at_point(point)
		rig.snap()
		var eye: Vector3 = rig.camera.global_position
		check(map.pick(eye, (point - eye).normalized()) == tile, "pointing at %s picks it" % tile)
	check(map.pick(Vector3(-50, 10, -50), Vector3.DOWN) == BattleMap.NO_TILE, "off the map picks nothing")


func _test_fade(main: Node) -> void:
	var rig: Node3D = main.rig
	var map: BattleMap = main.map
	# A unit on every walkable tile, at every turn and both zoom limits: once the fade is applied,
	# nothing tall may hide the middle of the unit's body, and nothing at all may hide its head.
	var tried := 0
	var fade := WallFade.new(map)
	for zoom: float in [0.0, 1.0]:
		rig.zoom = zoom
		for turn in 4:
			rig.turns = turn
			for tile in _tiles(map):
				if not map.is_walkable(tile):
					continue
				tried += 1
				var feet := map.tile_to_world(tile)
				rig.look_at_point(feet)
				rig.snap()
				var eye: Vector3 = rig.camera.global_position
				var one: Array[Vector3] = [feet]
				var hidden := fade.hidden_by(eye, one)
				var blocker := _blocker(map, eye, feet + Vector3.UP * 0.9, hidden, WallFade.MIN_HEIGHT)
				if blocker == "":
					blocker = _blocker(map, eye, feet + Vector3.UP * 1.55, hidden, 0.0)
				if blocker != "":
					check(false, "unit at %s, turn %d, zoom %d is hidden by %s" % [tile, turn, zoom, blocker])
	check(tried > 4000, "the fade check covered the map")
	# The check above must be able to fail: with nothing faded, a unit indoors is hidden.
	var nothing := {"tiles": {}, "roofs": {}}
	var room := map.tile_to_world(Vector2i(8, 18))
	rig.look_at_point(room)
	rig.snap()
	check(_blocker(map, rig.camera.global_position, room + Vector3.UP * 0.9, nothing, 0.0) != "",
			"a unit indoors is hidden without the fade")

	# A unit in the west house opens its own roof and only the walls in front of it.
	rig.turns = 0
	rig.zoom = rig.tuning.start_zoom
	rig.snap()
	var indoors: Array[Vector3] = [room]
	for i in 60:
		main.view.update_fade(rig.camera.global_position, indoors, STEP)
	check(main.view.roof_fade(0) == 1.0, "the roof over a unit fades")
	check(main.view.roof_fade(1) == 0.0, "the other roof stays")
	check(main.view.wall_fade(Vector2i(8, 19)) > 0.8, "the wall in front fades")
	check(main.view.wall_fade(Vector2i(10, 14)) > 0.8, "the whole near side opens")
	check(main.view.wall_fade(Vector2i(8, 13)) == 0.0, "the wall behind stays")
	var nobody: Array[Vector3] = []
	for i in 60:
		main.view.update_fade(rig.camera.global_position, nobody, STEP)
	check(main.view.roof_fade(0) == 0.0 and main.view.wall_fade(Vector2i(8, 19)) == 0.0,
			"walls and roof come back")


## What still blocks the line from the camera to a point, using exact boxes instead of the
## fade's own stepping. "" when the view is clear.
func _blocker(map: BattleMap, eye: Vector3, point: Vector3, hidden: Dictionary,
		min_height: float) -> String:
	var side := map.tile_size
	var middle := map.world_to_tile(point)
	for y in range(middle.y - 4, middle.y + 5):
		for x in range(middle.x - 4, middle.x + 5):
			var tile := Vector2i(x, y)
			if not map.has_tile(tile) or hidden.tiles.has(tile):
				continue
			var top := map.top_height(tile)
			if top - map.floor_height(tile) < min_height:
				continue
			if AABB(Vector3(x * side, -3.0, y * side), Vector3(side, top + 3.0, side)).intersects_segment(eye, point) != null:
				return "%s at %s" % [map.kind_at(tile), tile]
	for i in map.roofs.size():
		var r := map.roofs[i]
		var roof := AABB(Vector3(r.position.x * side, map.roof_height(), r.position.y * side),
				Vector3(r.size.x * side, 0.25, r.size.y * side))
		if not hidden.roofs.has(i) and roof.intersects_segment(eye, point) != null:
			return "roof %d" % i
	return ""


func _tiles(map: BattleMap) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for y in map.size.y:
		for x in map.size.x:
			all.append(Vector2i(x, y))
	return all


func _ground(camera: Camera3D, screen: Vector2) -> Vector3:
	return Plane(Vector3.UP, 0.0).intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen))


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
