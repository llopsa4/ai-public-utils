extends SceneTree
## P7: shrine rest, death loop and enemy reset. Enemies pay currency when defeated; dying drops the
## carried currency where the hero fell and returns them to the last shrine rested at (the room spawn
## before any); walking onto the remains gives it back; resting restores health and brings every enemy
## back. The recovery walk uses scripted input with fixed physics steps.

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _scene_wallet_and_drops()
	await _scene_die_respawn_recover()
	await _scene_rest()
	await _scene_second_death_replaces_remains()
	await _scene_air_death_lands_on_floor()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("World tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


# --- Helpers ---------------------------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.MELEE, Controls.AIM_UP, Controls.AIM_DOWN, Controls.INTERACT]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _enemy(main: Node3D, type: Variant) -> Enemy:
	for e: Enemy in (main.get("room") as TestRoom).enemies:
		if is_instance_of(e, type):
			return e
	return null


func _defeat(e: Enemy) -> void:
	while not e.defeated:
		e.take_strike(Vector2(1.0, 0.0), 1, e.center() - Vector2(1.0, 0.0))


## Kills the hero in one blow, with the hurt invulnerability cleared first.
func _kill(hero: Player) -> void:
	hero.motor.reset()
	hero.health.points = 1
	hero.take_damage(1, hero.position.x - 1.0)


func _drop_for(type: String) -> int:
	return int(ShrineLoop.load_data()["drops"][type])


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Holds the move input towards `x` until the hero is within 0.3 of it (at most `limit` frames).
func _walk_to(hero: Player, x: float, limit: int) -> void:
	for i in limit:
		var dx := x - hero.position.x
		if absf(dx) < 0.3:
			break
		Input.action_press(Controls.MOVE_RIGHT if dx > 0.0 else Controls.MOVE_LEFT)
		Input.action_release(Controls.MOVE_LEFT if dx > 0.0 else Controls.MOVE_RIGHT)
		await physics_frame
	Input.action_release(Controls.MOVE_LEFT)
	Input.action_release(Controls.MOVE_RIGHT)


# --- Scenes ----------------------------------------------------------------------------------

func _scene_wallet_and_drops() -> void:
	var w := Wallet.new()
	w.add(5)
	w.add(0)
	w.add(-3)
	_check(w.carried == 5, "the wallet adds positive amounts only")
	_check(w.take_all() == 5 and w.carried == 0, "take_all empties the wallet and returns it")
	var main := _start()
	await physics_frame
	var loop: ShrineLoop = main.get("loop")
	var soldier := _enemy(main, HollowSoldier)
	_defeat(soldier)
	_check(loop.wallet.carried == _drop_for("hollow_soldier"), "a defeated soldier pays its drop (%d)" % loop.wallet.carried)
	var bat := _enemy(main, CarrionBat)
	_defeat(bat)
	_check(loop.wallet.carried == _drop_for("hollow_soldier") + _drop_for("carrion_bat"), "drops add up")
	await _end(main)


func _scene_die_respawn_recover() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var loop: ShrineLoop = main.get("loop")
	var spawn: Vector3 = main.spawn_point()
	_defeat(_enemy(main, CarrionBat))
	var carried := loop.wallet.carried
	_check(carried > 0, "the hero carries currency before dying")
	# Die on the floor at x = -7, clear of the ledges and enemies.
	hero.position = Vector3(-7.0, 0.95, 0.0)
	await _wait(3)
	var fell_at := hero.position
	_kill(hero)
	_check(hero.position.distance_to(spawn) < 0.01, "the hero respawns at the room spawn before any shrine is rested at")
	_check(hero.health.points == hero.health.max_points, "the hero respawns with full health")
	_check(loop.wallet.carried == 0, "dying empties the wallet")
	_check(loop.remains != null and loop.remains_amount() == carried, "the carried currency lies where the hero fell")
	if loop.remains != null:
		_check(absf(loop.remains.position.x - fell_at.x) < 0.01, "the remains lie at the death spot (x)")
		_check(absf((loop.remains.position.y - loop.remains.size.y * 0.5) - 0.0) < 0.05, "the remains rest on the floor (y=%.2f)" % loop.remains.position.y)
	# Walk back by input; the pile returns the currency.
	await _walk_to(hero, -7.0, 600)
	await _wait(2)
	_check(loop.remains == null, "touching the remains picks them up")
	_check(loop.wallet.carried == carried, "recovering the remains gives the currency back (%d of %d)" % [loop.wallet.carried, carried])
	_check(loop._display._message.text == "Pack recovered  +%d supplies" % carried, "the message says the pack is back (%s)" % loop._display._message.text)
	_check(loop._display._currency.text == "Supplies  %d" % carried, "the readout counts supplies (%s)" % loop._display._currency.text)
	await _end(main)


func _scene_rest() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var loop: ShrineLoop = main.get("loop")
	var room: TestRoom = main.get("room")
	var shrine: Shrine = room.shrines[0]
	var soldier := _enemy(main, HollowSoldier)
	_defeat(soldier)
	soldier.position.x += 1.0
	hero.health.points = 1
	hero.health_changed.emit(hero.health.points, hero.health.max_points)
	# Out of reach: pressing interact does nothing.
	hero.position = Vector3(-7.0, 0.95, 0.0)
	await _wait(3)
	Input.action_press(Controls.INTERACT)
	await _wait(2)
	Input.action_release(Controls.INTERACT)
	await _wait(1)
	_check(loop.active_shrine == null and hero.health.points == 1, "interact away from a shrine does not rest")
	# Walk to the shrine by input and rest.
	await _walk_to(hero, shrine.base.x + 0.3, 600)
	await _wait(3)
	Input.action_press(Controls.INTERACT)
	await _wait(2)
	Input.action_release(Controls.INTERACT)
	await _wait(1)
	_check(loop.active_shrine == shrine and shrine.is_lit(), "interact at the shrine rests and lights it")
	_check(hero.health.points == hero.health.max_points, "resting restores health")
	_check(not soldier.defeated and soldier.health.points == soldier.health.max_points, "resting brings a defeated enemy back at full health")
	_check(absf(soldier.position.x - soldier.spawn.x) < 0.2, "resting puts the enemy back at its spawn")
	# Die elsewhere: the hero comes back at the shrine.
	hero.position = Vector3(-7.0, 0.95, 0.0)
	await _wait(3)
	_kill(hero)
	_check(absf(hero.position.x - shrine.base.x) < 0.01, "after resting, death returns the hero to that shrine")
	await _end(main)


func _scene_second_death_replaces_remains() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var loop: ShrineLoop = main.get("loop")
	loop.wallet.add(40)
	hero.position = Vector3(-7.0, 0.95, 0.0)
	await _wait(3)
	_kill(hero)
	_check(loop.remains_amount() == 40, "first death drops 40")
	# Die again with currency but without recovering the first pile (it lies at x = -7).
	_check(loop.remains != null, "the first pile is still there before the second death")
	loop.wallet.add(15)
	hero.position = Vector3(-9.0, 0.95, 0.0)
	await _wait(3)
	_kill(hero)
	_check(loop.remains_amount() == 15, "a second death before recovering replaces the old pile (%d)" % loop.remains_amount())
	await _end(main)


func _scene_air_death_lands_on_floor() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var loop: ShrineLoop = main.get("loop")
	loop.wallet.add(20)
	# On the low ledge: the pile rests on it, not on the floor below.
	hero.position = Vector3(-3.0, 3.0, 0.0)
	_kill(hero)
	_check(loop.remains != null and absf(loop.remains.position.y - (2.0 + loop.remains.size.y * 0.5)) < 0.05, "a death above a ledge leaves the pile on the ledge (y=%.2f)" % (loop.remains.position.y if loop.remains != null else -99.0))
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
