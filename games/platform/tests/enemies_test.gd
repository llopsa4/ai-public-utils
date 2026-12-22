extends SceneTree
## P6, P43, P44: hollow soldier, rifleman, carrion bat and shield sentinel behaviour (each telegraphs
## before it hurts), the rifleman's travelling round (dodge, wall, reset), the shield soldier's shield
## (rounds from the front stopped, behind and above not), the grenadier's marked, shootable grenade
## (arc, blast, dodge, reset), barbed wire and mines,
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
	_rifleman_aims_then_fires()
	_rifleman_pitch_and_cover()
	_rifleman_bayonet()
	_bat_swoop()
	_bat_leash()
	_sentinel_block()
	_sentinel_turn_and_bash()
	_shield_soldier_shield()
	_shield_soldier_bash()
	_grenadier_telegraphs_then_throws()
	_grenadier_range_and_recovery()
	_grenade_hit_by_gun()
	await _scene_placement()
	await _scene_grenade_arc_and_blast()
	await _scene_grenade_dodged()
	await _scene_grenade_shot_in_flight()
	await _scene_grenadier_reset()
	await _scene_wire_returns_to_safe()
	await _scene_mine()
	await _scene_soldier_hits_after_telegraph()
	await _scene_rifleman_shot_hurts()
	await _scene_shot_dodged_through()
	await _scene_shot_stops_at_wall()
	await _scene_rifleman_reset()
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


func _rifleman_aims_then_fires() -> void:
	var r := Rifleman.new(Vector2.ZERO)
	var hero := r.center() + Vector2(-14.0, 0.0)
	r.think(DT, hero, false)
	_check(r.state == Rifleman.State.PATROL, "rifleman ignores a hero out of range")
	hero.x = r.center().x - 10.0
	var frames := 0
	while r.state != Rifleman.State.AIM and frames < 600:
		_walk(r, r.think(DT, hero, false))
		frames += 1
	_check(r.state == Rifleman.State.AIM and absf(hero.x - r.center().x) <= float(r.data["fire_range"]) + 0.05, "rifleman walks into range and aims")
	_check(r.facing == -1 and r.is_telegraphing(), "he faces the hero and the aim is telegraphed")
	# The aim follows the hero, then locks for the last moment.
	hero.y += 2.0
	r.think(DT, hero, false)
	_check(r.aim_dir.is_equal_approx((hero - r.aim_origin()).normalized()), "the aim follows the hero")
	var aim := 2
	while not r.is_locked():
		r.think(DT, hero, false)
		aim += 1
	var locked := r.aim_dir
	hero.y -= 2.0
	var early := false
	while r.state == Rifleman.State.AIM:
		early = early or r.shot_due
		r.think(DT, hero, false)
		aim += 1
	_check(r.aim_dir == locked, "a locked aim no longer follows the hero")
	_check(not early and r.shot_due, "the round leaves only when the aim ends")
	_check(absi(aim - roundi(float(r.data["aim"]) / DT)) <= 2, "the aim lasts ~aim (%d frames)" % aim)
	r.think(DT, hero, false)
	_check(not r.shot_due and r.state == Rifleman.State.BOLT and not r.is_telegraphing(), "one round, then he works the bolt")
	var bolt := 1
	while r.state == Rifleman.State.BOLT:
		r.think(DT, hero, false)
		bolt += 1
	_check(absi(bolt - roundi(float(r.data["bolt"]) / DT)) <= 2, "the opening lasts ~bolt (%d frames)" % bolt)
	r.free()


func _rifleman_pitch_and_cover() -> void:
	var r := Rifleman.new(Vector2.ZERO)
	r.think(DT, r.center() + Vector2(-2.0, 2.9), false)
	r.think(DT, r.center() + Vector2(-2.0, 2.9), false)
	_check(r.state == Rifleman.State.AIM and absf(rad_to_deg(asin(r.aim_dir.y)) - float(r.data["max_pitch"])) < 0.1, "the aim is never steeper than max_pitch")
	r.free()
	var c := Rifleman.new(Vector2.ZERO)
	var hero := c.center() + Vector2(-6.0, 0.0)
	c.think(DT, hero, false, false)
	var vx := c.think(DT, hero, false, false)
	_check(c.state == Rifleman.State.ENGAGE and vx < 0.0, "a wall in the way makes him walk closer instead of aiming")
	_check(c.think(DT, hero, true, false) == 0.0, "he stops at a wall or drop")
	c.free()


func _rifleman_bayonet() -> void:
	var r := Rifleman.new(Vector2.ZERO)
	var hero := r.center() + Vector2(1.5, 0.0)
	r.think(DT, hero, false)
	r.think(DT, hero, false)
	_check(r.state == Rifleman.State.STAB_WINDUP and r.facing == 1, "up close he draws back the bayonet")
	var windup := 0
	var harmless := true
	while r.state == Rifleman.State.STAB_WINDUP:
		harmless = harmless and r.is_telegraphing() and not r.attack_rect().has_area()
		r.think(DT, hero, false)
		windup += 1
	_check(harmless and absi(windup - roundi(float(r.data["stab_windup"]) / DT)) <= 1, "the stab is telegraphed for ~stab_windup (%d frames)" % windup)
	var hero_box := Rect2(hero - Vector2(0.4, 0.9), Vector2(0.8, 1.8))
	_check(r.state == Rifleman.State.STAB and r.attack_rect().intersects(hero_box), "the stab reaches the hero")
	while r.state == Rifleman.State.STAB:
		r.think(DT, hero, false)
	_check(r.state == Rifleman.State.STAB_RECOVER and not r.attack_rect().has_area(), "the stab's recovery is harmless")
	r.free()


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


func _shield_soldier_shield() -> void:
	var s := ShieldSoldier.new(Vector2.ZERO)
	_check(s.kind == "shield_soldier" and s is ShieldSentinel and s.data["model"] == "shield_sentinel", "the shield soldier is the sentinel's behaviour on its own numbers")
	_check(s.base_health == 4 and float(s.data["turn_delay"]) != 0.8, "with numbers of its own")
	var gun := Gun.new()
	# The hero stands in front of him, on the side he faces, and shoots back at him.
	var front := s.center() + Vector2(s.facing * 4.0, 0.0)
	gun.facing = -s.facing
	var shot := Combat.shoot(gun, front - Vector2(0.0, gun.side_offset_y), [s])
	_check(shot["blocked"] == 1 and shot["hits"] == 0 and s.hits == 0, "a round from the front is stopped by the shield")
	_check(shot["blocked_points"].size() == 1, "and sparks mark where")
	gun.dir = Melee.Dir.UP
	var up := Combat.shoot(gun, s.center() + Vector2(s.facing * 0.3, -3.0), [s])
	_check(up["hits"] == 0 and up["blocked"] == 1 and s.hits == 0, "so is a round from in front and below")
	gun.dir = Melee.Dir.SIDE
	var behind := s.center() - Vector2(s.facing * 4.0, 0.0)
	gun.facing = s.facing
	var back := Combat.shoot(gun, behind - Vector2(0.0, gun.side_offset_y), [s])
	_check(back["hits"] == 1 and s.hits == 1, "a round from behind lands")
	gun.dir = Melee.Dir.DOWN
	var above := Combat.shoot(gun, s.center() + Vector2(s.facing * 0.3, 2.5), [s])
	_check(above["hits"] == 1 and s.hits == 2, "and so does a round from above")
	s.free()


func _shield_soldier_bash() -> void:
	var s := ShieldSoldier.new(Vector2.ZERO)
	var hero := s.center() + Vector2(s.facing * 1.5, 0.0)
	s.think(DT, hero, false)
	s.think(DT, hero, false)
	_check(s.state == ShieldSentinel.State.WINDUP and s.is_telegraphing() and not s.attack_rect().has_area(), "he draws the shield back before he bashes")
	var frames := 0
	while s.state == ShieldSentinel.State.WINDUP and frames < 300:
		s.think(DT, hero, false)
		frames += 1
	_check(absi(frames - roundi(Difficulty.windup(s.data["windup"]) / DT)) <= 2, "the pull-back lasts the windup (%d frames)" % frames)
	_check(s.state == ShieldSentinel.State.BASH and s.attack_rect().has_area(), "then the bash comes")
	s.free()


func _grenadier_telegraphs_then_throws() -> void:
	var g := Grenadier.new(Vector2.ZERO)
	var hero := Vector2(-6.0, -3.0)
	g.think(DT, FAR)
	_check(g.state == Grenadier.State.IDLE and not g.is_telegraphing(), "a grenadier ignores a hero out of range")
	var ground := Vector2(-6.0, -4.0)
	g.think(DT, hero, ground)
	_check(g.state == Grenadier.State.WINDUP and g.is_telegraphing() and not g.throw_due, "he draws back when the hero is in range")
	_check(g.target == ground and g.facing == -1, "the landing mark is on the floor under the hero")
	var frames := 1
	while not g.is_locked() and frames < 300:
		ground.x -= 0.02
		g.think(DT, hero, ground)
		frames += 1
	_check(absf(g.target.x - ground.x) < 0.05, "the mark follows the hero until the lock")
	var locked_at := g.target
	var threw := -1
	while g.state == Grenadier.State.WINDUP and frames < 600:
		ground.x -= 0.5
		g.think(DT, hero, ground)
		frames += 1
		if g.throw_due:
			threw = frames
	_check(g.target == locked_at, "once locked the mark stays where it is")
	_check(threw > 0 and absi(frames - roundi(Difficulty.windup(g.data["windup"]) / DT)) <= 2, "the throw comes after the whole windup (%d frames)" % frames)
	_check(g.state == Grenadier.State.THROW and not g.is_telegraphing(), "and the telegraph is over once he throws")
	g.free()


func _grenadier_range_and_recovery() -> void:
	var g := Grenadier.new(Vector2.ZERO)
	var reach := float(g.data["throw_range"])
	g.think(DT, Vector2(-9.0, 0.0), Vector2(-30.0, -4.0))
	_check(g.state == Grenadier.State.WINDUP and absf(g.target.x - (g.center().x - reach)) < 0.01, "he never throws further than his throwing range")
	var throws := 0
	var seen_recover := false
	var open := 0.0
	for i in 900:
		g.think(DT, Vector2(-5.0, 0.0), Vector2(-5.0, -1.0))
		if g.throw_due:
			throws += 1
		if g.state == Grenadier.State.RECOVER:
			seen_recover = true
			open += DT
	_check(seen_recover and open >= float(g.data["recovery"]) - 0.1, "after a throw he is open for his recovery (%.2f s)" % open)
	var cycle := Difficulty.windup(g.data["windup"]) + float(g.data["throw"]) + float(g.data["recovery"])
	_check(throws >= 2 and throws <= int(15.0 / cycle) + 1, "and throws again only when it is over (%d throws in 15 s)" % throws)
	var hit := Grenadier.new(Vector2.ZERO)
	hit.take_strike(Vector2(1.0, 0.0), 1, hit.center() - Vector2(1.0, 0.0))
	_check(hit.hits == 1 and hit.health.points == hit.health.max_points - 1, "a grenadier takes a round like any soldier")
	_check(hit.base_health == 2, "and has little health: a shot up at him ends it")
	hit.free()
	g.free()


func _grenade_hit_by_gun() -> void:
	var grenade := Grenade.new(Vector2(0.0, 3.0), Vector2(6.0, 0.0), Grenadier.load_type("grenadier"))
	var gun := Gun.new()
	gun.facing = -1
	var shot := Combat.shoot(gun, Vector2(5.0, 3.0) - Vector2(0.0, gun.side_offset_y), [grenade])
	_check(shot["hits"] == 1 and grenade.hits == 1 and grenade.spent, "a round that meets the grenade sets it off harmlessly")
	_check(not grenade.hazard_rect().has_area() and not grenade.is_in_group(Combat.HAZARDS), "and it never becomes a blast")
	grenade.free()


# --- Scripted runs in the room ---------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP, Controls.DODGE, Controls.MELEE, Controls.AIM_UP, Controls.AIM_DOWN]:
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


## A rifleman placed through the spawner, with the hero `distance` metres to his left on the floor of
## the Warden's yard (open ground, x 15 to 37); every other enemy is out of the way.
func _face_off(main: Node3D, distance: float) -> Rifleman:
	for e: Enemy in main.room.enemies:
		e.set_down()
	var r := EnemySpawner.create({"type": "rifleman", "x": 28.0, "y": 0.0}) as Rifleman
	main.room.add_child(r)
	main.hero.position = Vector3(28.0 - distance, 0.95, 0.0)
	return r


func _shots(main: Node3D) -> Array:
	return main.get_tree().get_nodes_in_group(Combat.HAZARDS).filter(func(n: Node) -> bool: return n is EnemyShot)


func _until_shot(main: Node3D) -> EnemyShot:
	for i in 180:
		await physics_frame
		var shots := _shots(main)
		if not shots.is_empty():
			return shots[0]
	return null


func _scene_rifleman_shot_hurts() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var r := _face_off(main, 7.0)
	var line_seen := false
	var aim := 0
	for i in 180:
		await physics_frame
		if r.is_telegraphing():
			aim += 1
			line_seen = line_seen or r._line.visible
		if not _shots(main).is_empty():
			break
	_check(line_seen and aim >= roundi(float(r.data["aim"]) / DT) - 1, "the aim line shows for the whole aim (%d frames)" % aim)
	var shots := _shots(main)
	_check(shots.size() == 1 and not r._line.visible, "then one round flies and the line is gone")
	_check(hero.health.points == hero.health.max_points, "the round does not hurt at once: it travels")
	var flight := 0
	while hero.health.points == hero.health.max_points and flight < 60:
		await physics_frame
		flight += 1
	_check(hero.health.points == hero.health.max_points - Difficulty.hero_damage(1), "it hurts a hero who stands still")
	_check(flight >= 12, "after a flight that can be read (%d frames)" % flight)
	_check(hero.velocity.x < 0.0, "and knocks the hero away from the rifleman")
	_check(_shots(main).is_empty(), "a round that lands is used up")
	r.free()
	await _end(main)


func _scene_shot_dodged_through() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var r := _face_off(main, 7.0)
	var shot := await _until_shot(main)
	_check(shot != null, "the rifleman fires at a hero in the open")
	if shot != null:
		while is_instance_valid(shot) and shot.position.x - hero.position.x > 2.0:
			await physics_frame
		Input.action_press(Controls.MOVE_RIGHT)
		Input.action_press(Controls.DODGE)
		for i in 8:
			await physics_frame
		_check(is_instance_valid(shot) and not shot.spent and shot.position.x < hero.position.x, "a dodge passes through the round, which flies on")
		_check(hero.health.points == hero.health.max_points, "and costs no health")
	r.free()
	await _end(main)


func _scene_shot_stops_at_wall() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var r := _face_off(main, 7.0)
	var shot := await _until_shot(main)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 4.0, 2.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(24.0, 2.0, 0.0)
	main.add_child(wall)
	var furthest := INF
	for i in 60:
		await physics_frame
		if is_instance_valid(shot):
			furthest = minf(furthest, shot.position.x)
	_check(not is_instance_valid(shot) and furthest >= 24.2, "a wall stops the round (x=%.2f)" % furthest)
	_check(hero.health.points == hero.health.max_points, "cover keeps the hero unhurt")
	# Behind the same wall he has no line of fire: he walks up to it and does not aim.
	var aimed := false
	while r.state == Rifleman.State.BOLT:
		await physics_frame
	for i in 90:
		await physics_frame
		aimed = aimed or r.state == Rifleman.State.AIM
	_check(not aimed and _shots(main).is_empty(), "he does not aim through a wall")
	r.free()
	await _end(main)


func _scene_rifleman_reset() -> void:
	var main := _start()
	await physics_frame
	var r := _face_off(main, 7.0)
	var shot := await _until_shot(main)
	_check(shot != null, "a round is in the air before the reset")
	r.reset()
	_check(_shots(main).is_empty() and r.state == Rifleman.State.PATROL, "a reset clears his rounds and his aim")
	shot = await _until_shot(main)
	r.take_strike(Vector2(1.0, 0.0), 99, r.center() - Vector2(1.0, 0.0))
	await physics_frame
	_check(r.defeated and is_instance_valid(shot) and not shot.spent, "a round already fired outlives him")
	r.free()
	await _end(main)


## A grenadier on the floor of the Warden's yard at x 28, the hero `distance` metres to his left and
## standing still; every other enemy is out of the way.
func _grenade_duel(main: Node3D, distance: float) -> Grenadier:
	for e: Enemy in main.room.enemies:
		e.set_down()
	var g := EnemySpawner.create({"type": "grenadier", "x": 28.0, "y": 0.0}) as Grenadier
	main.room.add_child(g)
	main.hero.position = Vector3(28.0 - distance, 0.95, 0.0)
	return g


func _grenades(main: Node3D) -> Array:
	return main.get_tree().get_nodes_in_group(Combat.TARGETS).filter(func(n: Node) -> bool: return n is Grenade)


## Runs until a grenade is in the world (null if none comes), noting whether the mark showed.
func _until_grenade(main: Node3D, g: Grenadier, seen: Dictionary = {}) -> Grenade:
	for i in 240:
		await physics_frame
		if g.is_telegraphing():
			seen["telegraph"] = seen.get("telegraph", 0) + 1
			seen["mark"] = seen.get("mark", false) or g._mark.visible
		var found := _grenades(main)
		if not found.is_empty():
			return found[0]
	return null


func _scene_grenade_arc_and_blast() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var g := _grenade_duel(main, 6.0)
	var seen := {}
	var grenade := await _until_grenade(main, g, seen)
	_check(grenade != null, "a grenadier in range throws")
	if grenade == null:
		await _end(main)
		return
	_check(seen.get("mark", false) and seen["telegraph"] >= roundi(Difficulty.windup(g.data["windup"]) / DT) - 2, "the landing mark shows through the windup (%d frames)" % seen.get("telegraph", 0))
	_check(absf(grenade.landing.x - hero.position.x) < 0.1 and absf(grenade.landing.y) < 0.2, "the grenade is bound for the floor under the hero (%s)" % grenade.landing)
	_check(grenade.is_in_group(Combat.TARGETS) and not grenade.is_in_group(Combat.HAZARDS), "it can be hit in the air, and cannot hurt yet")
	var from_y := grenade.center().y
	var apex := from_y
	var flight := 0
	while grenade.state == Grenade.State.FLIGHT and flight < 200:
		await physics_frame
		flight += 1
		apex = maxf(apex, grenade.center().y)
	_check(apex > from_y + 1.0, "it flies in an arc (apex %.2f above %.2f)" % [apex, from_y])
	_check(absi(flight - roundi(float(g.data["flight"]) / DT)) <= 4, "in the time it should take (%d frames)" % flight)
	_check(grenade.center().distance_to(grenade.landing + Vector2(0.0, 0.16)) < 0.4, "and comes down on the marked spot")
	_check(hero.health.points == hero.health.max_points and not grenade.is_in_group(Combat.HAZARDS), "it lies on the floor with its fuse burning, harmless")
	var fuse := 0
	while not grenade.is_blasting() and fuse < 120:
		await physics_frame
		fuse += 1
	_check(absi(fuse - roundi(float(g.data["fuse"]) / DT)) <= 4, "the fuse gives the hero time to leave (%d frames)" % fuse)
	var width := float(g.data["blast_width"])
	_check(grenade.hazard_rect().size.is_equal_approx(Vector2(width, float(g.data["blast_height"]))) and grenade.is_in_group(Combat.HAZARDS), "then the blast fills the marked box")
	var hurt := false
	for i in 20:
		await physics_frame
		hurt = hurt or hero.health.points < hero.health.max_points
	_check(hurt and hero.health.points == hero.health.max_points - Difficulty.hero_damage(int(g.data["blast_damage"])), "a hero who stayed is hurt by the blast")
	for i in 30:
		await physics_frame
	_check(not is_instance_valid(grenade) or grenade.spent, "and the blast ends")
	g.free()
	await _end(main)


func _scene_grenade_dodged() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var g := _grenade_duel(main, 6.0)
	var grenade := await _until_grenade(main, g)
	if grenade != null:
		# The hero walks out of the box before it lands; the blast then goes off in an empty yard.
		hero.position.x -= width_clear(g)
	var blasted := false
	for i in 150:
		await physics_frame
		blasted = blasted or (is_instance_valid(grenade) and grenade.is_blasting())
	_check(blasted, "the grenade still goes off")
	_check(hero.health.points == hero.health.max_points, "and a hero who left the marked spot takes nothing")
	g.free()
	await _end(main)


## Far enough along x to be clear of the blast box on either side.
func width_clear(g: Grenadier) -> float:
	return float(g.data["blast_width"]) * 0.5 + 1.5


func _scene_grenade_shot_in_flight() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var g := _grenade_duel(main, 6.0)
	var grenade := await _until_grenade(main, g)
	_check(grenade != null, "a grenade is in the air")
	if grenade != null:
		for i in 12:
			await physics_frame
		var gun := Gun.new()
		gun.facing = 1
		var at := grenade.center()
		var result := Combat.shoot(gun, Vector2(at.x - 3.0, at.y - gun.side_offset_y), _grenades(main))
		_check(result["hits"] == 1 and grenade.spent, "a shot in flight sets it off in the air")
		var blasted := false
		for i in 120:
			await physics_frame
			blasted = blasted or not main.get_tree().get_nodes_in_group(Combat.HAZARDS).filter(func(n: Node) -> bool: return n is Grenade).is_empty()
		_check(not blasted and hero.health.points == hero.health.max_points, "and there is no blast: the hero is untouched")
	g.free()
	await _end(main)


func _scene_grenadier_reset() -> void:
	var main := _start()
	await physics_frame
	var g := _grenade_duel(main, 6.0)
	var grenade := await _until_grenade(main, g)
	_check(grenade != null, "a grenade is in the air before the reset")
	g.reset()
	_check(_grenades(main).is_empty() and g.state == Grenadier.State.IDLE and not g._mark.visible, "a reset clears his grenades and his aim")
	await physics_frame
	_check(g.state == Grenadier.State.WINDUP and _grenades(main).is_empty(), "and he starts over from the beginning")
	g.free()
	await _end(main)


func _scene_wire_returns_to_safe() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	for e: Enemy in main.room.enemies:
		e.set_down()
	hero.position = Vector3(20.0, 0.95, 0.0)
	for i in 20:
		await physics_frame
	var safe := hero.last_safe
	_check(hero.is_on_floor() and safe != Vector3.INF, "the hero has a safe spot to return to")
	var wire := BarbedWire.new(Vector2(24.0, 0.0))
	main.room.add_child(wire)
	_check(wire.is_in_group(Combat.HAZARDS) and not wire.is_in_group(Combat.TARGETS), "wire hurts but cannot be shot")
	var rect := wire.hazard_rect()
	_check(rect.size.is_equal_approx(Vector2(3.0, 0.8)) and absf(rect.get_center().x - 24.0) < 0.01, "it fills a low strip across the floor")
	hero.position = Vector3(24.0, 0.95, 0.0)
	for i in 3:
		await physics_frame
	_check(hero.health.points == hero.health.max_points - Difficulty.hero_damage(1), "touching wire costs a point")
	_check(hero.position.distance_to(safe) < 0.1, "and puts the hero back on the last safe ledge (%s)" % hero.position)
	var gun := Gun.new()
	gun.facing = 1
	var passed := Combat.shoot(gun, Vector2(20.0, 0.95 - gun.side_offset_y), main.get_tree().get_nodes_in_group(Combat.TARGETS).filter(func(n: Node) -> bool: return n == wire))
	_check(passed["hits"] == 0 and passed["blocked"] == 0, "a round flies over it")
	await _end(main)


func _scene_mine() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	for e: Enemy in main.room.enemies:
		e.set_down()
	hero.position = Vector3(20.0, 0.95, 0.0)
	for i in 20:
		await physics_frame
	var safe := hero.last_safe
	var mine := Mine.new(Vector2(24.0, 0.0))
	main.room.add_child(mine)
	main.room.traps.append(mine)
	_check(mine.is_in_group(Combat.HAZARDS) and mine.is_in_group(Combat.TARGETS), "an armed mine hurts and can be shot")
	hero.position = Vector3(24.0, 0.95, 0.0)
	for i in 3:
		await physics_frame
	_check(hero.health.points == hero.health.max_points - Difficulty.hero_damage(2), "stepping on it costs two points")
	_check(hero.position.distance_to(safe) < 0.1, "and puts the hero back on the last safe ledge")
	_check(mine.spent and not mine.visible and not mine.is_in_group(Combat.HAZARDS), "the mine is gone once it has gone off")
	mine.reset()
	_check(not mine.spent and mine.visible and mine.is_in_group(Combat.HAZARDS), "and armed again by a reset")
	# A shot from afar defuses it without a blast.
	var gun := Gun.new()
	gun.facing = 1
	var result := Combat.shoot(gun, Vector2(20.0, 0.1 - gun.side_offset_y), [mine])
	_check(result["hits"] == 1 and mine.spent and mine.hits == 1, "a shot defuses a mine from a distance")
	_check(hero.health.points == hero.health.max_points - Difficulty.hero_damage(2), "with no blast")
	main.room.traps.clear()
	mine.free()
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
	Input.action_press(Controls.MELEE)
	await physics_frame
	Input.action_release(Controls.MELEE)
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
