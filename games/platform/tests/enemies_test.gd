extends SceneTree
## P6: hollow soldier, carrion bat and shield sentinel behaviour (each telegraphs before it hurts),
## placement from data, and defeat. Decisions are stepped through each type's think() with fixed
## 1/60 s steps; scripted runs in the room check telegraph-then-hit, the shield block and defeat.
## The spike return is covered in combat_test.gd.

const DT := 1.0 / 60.0
const FAR := Vector2(1e6, 1e6)

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_soldier_patrol()
	_soldier_attack()
	_soldier_ignores_far_heights()
	_bat_swoop()
	_bat_leash()
	_sentinel_block()
	_sentinel_turn_and_bash()
	await _scene_placement()
	await _scene_soldier_hits_after_telegraph()
	await _scene_sentinel_blocks_hero()
	await _scene_defeat()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Enemy tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


# --- Decisions -------------------------------------------------------------------------------

func _walk(e: Enemy, vx: float) -> void:
	e.position.x += vx * DT


func _soldier_patrol() -> void:
	var s := HollowSoldier.new(Vector2.ZERO, {"range": 2.0})
	_check(s.state == HollowSoldier.State.PATROL, "soldier starts on patrol")
	var start := s.facing
	var turned := false
	for i in 300:
		var vx := s.think(DT, FAR, false)
		_walk(s, vx)
		if s.facing != start:
			turned = true
			break
	_check(turned and absf(s.position.x) <= 2.1, "soldier turns at the end of its patrol range (x=%.2f)" % s.position.x)
	var w := HollowSoldier.new(Vector2.ZERO)
	var f := w.facing
	w.think(DT, FAR, true)
	_check(w.facing == -f, "soldier turns at a wall or drop")
	s.free()
	w.free()


func _soldier_attack() -> void:
	var s := HollowSoldier.new(Vector2.ZERO)
	var hero := s.center() + Vector2(-4.0, 0.0)
	var frames := 0
	while s.state != HollowSoldier.State.WINDUP and frames < 600:
		_walk(s, s.think(DT, hero, false))
		frames += 1
	_check(s.state == HollowSoldier.State.WINDUP, "soldier closes in and winds up")
	_check(absf(hero.x - s.center().x) <= float(s.data["attack_range"]) + 0.05, "windup starts within attack range")
	_check(s.facing == -1, "soldier faces the hero")
	var windup := 0
	var harmless := true
	while s.state == HollowSoldier.State.WINDUP:
		harmless = harmless and s.is_telegraphing() and not s.attack_rect().has_area()
		s.think(DT, hero, false)
		windup += 1
	_check(harmless, "the windup glows and does no harm")
	_check(absi(windup - roundi(float(s.data["windup"]) / DT)) <= 1, "windup lasts ~windup (%d frames)" % windup)
	var hero_box := Rect2(hero - Vector2(0.4, 0.9), Vector2(0.8, 1.8))
	_check(s.state == HollowSoldier.State.SWING and s.attack_rect().intersects(hero_box), "the swing reaches the hero")
	while s.state == HollowSoldier.State.SWING:
		s.think(DT, hero, false)
	_check(s.state == HollowSoldier.State.RECOVER and not s.attack_rect().has_area(), "recovery is harmless")
	s.free()


func _soldier_ignores_far_heights() -> void:
	var s := HollowSoldier.new(Vector2.ZERO)
	s.think(DT, s.center() + Vector2(-2.0, 4.0), false)
	_check(s.state == HollowSoldier.State.PATROL, "soldier ignores a hero far above it")
	s.free()


func _bat_swoop() -> void:
	var b := CarrionBat.new(Vector2(0.0, 5.0))
	var hero := Vector2(-3.0, 1.0)
	b.position = Vector3(0.0, 5.0, 0.0)
	for i in 5:
		var p := b.think(DT, FAR)
		b.position = Vector3(p.x, p.y, 0.0)
	_check(b.state == CarrionBat.State.HOVER, "bat hovers while the hero is far")
	b.think(DT, hero)
	_check(b.is_telegraphing(), "bat shrieks when the hero comes near")
	var start := b.center()
	var telegraph := 1
	while b.state == CarrionBat.State.TELEGRAPH:
		var p := b.think(DT, hero)
		b.position = Vector3(p.x, p.y, 0.0)
		telegraph += 1
	_check(absi(telegraph - roundi(float(b.data["telegraph"]) / DT)) <= 2, "shriek lasts ~telegraph (%d frames)" % telegraph)
	_check(b.center().distance_to(start) < 0.01, "bat holds still while shrieking")
	var closest := INF
	var lowest := INF
	while b.state == CarrionBat.State.SWOOP:
		var p := b.think(DT, hero)
		b.position = Vector3(p.x, p.y, 0.0)
		closest = minf(closest, p.distance_to(hero))
		lowest = minf(lowest, p.y)
	_check(closest < 0.2, "the swoop passes where the hero stood (%.2f)" % closest)
	_check(lowest > hero.y - 0.2, "the swoop does not dive below the target")
	_check(absf(b.center().x - (2.0 * hero.x - start.x)) < 0.05 and absf(b.center().y - start.y) < 0.05, "the swoop climbs out to the mirrored point")
	_check(b.state == CarrionBat.State.REST, "bat rests after a swoop")
	for i in roundi(float(b.data["rest"]) / DT) + 2:
		b.think(DT, FAR)
	_check(b.state == CarrionBat.State.HOVER, "and then hovers again")
	b.free()


func _bat_leash() -> void:
	var b := CarrionBat.new(Vector2(0.0, 5.0))
	var hero := Vector2(-5.0, 1.0)
	b.think(DT, hero)
	while b.state != CarrionBat.State.REST:
		var p := b.think(DT, hero)
		b.position = Vector3(p.x, p.y, 0.0)
	_check(absf(b.center().x) <= float(b.data["leash"]) + 0.01, "the leash keeps the bat near its spawn (x=%.2f)" % b.center().x)
	b.free()


func _sentinel_block() -> void:
	var s := ShieldSentinel.new(Vector2.ZERO)
	var front := s.center() + Vector2(s.facing * 1.5, 0.0)
	var back := s.center() - Vector2(s.facing * 1.5, 0.0)
	var toward := Vector2(-s.facing, 0.0)
	_check(not s.take_strike(toward, 1, front), "the shield blocks a side strike from the front")
	_check(not s.take_strike(Vector2(0.0, 1.0), 1, front), "the shield blocks an up strike from the front")
	_check(s.hits == 0 and s.health.points == s.health.max_points, "blocked strikes do no damage")
	_check(s.take_strike(Vector2(s.facing, 0.0), 1, back), "a strike from behind lands")
	_check(s.take_strike(Vector2(0.0, -1.0), 1, s.center() + Vector2(s.facing * 0.3, 2.0)), "a down strike from above lands")
	_check(s.hits == 2, "both landed strikes count")
	s.free()


func _sentinel_turn_and_bash() -> void:
	var s := ShieldSentinel.new(Vector2.ZERO)
	var behind := s.center() - Vector2(s.facing * 1.0, 0.0)
	var facing := s.facing
	s.think(DT, behind, false)
	var frames := 0
	while s.facing == facing and frames < 300:
		s.think(DT, behind, false)
		frames += 1
	_check(absi(frames - roundi(float(s.data["turn_delay"]) / DT)) <= 2, "sentinel turns only after turn_delay (%d frames)" % frames)
	while s.state != ShieldSentinel.State.WINDUP and frames < 600:
		s.think(DT, behind, false)
		frames += 1
	_check(s.is_telegraphing() and not s.attack_rect().has_area(), "the shield draws back before the bash")
	while s.state == ShieldSentinel.State.WINDUP:
		s.think(DT, behind, false)
	var vx := s.think(DT, behind, false)
	_check(s.state == ShieldSentinel.State.BASH and s.attack_rect().has_area(), "then it bashes")
	_check(signf(vx) == s.facing and absf(vx) == float(s.data["bash_speed"]), "the bash lunges forward")
	s.free()


# --- Scripted runs in the room ---------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.ATTACK, Controls.AIM_UP, Controls.AIM_DOWN]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _find(main: Node3D, type: Variant) -> Enemy:
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if is_instance_of(n, type):
			return n
	return null


func _scene_placement() -> void:
	var main := _start()
	await physics_frame
	var room: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/test_room.json"))
	for e: Dictionary in room["enemies"]:
		var type: Variant = {"hollow_soldier": HollowSoldier, "carrion_bat": CarrionBat, "shield_sentinel": ShieldSentinel, "gate_warden": GateWarden}[e["type"]]
		var enemy := _find(main, type)
		_check(enemy != null, "%s is placed from data" % e["type"])
		if enemy != null:
			_check(absf(enemy.spawn.x - float(e["x"])) < 0.01, "%s stands at its data x" % e["type"])
	await _end(main)


func _scene_soldier_hits_after_telegraph() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var s: HollowSoldier = _find(main, HollowSoldier)
	hero.position = Vector3(s.position.x - 3.0, 0.95, 0.0)
	var telegraph_at := -1
	var hurt_at := -1
	for i in 300:
		await physics_frame
		if telegraph_at < 0 and s.is_telegraphing():
			telegraph_at = i
		if hero.health.points < hero.health.max_points:
			hurt_at = i
			break
	_check(telegraph_at >= 0 and hurt_at > telegraph_at, "the soldier telegraphs before it hits")
	var windup := roundi(float(s.data["windup"]) / DT)
	_check(hurt_at - telegraph_at >= windup - 1, "the hero has the whole windup to react (%d frames)" % (hurt_at - telegraph_at))
	_check(hero.velocity.x < 0.0, "the blow knocks the hero away")
	await _end(main)


func _scene_sentinel_blocks_hero() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var s: ShieldSentinel = _find(main, ShieldSentinel)
	hero.position = Vector3(s.position.x + s.facing * 1.6, s.position.y - s.size.y * 0.5 + 0.95, 0.0)
	for i in 3:
		await physics_frame
	hero.facing = -s.facing
	var x := hero.position.x
	Input.action_press(Controls.ATTACK)
	await physics_frame
	Input.action_release(Controls.ATTACK)
	for i in 12:
		await physics_frame
	_check(s.hits == 0, "the sentinel's shield blocks the hero's strike")
	_check((hero.position.x - x) * s.facing > 0.2, "a blocked strike pushes the hero back (%.2f)" % (hero.position.x - x))
	await _end(main)


func _scene_defeat() -> void:
	var main := _start()
	await physics_frame
	var s: HollowSoldier = _find(main, HollowSoldier)
	for i in s.health.max_points:
		s.take_strike(Vector2(1.0, 0.0), 1, s.center() - Vector2(1.0, 0.0))
	_check(s.defeated and not s.visible, "enough strikes defeat the soldier")
	_check(not s.is_in_group(Combat.TARGETS) and not s.is_in_group(Combat.HAZARDS), "a defeated enemy neither takes hits nor hurts")
	s.reset()
	_check(not s.defeated and s.health.points == s.health.max_points and s.is_in_group(Combat.HAZARDS), "reset brings it back at full health")
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
