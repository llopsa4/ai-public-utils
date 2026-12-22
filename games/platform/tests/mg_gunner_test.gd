extends SceneTree
## P45: the MG 42 gunner. His fixed three-attack cycle (each telegraphed, each with a harmless
## recovery), and for each attack in the real room: a hero who stands still is hurt, and the answer
## DESIGN §12 names (jump, dodge through, be in the air) costs nothing. Then waking, reset, and his
## defeat: the climbing unlock, his fire gone, his drop paid, and all of it kept by the save.
## Saves go to user://test_saves, never to the player's real slots.

const DT := 1.0 / 60.0
const FAR := Vector2(1e6, 1e6)
const DIR := "user://test_saves"
const ACTIONS: Array[String] = [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE]
## Where he stands in the test room's yard (open floor, x 15 to 37).
const POST := 28.0

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Abilities.clear()
	_sleeps_until_near()
	_pattern_cycles()
	_charge_stops_at_wall()
	_bundle_mark_follows_then_locks()
	await _scene_burst()
	await _scene_charge()
	await _scene_bundle()
	await _scene_shot_wakes_and_reset_clears()
	await _scene_defeat_saved()
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("MG gunner tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)


# --- Decisions -------------------------------------------------------------------------------

func _step(g: MgGunner, hero: Vector2, blocked := false) -> void:
	g.position.x += g.think(DT, hero, blocked) * DT


func _until(g: MgGunner, hero: Vector2, target: MgGunner.State, limit := 900) -> int:
	var frames := 0
	while g.state != target and frames < limit:
		_step(g, hero)
		frames += 1
	return frames


func _sleeps_until_near() -> void:
	var g := MgGunner.new(Vector2.ZERO)
	for i in 120:
		_step(g, g.center() + Vector2(-14.0, 0.0))
	_check(g.state == MgGunner.State.DORMANT and not g.fighting(), "he sleeps while the hero is far")
	_step(g, g.center() + Vector2(-8.0, 0.0))
	_check(g.fighting() and g.state == MgGunner.State.APPROACH, "he wakes when the hero comes near")
	for i in 60:
		_step(g, FAR)
	_check(g.fighting() and g.state != MgGunner.State.DORMANT, "once awake he does not go back to sleep")
	_check(float(g.data["burst"]["range"]) >= float(Gun.load_data()["side_range"]), "he answers from as far as the hero can shoot him")
	g.free()


func _pattern_cycles() -> void:
	var g := MgGunner.new(Vector2.ZERO)
	var seen: Array[int] = []
	for n in 4:
		var hero := g.center() + Vector2(-6.0, 0.0)
		_until(g, hero, MgGunner.State.WINDUP)
		seen.append(g.attack)
		var label: String = MgGunner.ATTACK_NAMES[g.attack]
		_check(g.facing == -1, "%s: faces the hero" % label)
		var windup := 0
		var harmless := true
		while g.state == MgGunner.State.WINDUP:
			harmless = harmless and g.is_telegraphing() and not g.attack_rect().has_area() and not g.shot_due and not g.throw_due
			_step(g, hero)
			windup += 1
		_check(harmless, "%s: the windup glows and does no harm" % label)
		_check(absi(windup - roundi(float(g.spec()["windup"]) / DT)) <= 1, "%s: windup lasts ~windup (%d frames)" % [label, windup])
		var rounds := 0
		var throws := 1 if g.throw_due else 0
		var from_x := g.center().x
		while g.state == MgGunner.State.ACTIVE:
			_step(g, hero)
			rounds += 1 if g.shot_due else 0
			throws += 1 if g.throw_due else 0
		_check(rounds == (int(g.spec()["rounds"]) if g.attack == MgGunner.Attack.BURST else 0), "%s: fires its rounds (%d)" % [label, rounds])
		_check(throws == (1 if g.attack == MgGunner.Attack.BUNDLE else 0), "%s: throws one bundle or none (%d)" % [label, throws])
		if g.attack == MgGunner.Attack.CHARGE:
			_check(from_x - g.center().x > 8.0, "the charge carries him far (%.2f)" % (from_x - g.center().x))
		else:
			_check(is_equal_approx(from_x, g.center().x), "%s: he stands still" % label)
		_check(g.state == MgGunner.State.RECOVER and not g.attack_rect().has_area(), "%s: recovery is harmless" % label)
		var recovery := _until(g, hero, MgGunner.State.APPROACH)
		_check(recovery >= roundi(float(g.spec()["recovery"]) / DT) - 1, "%s: recovery leaves an opening (%d frames)" % [label, recovery])
	_check(seen == [MgGunner.Attack.BURST, MgGunner.Attack.CHARGE, MgGunner.Attack.BUNDLE, MgGunner.Attack.BURST],
		"the pattern runs burst, charge, bundle and repeats (%s)" % str(seen))
	g.free()


func _charge_stops_at_wall() -> void:
	var g := MgGunner.new(Vector2.ZERO, {"pattern": ["charge"]})
	var hero := g.center() + Vector2(-6.0, 0.0)
	_until(g, hero, MgGunner.State.ACTIVE)
	_check(g.attack_rect().has_area(), "the charge hurts while it runs")
	_step(g, hero, true)
	_check(g.state == MgGunner.State.RECOVER, "a wall ends the charge early")
	g.free()


func _bundle_mark_follows_then_locks() -> void:
	var g := MgGunner.new(Vector2.ZERO, {"pattern": ["bundle"]})
	var hero := g.center() + Vector2(-6.0, 0.0)
	_until(g, hero, MgGunner.State.WINDUP)
	hero.x += 2.0
	_step(g, hero)
	_check(is_equal_approx(g.target.x, hero.x), "the landing spot follows the hero")
	while not g.is_locked():
		_step(g, hero)
	var locked := g.target
	hero.x -= 3.0
	_until(g, hero, MgGunner.State.ACTIVE)
	_check(g.throw_due and g.target == locked, "then it locks before the throw")
	g.free()


# --- In the room -------------------------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	for e: Enemy in main.room.enemies:
		e.set_down()
	return main


func _end(main: Node3D) -> void:
	_release()
	main.queue_free()
	await process_frame


func _release() -> void:
	for a in ACTIONS:
		Input.action_release(a)


## The gunner at his post, knowing only the attacks in `pattern`, the hero `distance` metres left.
func _post(main: Node3D, pattern: Array, distance: float) -> MgGunner:
	var g := EnemySpawner.create({"type": "mg_gunner", "x": POST, "y": 0.0, "pattern": pattern}) as MgGunner
	main.room.add_child(g)
	main.hero.position = Vector3(POST - distance, 0.95, 0.0)
	return g


func _rounds() -> Array:
	return get_nodes_in_group(Combat.HAZARDS).filter(func(n: Node) -> bool: return n is EnemyShot)


func _bundle() -> Grenade:
	for n in get_nodes_in_group(Combat.TARGETS) + get_nodes_in_group(Combat.HAZARDS):
		if n is Grenade:
			return n
	return null


## Runs one attack from the windup to the end of the recovery. `react` is called every frame and does
## the hero's part. Returns {"lost": half points, "line"/"mark": was it shown in the windup}.
func _fight(main: Node3D, g: MgGunner, react := Callable()) -> Dictionary:
	var hero: Player = main.hero
	var out := {"lost": 0, "line": false, "mark": false, "telegraph": 0, "hurt_in_windup": false}
	for i in 600:
		await physics_frame
		if g.is_telegraphing():
			out["telegraph"] += 1
			out["line"] = out["line"] or g._line.visible
			out["mark"] = out["mark"] or g._mark.visible
			out["hurt_in_windup"] = out["hurt_in_windup"] or hero.health.points < hero.health.max_points
		if react.is_valid():
			react.call()
		if out["telegraph"] > 0 and g.state == MgGunner.State.APPROACH:
			break
	out["lost"] = hero.health.max_points - hero.health.points
	_release()
	return out


func _scene_burst() -> void:
	var main := await _start()
	var g := _post(main, ["burst"], 7.0)
	var stood := await _fight(main, g)
	_check(stood["line"] and not stood["mark"] and not stood["hurt_in_windup"], "the burst's line shows first")
	_check(stood["telegraph"] >= roundi(float(g.data["burst"]["windup"]) / DT) - 1, "for the whole windup (%d frames)" % stood["telegraph"])
	_check(stood["lost"] == Difficulty.hero_damage(1), "a hero who stands still takes one round of the burst (%d)" % stood["lost"])
	g.free()
	await _end(main)

	for distance: float in [3.0, 7.0, 9.5]:
		main = await _start()
		g = _post(main, ["burst"], distance)
		var hero: Player = main.hero
		var jump := func() -> void:
			for r: EnemyShot in _rounds():
				if absf(r.position.x - hero.position.x) < 2.4:
					Input.action_press(Controls.JUMP)
		var jumped := await _fight(main, g, jump)
		_check(jumped["lost"] == 0, "a jump clears the whole burst from %.1f m (lost %d)" % [distance, jumped["lost"]])
		g.free()
		await _end(main)


func _scene_charge() -> void:
	var main := await _start()
	var g := _post(main, ["charge"], 6.0)
	var stood := await _fight(main, g)
	_check(not stood["hurt_in_windup"] and not stood["line"] and not stood["mark"], "the charge's windup shows no line or mark: he glows and draws back")
	_check(stood["lost"] == Difficulty.hero_damage(2), "the charge hits a hero who stands still for two points (%d)" % stood["lost"])
	g.free()
	await _end(main)

	main = await _start()
	g = _post(main, ["charge"], 6.0)
	var hero: Player = main.hero
	var jump := func() -> void:
		if g.state == MgGunner.State.ACTIVE and g.position.x - hero.position.x < 4.0:
			Input.action_press(Controls.JUMP)
	var jumped := await _fight(main, g, jump)
	_check(jumped["lost"] == 0 and g.position.x < hero.position.x, "a jump clears the charge (lost %d)" % jumped["lost"])
	g.free()
	await _end(main)

	main = await _start()
	g = _post(main, ["charge"], 6.0)
	hero = main.hero
	var dodge := func() -> void:
		if g.state == MgGunner.State.ACTIVE and g.position.x - hero.position.x < 2.8 and g.position.x > hero.position.x:
			Input.action_press(Controls.MOVE_RIGHT)
			Input.action_press(Controls.DODGE)
	var dodged := await _fight(main, g, dodge)
	_check(dodged["lost"] == 0 and g.position.x < hero.position.x, "a dodge passes through the charge (lost %d)" % dodged["lost"])
	g.free()
	await _end(main)


func _scene_bundle() -> void:
	var main := await _start()
	var g := _post(main, ["bundle"], 7.0)
	var stood := await _fight(main, g)
	_check(stood["mark"] and not stood["line"] and not stood["hurt_in_windup"], "the bundle's landing mark shows first")
	_check(stood["lost"] == Difficulty.hero_damage(2), "its blast hurts a hero left standing for two points (%d)" % stood["lost"])
	_check(_bundle() == null, "the blast is over before he moves again")
	g.free()
	await _end(main)

	# Running does not save the hero: the blast is wider than the run. Being in the air does.
	main = await _start()
	g = _post(main, ["bundle"], 5.0)
	# From the right end of the yard, so that the run ends short of the room's spikes.
	g.position.x += 7.0
	main.hero.position.x += 7.0
	var run := func() -> void:
		if g.is_locked() or g.state == MgGunner.State.ACTIVE or _bundle() != null:
			Input.action_press(Controls.MOVE_LEFT)
	var ran := await _fight(main, g, run)
	_check(ran["lost"] == Difficulty.hero_damage(2), "running away from the mark is not enough (%d)" % ran["lost"])
	g.free()
	await _end(main)

	main = await _start()
	g = _post(main, ["bundle"], 7.0)
	var hero: Player = main.hero
	var jump := func() -> void:
		var b := _bundle()
		if b != null and b.state == Grenade.State.FUSE and b._left < 0.12:
			Input.action_press(Controls.JUMP)
	var jumped := await _fight(main, g, jump)
	_check(jumped["lost"] == 0, "a hero in the air when it goes off is unhurt (lost %d)" % jumped["lost"])
	g.free()
	await _end(main)

	main = await _start()
	g = _post(main, ["bundle"], 7.0)
	hero = main.hero
	for i in 300:
		await physics_frame
		if _bundle() != null:
			break
	var bundle := _bundle()
	_check(bundle != null and bundle.take_strike(Vector2.RIGHT, 1, hero.center()), "the bundle can be shot in flight")
	for i in 120:
		await physics_frame
	_check(hero.health.points == hero.health.max_points, "and then it hurts nobody")
	g.free()
	await _end(main)


func _scene_shot_wakes_and_reset_clears() -> void:
	var main := await _start()
	var g := _post(main, ["burst", "bundle"], 13.0)
	for i in 30:
		await physics_frame
	_check(not g.fighting(), "a hero 13 m away does not wake him")
	g.take_strike(Vector2(1.0, 0.0), 1, g.center() - Vector2(1.0, 0.0))
	_check(g.fighting(), "a round does")
	main.hero.position.x = POST - 8.0
	for i in 200:
		await physics_frame
		if not _rounds().is_empty():
			break
	_check(not _rounds().is_empty(), "his rounds are in the air before the reset")
	g.reset()
	_check(_rounds().is_empty() and not g.fighting() and not g._line.visible and g.health.points == g.health.max_points,
		"the hero dying puts him back to sleep at full health, and his rounds are gone")
	g.free()
	await _end(main)


## A keeper on slot 1 with the gunner among the room's enemies, as a level that places him would have.
func _keep(main: Node3D, g: MgGunner) -> SaveKeeper:
	main.room.enemies.append(g)
	g.slain.connect(main.loop._on_slain)
	var keeper := SaveKeeper.new()
	main.add_child(keeper)
	keeper.setup(1, main.loop, main.room)
	return keeper


func _scene_defeat_saved() -> void:
	SaveSlots.directory = DIR
	SaveSlots.delete(1)
	Abilities.clear()
	var main := await _start()
	var g := _post(main, ["bundle"], 7.0)
	_keep(main, g)
	for i in 300:
		await physics_frame
		if _bundle() != null:
			break
	_check(_bundle() != null, "a bundle is in the air when he falls")
	_check(not Abilities.has(Abilities.WALL_JUMP), "climbing starts locked")
	var before: int = main.loop.wallet.carried
	while not g.defeated:
		g.take_strike(Vector2(1.0, 0.0), 1, g.center() - Vector2(1.0, 0.0))
	_check(_bundle() == null and not g.fighting(), "his bundle goes with him")
	_check(Abilities.has(Abilities.WALL_JUMP), "his defeat grants the climbing unlock")
	_check(main.loop.wallet.carried - before == int(ShrineLoop.load_data()["drops"]["mg_gunner"]), "he pays his drop")
	await process_frame
	await process_frame
	var save := SaveSlots.load_slot(1)
	_check(save != null and save.bosses.has("mg_gunner") and save.abilities.has(Abilities.WALL_JUMP), "the slot holds his defeat and the unlock")
	g.reset()
	_check(g.defeated and not g.visible, "a rest or a death does not bring him back")
	await _end(main)

	Abilities.clear()
	main = await _start()
	g = _post(main, ["bundle"], 7.0)
	_keep(main, g)
	_check(g.defeated and not g.visible and Abilities.has(Abilities.WALL_JUMP), "after reloading he stays down and the unlock is back")
	await _end(main)
	SaveSlots.delete(1)
	DirAccess.remove_absolute(DIR)
	SaveSlots.directory = "user://saves"
