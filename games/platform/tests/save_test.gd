extends SceneTree
## P13: save slots. Each autosave trigger (rest, unlock, boss defeat, quit) writes the slot;
## reloading restores unlocks, the beaten Warden, the last shrine, currency, the remains and play
## time; an older or broken file is refused safely (kept aside, never half-loaded); deleting works.
## Saves go to user://test_saves, never to the player's real slots.

const DIR := "user://test_saves"

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveSlots.directory = DIR
	_clean()
	_format_round_trip()
	_refused_files()
	_delete_and_pick()
	await _triggers_and_reload()
	_clean()
	DirAccess.remove_absolute(DIR)
	SaveSlots.selected = 0
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Save tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for n in range(1, SaveSlots.COUNT + 1):
		for suffix: String in ["", ".bad", ".tmp"]:
			if FileAccess.file_exists(SaveSlots.path(n) + suffix):
				DirAccess.remove_absolute(SaveSlots.path(n) + suffix)


func _write_text(slot: int, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(SaveSlots.path(slot), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _format_round_trip() -> void:
	var s := SaveGame.new()
	s.area = "Castle outskirts"
	s.abilities = ["wall_jump"]
	s.bosses = ["gate_warden"]
	s.shrine = "shrine_0"
	s.currency = 42
	s.remains_at = Vector2(3.5, 1.4)
	s.remains_amount = 9
	s.rooms = ["Road", "Courtyard"]
	s.play_time = 123.5
	_check(SaveSlots.write(1, s), "a slot can be written")
	_check(SaveSlots.status(1) == SaveSlots.Status.OK, "a written slot reads as OK")
	var back := SaveSlots.load_slot(1)
	_check(back != null, "a written slot loads")
	if back != null:
		_check(back.to_dict() == s.to_dict(), "every saved field comes back unchanged")
	_check(SaveSlots.write(1, s), "a slot can be overwritten")
	_check(not FileAccess.file_exists(SaveSlots.path(1) + ".tmp"), "no temporary file is left behind")
	_check(SaveSlots.status(2) == SaveSlots.Status.EMPTY, "an unused slot is empty")
	_check(SaveSlots.load_slot(2) == null, "an empty slot loads nothing")


func _refused_files() -> void:
	# Formats 1 and 2 are the knight game's saves (DESIGN §13).
	var first := SaveGame.new().to_dict()
	first["format"] = 1
	first.erase("difficulty")
	var older := SaveGame.new().to_dict()
	older["format"] = 2
	var newer := SaveGame.new().to_dict()
	newer["format"] = SaveGame.FORMAT_VERSION + 1
	var unknown_difficulty := SaveGame.new().to_dict()
	unknown_difficulty["difficulty"] = "nightmare"
	var cases := {
		"broken JSON": "{\"format\": 1, \"area\": ",
		"not an object": "[1, 2, 3]",
		"a format 1 save": JSON.stringify(first),
		"older format": JSON.stringify(older),
		"newer format": JSON.stringify(newer),
		"an unknown difficulty": JSON.stringify(unknown_difficulty),
		"no format": "{\"area\": \"x\"}",
	}
	var wrong_type := SaveGame.new().to_dict()
	wrong_type["abilities"] = "wall_jump"
	cases["a field of the wrong type"] = JSON.stringify(wrong_type)
	var negative := SaveGame.new().to_dict()
	negative["currency"] = -5
	cases["negative currency"] = JSON.stringify(negative)
	for what: String in cases:
		_write_text(2, cases[what])
		_check(SaveSlots.status(2) == SaveSlots.Status.REFUSED, "%s is refused" % what)
		_check(SaveSlots.load_slot(2) == null, "%s loads nothing" % what)
	var text: String = cases["older format"]
	_write_text(2, text)
	_check(SaveSlots.write(2, SaveGame.new()), "a refused slot can be started over")
	_check(FileAccess.get_file_as_string(SaveSlots.path(2) + ".bad") == text, "the refused file is kept aside as .bad")
	_check(SaveSlots.status(2) == SaveSlots.Status.OK, "the started-over slot loads")


func _delete_and_pick() -> void:
	_check(SaveSlots.delete(1), "deleting a used slot works")
	_check(SaveSlots.status(1) == SaveSlots.Status.EMPTY, "a deleted slot is empty")
	_check(not SaveSlots.delete(1), "deleting an empty slot reports nothing deleted")
	_check(not SaveSlots.write(0, SaveGame.new()) and not SaveSlots.write(4, SaveGame.new()), "only slots 1–3 exist")
	SaveSlots.selected = 3
	_check(SaveSlots.chosen() == 3, "the selected slot is the one played")
	SaveSlots.selected = 0
	_check(SaveSlots.chosen() == 0, "no slot chosen means no saving (no --slot argument in tests)")
	_clean()


# --- In the game ------------------------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Deletes the slot, runs `trigger`, waits a frame and returns the saved game (null if not written).
func _written_by(trigger: Callable) -> SaveGame:
	SaveSlots.delete(1)
	trigger.call()
	await process_frame
	await process_frame
	return SaveSlots.load_slot(1)


func _warden(main: Node3D) -> GateWarden:
	for e: Enemy in (main.get("room") as TestRoom).enemies:
		if e is GateWarden:
			return e
	return null


func _triggers_and_reload() -> void:
	Abilities.clear()
	SaveSlots.selected = 1
	var main := _start()
	await _wait(2)
	var keeper: SaveKeeper = main.get("keeper")
	var loop: ShrineLoop = main.get("loop")
	var room: TestRoom = main.get("room")
	var hero: Player = main.get("hero")
	_check(keeper != null, "a chosen slot gets a SaveKeeper")
	if keeper == null:
		main.queue_free()
		return
	_check(SaveSlots.status(1) == SaveSlots.Status.EMPTY, "starting a new game writes nothing yet")
	var shrine: Shrine = room.shrines[0]
	_check(shrine.id == "shrine_0", "a shrine without an id is named by its order")

	var after_rest := await _written_by(func() -> void: loop.rest_at(shrine))
	_check(after_rest != null and after_rest.shrine == shrine.id, "resting writes the slot with that shrine")
	_check(after_rest != null and after_rest.area == room.area_name, "the slot records the area")

	var after_unlock := await _written_by(func() -> void: Abilities.grant("test_unlock"))
	_check(after_unlock != null and after_unlock.abilities.has("test_unlock"), "gaining an unlock writes the slot")

	var warden := _warden(main)
	var after_boss := await _written_by(func() -> void:
		while not warden.defeated:
			warden.take_strike(Vector2(1.0, 0.0), 1, warden.center() - Vector2(1.0, 0.0)))
	_check(after_boss != null and after_boss.bosses.has("gate_warden"), "defeating the Warden writes the slot")
	_check(after_boss != null and after_boss.abilities.has(Abilities.WALL_JUMP), "the Warden's unlock is in the same save")

	# Carry some currency, die away from the shrine (dropping it), then pick up a little more.
	loop.wallet.add(30)
	hero.position = Vector3(shrine.position.x + 6.0, hero.position.y, 0.0)
	await _wait(1)
	hero.motor.reset()
	hero.health.points = 1
	hero.take_damage(1, hero.position.x - 1.0)
	await _wait(1)
	_check(loop.remains_amount() > 0, "dying dropped the remains")
	var dropped_at := Vector2(loop.remains.position.x, loop.remains.position.y)
	var dropped := loop.remains_amount()
	loop.wallet.add(5)
	await _wait(30)
	var played := keeper.game.play_time
	_check(played > 0.4, "play time counts while playing (%.2f s)" % played)
	paused = true
	await process_frame
	await process_frame
	await process_frame
	_check(is_equal_approx(keeper.game.play_time, played), "play time stops while paused")
	paused = false

	var after_quit := await _written_by(func() -> void: keeper.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST))
	_check(after_quit != null, "quitting writes the slot")
	_check(after_quit != null and after_quit.remains_amount == dropped, "the save holds the remains")
	_check(after_quit != null and after_quit.currency == 5, "the save holds the carried currency")
	main.queue_free()
	await process_frame
	await process_frame

	# Continue: a fresh session (abilities cleared) loading slot 1.
	Abilities.clear()
	main = _start()
	await _wait(2)
	keeper = main.get("keeper")
	loop = main.get("loop")
	room = main.get("room")
	hero = main.get("hero")
	shrine = room.shrines[0]
	warden = _warden(main)
	_check(Abilities.has(Abilities.WALL_JUMP) and Abilities.has("test_unlock"), "reloading restores the unlocks")
	_check(warden.defeated and not warden.visible, "the beaten Warden stays down after reloading")
	_check(loop.active_shrine == shrine and shrine.is_lit(), "the last shrine is active again")
	_check(hero.position.distance_to(shrine.respawn_point()) < 0.5, "the hero continues at the last shrine")
	_check(hero.health.points == hero.health.max_points, "the hero continues with full health")
	_check(loop.wallet.carried == 5, "the carried currency comes back")
	_check(loop.remains != null and loop.remains_amount() == dropped, "the remains come back")
	if loop.remains != null:
		_check(Vector2(loop.remains.position.x, loop.remains.position.y).distance_to(dropped_at) < 0.01, "the remains lie where they were dropped")
	_check(keeper.game.play_time >= played, "play time carries on from the save")
	# Beating nothing new, resting again keeps the Warden in the list.
	loop.rest_at(shrine)
	await process_frame
	await process_frame
	var again := SaveSlots.load_slot(1)
	_check(again != null and again.bosses == ["gate_warden"], "the beaten-boss list is kept, not duplicated")
	main.queue_free()
	await process_frame
