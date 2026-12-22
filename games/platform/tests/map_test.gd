extends SceneTree
## P15: the map. Doors are found between rooms that touch edge to edge (not between overlapping
## rooms or corners); every room of the slice is reachable through doors; entering a room reveals it
## and the reveal is saved and comes back on loading; markers sit where their things are and only
## in revealed rooms; the map key opens and closes the screen, pausing the game and giving the
## pause back as it was. Saves go to user://test_saves, never to the player's real slots.

const DIR := "user://test_saves"
const SCENE := "res://src/level/outskirts.tscn"

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveSlots.directory = DIR
	_clean()
	Abilities.clear()
	_door_rules()
	_slice_doors()
	_geometry()
	await _in_game()
	_clean()
	DirAccess.remove_absolute(DIR)
	SaveSlots.selected = 0
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Map tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for n in range(1, SaveSlots.COUNT + 1):
		for suffix: String in ["", ".bad", ".tmp"]:
			if FileAccess.file_exists(SaveSlots.path(n) + suffix):
				DirAccess.remove_absolute(SaveSlots.path(n) + suffix)


func _room(room_name: String, x: float, y: float, w: float, h: float) -> Dictionary:
	return {"name": room_name, "rect": Rect2(x, y, w, h)}


func _door_rules() -> void:
	var rooms: Array[Dictionary] = [
		_room("A", 0, 0, 10, 10),
		_room("B", 10, 2, 10, 5),     # right of A: a door on x = 10, y 2..7
		_room("C", 0, 10, 10, 5),     # above A: a door on y = 10, x 0..10
		_room("D", 20, 7, 5, 5),      # meets B at a corner only: no door
		_room("E", 5, 5, 10, 10),     # overlaps A, B and C: no doors
		_room("F", 30, 0, 5, 5),      # far away
	]
	var found := WorldMap.doors(rooms)
	var pairs := {}
	for d: Dictionary in found:
		pairs["%s-%s" % [d["a"], d["b"]]] = d
	_check(pairs.size() == 2, "only the two edge-to-edge pairs get a door (%s)" % str(pairs.keys()))
	if pairs.has("A-B"):
		_check(pairs["A-B"]["from"] == Vector2(10, 2) and pairs["A-B"]["to"] == Vector2(10, 7), "the A–B door is the shared part of the wall")
	if pairs.has("A-C"):
		_check(pairs["A-C"]["from"] == Vector2(0, 10) and pairs["A-C"]["to"] == Vector2(10, 10), "the A–C door lies along the shared floor")
	# The order of the two rooms does not matter.
	var flipped: Array[Dictionary] = [rooms[1], rooms[0]]
	var back := WorldMap.doors(flipped)
	_check(back.size() == 1 and back[0]["from"] == Vector2(10, 2) and back[0]["to"] == Vector2(10, 7), "a door is found whichever room comes first")


func _slice_doors() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Outskirts.LEVEL_PATH))
	var rooms: Array[Dictionary] = []
	for r: Dictionary in data["rooms"]:
		rooms.append({"name": r["name"], "rect": Rect2(r["x"], r["y"], r["w"], r["h"])})
	var found := WorldMap.doors(rooms)
	var links := {}
	for d: Dictionary in found:
		links[d["a"]] = links.get(d["a"], []) + [d["b"]]
		links[d["b"]] = links.get(d["b"], []) + [d["a"]]
	_check(found.size() == rooms.size() - 1, "the slice's rooms form a chain of doors (%d doors, %d rooms)" % [found.size(), rooms.size()])
	var seen := {"Village road": true}
	var queue: Array = ["Village road"]
	while not queue.is_empty():
		var at: String = queue.pop_back()
		for next: String in links.get(at, []):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	_check(seen.size() == rooms.size(), "every room can be reached from the first room through doors")
	_check(not (links.get("Village road", []) as Array).has("Back alley"), "the drop from the alley to the road is not a door")


func _geometry() -> void:
	var fitted := MapView.fit(Rect2(0, 0, 100, 50), Vector2(1280, 720))
	var top_left := MapView.to_screen(fitted, Vector2(0, 50))
	var bottom_right := MapView.to_screen(fitted, Vector2(100, 0))
	_check(bottom_right.x > top_left.x and bottom_right.y > top_left.y, "the world's up is the screen's up")
	_check(top_left.x >= MapView.MARGIN.x - 0.01 and top_left.y >= MapView.MARGIN.y - 0.01, "the map starts inside the margins")
	_check(bottom_right.x <= 1280.0 - MapView.MARGIN.z + 0.01 and bottom_right.y <= 720.0 - MapView.MARGIN.w + 0.01, "the map ends inside the margins")
	_check(is_equal_approx((bottom_right.x - top_left.x) / (bottom_right.y - top_left.y), 2.0), "the map keeps its proportions")


# --- In the game ------------------------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(main)
	return main


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _kinds(map: WorldMap) -> Dictionary:
	var out := {}
	for m: Dictionary in map.markers():
		out[m["kind"]] = out.get(m["kind"], []) + [m["at"]]
	return out


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	return e


func _in_game() -> void:
	SaveSlots.selected = 1
	var main := _start()
	await _wait(2)
	var hero: Player = main.get("hero")
	var level: Outskirts = main.get("room")
	var map: WorldMap = main.get("world_map")
	var view: MapView = main.get("map_view")
	var loop: ShrineLoop = main.get("loop")
	var keeper: SaveKeeper = main.get("keeper")
	_check(map != null and view != null, "the outskirts get a map and a map screen")
	if map == null or view == null or keeper == null:
		main.queue_free()
		return
	_check(Array(map.revealed) == ["Village road"], "a new game has explored only the room it starts in (%s)" % str(map.revealed))
	_check(map.revealed.hash() == keeper.game.rooms.hash() and is_same(map.revealed, keeper.game.rooms), "the map shares the save's room list")
	_check(map.visible_doors().size() == 1, "the door out of the first room shows before the next room is entered")

	# Markers: the hero and the shrine show; the gunner's room is not revealed yet.
	var kinds := _kinds(map)
	_check(kinds.get(WorldMap.HERO, []) == [hero.center()], "the hero's marker is on the hero")
	_check(kinds.get(WorldMap.SHRINE, []) == [level.shrines[0].center()], "the shrine's marker is on the shrine")
	_check(not kinds.has(WorldMap.BOSS), "a boss in an unexplored room is not on the map")
	_check(not kinds.has(WorldMap.REMAINS), "no remains, no marker")

	# Walking into the next room reveals it; only that one.
	hero.position = Vector3(40.0, 0.95, 0.0)
	await _wait(3)
	_check(map.is_revealed("Shelled houses"), "entering the Shelled houses reveals it")
	_check(not map.is_revealed("Church square") and not map.is_revealed("Roadblock"), "rooms not entered stay hidden")
	_check(map.visible_rooms().size() == 2, "two rooms are drawn")
	var before := map.revealed.size()
	hero.position = Vector3(10.0, 0.95, 0.0)
	await _wait(3)
	_check(map.revealed.size() == before, "going back does not reveal anything twice")

	# The gunner's marker appears once its room is entered and goes when it is beaten.
	var gunner: MgGunner = null
	for e: Enemy in level.enemies:
		if e is MgGunner:
			gunner = e
	hero.position = Vector3(104.0, 0.95, 0.0)
	await _wait(3)
	hero.position = Vector3(10.0, 0.95, 0.0)
	await _wait(3)
	kinds = _kinds(map)
	_check(kinds.get(WorldMap.BOSS, []) == [gunner.spawn], "the gunner's marker sits where he sleeps")
	gunner.defeat()
	_check(not _kinds(map).has(WorldMap.BOSS), "a beaten boss leaves the map")
	Abilities.clear()

	# Remains: die away from the shrine in an explored room.
	loop.wallet.add(30)
	hero.position = Vector3(20.0, 0.95, 0.0)
	await _wait(3)
	hero.motor.reset()
	hero.health.points = 1
	hero.take_damage(1, hero.position.x - 1.0)
	await _wait(2)
	_check(loop.remains_amount() > 0, "dying dropped the remains")
	kinds = _kinds(map)
	_check(kinds.get(WorldMap.REMAINS, []) == [Vector2(loop.remains.position.x, loop.remains.position.y)], "the remains' marker sits on the remains")
	_check(MapView.MARKER_LABELS[WorldMap.SHRINE] == "Aid station" and MapView.MARKER_LABELS[WorldMap.REMAINS] == "Dropped pack", "the legend says aid station and dropped pack")

	# The reveal is saved and comes back.
	var seen := map.revealed.duplicate()
	_check(keeper.save_now(), "the game saves")
	var loaded := SaveSlots.load_slot(1)
	_check(loaded != null and loaded.rooms == seen, "the revealed rooms are in the save (%s)" % str(loaded.rooms if loaded != null else null))
	main.queue_free()
	await process_frame
	await process_frame
	var again := _start()
	await _wait(2)
	var map2: WorldMap = again.get("world_map")
	_check(map2.revealed == seen, "loading the slot restores the explored rooms (%s)" % str(map2.revealed))
	_check(not map2.is_revealed("Church square"), "a room never entered is still hidden after loading")
	_check(map2.is_revealed("Roadblock"), "a room entered earlier is still drawn after loading")
	again.queue_free()
	await process_frame
	await process_frame

	# Without a slot the map still works, just unsaved.
	SaveSlots.selected = 0
	var unsaved := _start()
	await _wait(2)
	var map3: WorldMap = unsaved.get("world_map")
	_check(map3 != null and unsaved.get("keeper") == null and Array(map3.revealed) == ["Village road"], "an unsaved game starts a fresh map")
	await _screen(unsaved)


## The screen: the map key opens it and pauses; again closes it and the game runs on.
func _screen(main: Node3D) -> void:
	var view: MapView = main.get("map_view")
	_check(InputMap.action_has_event(Controls.MAP, _key(KEY_TAB)), "Tab is the default map key")
	_check(Controls.button_label(Controls.MAP) == "View", "View is the default pad button")
	_check(not view.is_open() and not paused, "the map starts closed and the game runs")
	view._input(_key(KEY_TAB))
	_check(view.is_open() and paused, "the map key opens the map and pauses the game")
	await process_frame
	view._input(_key(KEY_TAB))
	_check(not view.is_open() and not paused, "the map key closes it and the game runs again")
	view.open()
	view._input(_key(KEY_ESCAPE))
	_check(not view.is_open() and not paused, "Escape closes the map")
	# Opened over a paused game (the pause menu), closing leaves it paused.
	paused = true
	view.open()
	view.close()
	_check(paused, "closing the map over the pause menu leaves the game paused")
	paused = false
	view.open()
	main.queue_free()
	await process_frame
	await process_frame
	_check(not paused, "leaving the game with the map open does not leave it paused")
