extends SceneTree
## P8: the Gate Warden's three-attack pattern (each telegraphed, each with a harmless recovery), its
## defeat unlocking wall cling and wall jump for the session, and it staying down afterwards.
## Decisions are stepped through think() with fixed 1/60 s steps; scripted runs use the real room.

const DT := 1.0 / 60.0
const FAR := Vector2(1e6, 1e6)

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Abilities.clear()
	_sleeps_until_near()
	_pattern_cycles()
	_slam_spares_the_airborne()
	_defeat_unlocks_and_stays_down()
	Abilities.clear()
	await _scene_wakes_and_hits_after_telegraph()
	Abilities.clear()
	await _scene_defeat_pays_and_survives_rest()
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Warden tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _move(w: GateWarden, v: Vector2) -> void:
	w.position += Vector3(v.x, v.y, 0.0) * DT
	if w.position.y < w.spawn.y:
		w.position.y = w.spawn.y


## Steps until the Warden reaches `target` (or gives up); returns the frames taken.
func _until(w: GateWarden, hero: Vector2, target: GateWarden.State, limit := 900) -> int:
	var frames := 0
	while w.state != target and frames < limit:
		_move(w, w.think(DT, hero, false))
		frames += 1
	return frames


func _hero_box(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(0.4, 0.9), Vector2(0.8, 1.8))


func _sleeps_until_near() -> void:
	var w := GateWarden.new(Vector2.ZERO)
	for i in 120:
		_move(w, w.think(DT, w.center() + Vector2(-14.0, 0.0), false))
	_check(w.state == GateWarden.State.DORMANT and not w.engaged, "the Warden sleeps while the hero is far")
	w.think(DT, w.center() + Vector2(-6.0, 0.0), false)
	_check(w.engaged and w.state == GateWarden.State.APPROACH, "it wakes when the hero comes near")
	for i in 60:
		_move(w, w.think(DT, FAR, false))
	_check(w.engaged and w.state != GateWarden.State.DORMANT, "once awake it does not go back to sleep")
	w.free()


func _pattern_cycles() -> void:
	var w := GateWarden.new(Vector2.ZERO)
	var floor_y := w.spawn.y - w.size.y * 0.5
	var hero := Vector2(w.center().x - 2.0, floor_y + 0.9)
	var seen: Array[int] = []
	for n in 4:
		_until(w, hero, GateWarden.State.WINDUP)
		var kind := w.attack
		seen.append(kind)
		var label: String = GateWarden.ATTACK_NAMES[kind]
		_check(w.facing == -1, "%s: faces the hero" % label)
		var windup := 0
		var harmless := true
		while w.state == GateWarden.State.WINDUP:
			harmless = harmless and w.is_telegraphing() and not w.attack_rect().has_area()
			_move(w, w.think(DT, hero, false))
			windup += 1
		_check(harmless, "%s: the windup glows and does no harm" % label)
		_check(absi(windup - roundi(float(w.spec()["windup"]) / DT)) <= 1, "%s: windup lasts ~windup (%d frames)" % [label, windup])
		if kind == GateWarden.Attack.SLAM:
			var leap := 0
			var top := -INF
			while w.state == GateWarden.State.LEAP:
				_check(not w.attack_rect().has_area(), "slam: no shockwave in the air")
				_move(w, w.think(DT, hero, false))
				top = maxf(top, w.center().y)
				leap += 1
			_check(top - w.spawn.y > float(w.spec()["leap_height"]) * 0.8, "slam: the Warden leaps high (%.2f)" % (top - w.spawn.y))
			_check(absf(w.center().x - hero.x) < 0.3, "slam: it lands where the hero stood (%.2f)" % (w.center().x - hero.x))
		_check(w.state == GateWarden.State.ACTIVE and w.attack_rect().intersects(_hero_box(hero)), "%s: the blow reaches a standing hero" % label)
		var start_x := w.center().x
		while w.state == GateWarden.State.ACTIVE:
			_move(w, w.think(DT, hero, false))
		if kind == GateWarden.Attack.LUNGE:
			_check(start_x - w.center().x > 5.0, "lunge: the thrust carries it far forward (%.2f)" % (start_x - w.center().x))
		_check(w.state == GateWarden.State.RECOVER and not w.attack_rect().has_area(), "%s: recovery is harmless" % label)
		var recovery := _until(w, hero, GateWarden.State.APPROACH)
		_check(recovery >= roundi(float(w.spec()["recovery"]) / DT) - 1, "%s: recovery leaves an opening (%d frames)" % [label, recovery])
		# Put the hero back beside it for the next attack.
		hero = Vector2(w.center().x - 2.0, hero.y)
	_check(seen == [GateWarden.Attack.CLEAVE, GateWarden.Attack.LUNGE, GateWarden.Attack.SLAM, GateWarden.Attack.CLEAVE],
		"the pattern runs cleave, lunge, slam and repeats (%s)" % str(seen))
	w.free()


func _slam_spares_the_airborne() -> void:
	var w := GateWarden.new(Vector2.ZERO, {"pattern": ["slam"]})
	var floor_y := w.spawn.y - w.size.y * 0.5
	var hero := Vector2(w.center().x - 4.0, floor_y + 0.9)
	_until(w, hero, GateWarden.State.LEAP)
	_until(w, hero, GateWarden.State.ACTIVE)
	var near_ground := Vector2(w.center().x - 2.5, floor_y + 0.9)
	var jumping := near_ground + Vector2(0.0, 1.5)
	var far := Vector2(w.center().x - 5.5, floor_y + 0.9)
	_check(w.attack_rect().intersects(_hero_box(near_ground)), "the shockwave reaches a hero standing nearby")
	_check(not w.attack_rect().intersects(_hero_box(jumping)), "a hero in the air clears the shockwave")
	_check(not w.attack_rect().intersects(_hero_box(far)), "a hero far enough away is safe")
	w.free()


func _defeat_unlocks_and_stays_down() -> void:
	var w := GateWarden.new(Vector2.ZERO)
	w.think(DT, w.center() + Vector2(-2.0, 0.0), false)
	w.take_strike(Vector2(1.0, 0.0), 1, w.center() - Vector2(1.0, 0.0))
	_check(w.state != GateWarden.State.DORMANT, "a blow wakes it as well")
	w.reset()
	_check(w.state == GateWarden.State.DORMANT and not w.engaged and w.health.points == w.health.max_points,
		"before it falls, a reset puts it back to sleep at full health")
	_check(not Abilities.has(Abilities.WALL_JUMP), "wall jump starts locked")
	w.free()


# --- Scripted runs in the room ---------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.ATTACK, Controls.INTERACT]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _warden(main: Node3D) -> GateWarden:
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if n is GateWarden:
			return n
	return null


func _scene_wakes_and_hits_after_telegraph() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var w := _warden(main)
	_check(w != null, "the Warden is placed from room data")
	if w == null:
		await _end(main)
		return
	hero.position = Vector3(w.position.x - 2.0, 0.95, 0.0)
	var telegraph_at := -1
	var hurt_at := -1
	for i in 240:
		await physics_frame
		if telegraph_at < 0 and w.is_telegraphing():
			telegraph_at = i
		if hero.health.points < hero.health.max_points:
			hurt_at = i
			break
	_check(w.engaged, "the Warden wakes when the hero walks up")
	_check(telegraph_at >= 0 and hurt_at > telegraph_at, "it telegraphs before it hits")
	_check(hurt_at - telegraph_at >= roundi(float(w.data["cleave"]["windup"]) / DT) - 1,
		"the hero has the whole windup to react (%d frames)" % (hurt_at - telegraph_at))
	await _end(main)


func _scene_defeat_pays_and_survives_rest() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var w := _warden(main)
	var loop: ShrineLoop = main.loop
	var before := loop.wallet.carried
	while not w.defeated:
		w.take_strike(Vector2(1.0, 0.0), 1, w.center() - Vector2(1.0, 0.0))
	await physics_frame
	_check(Abilities.has(Abilities.WALL_JUMP), "defeating the Warden unlocks wall cling and wall jump")
	_check(loop.wallet.carried - before == int(ShrineLoop.load_data()["drops"]["gate_warden"]), "the Warden pays its drop")
	loop.rest_at(main.room.shrines[0])
	await physics_frame
	_check(w.defeated and not w.visible, "resting at a shrine does not bring the Warden back")
	hero.take_damage(hero.health.points, hero.position.x + 1.0)
	await physics_frame
	_check(w.defeated, "dying does not bring it back either")
	_check(Abilities.has(Abilities.WALL_JUMP), "the unlock survives death")
	await physics_frame
	_check(hero.motor.wall_jump_enabled, "the hero's motor has wall jump switched on")
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
