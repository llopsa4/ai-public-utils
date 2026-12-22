extends SceneTree
## P18: combat effects. Rules first, stepped by hand with fixed 1/60 s steps: strikes report where
## they landed, the slash trail draws inside the strike's reach only during the active frames and
## cleans itself up, screen shake moves the camera's own offsets and is silent when the setting is
## off or the game is paused, every burst preset spawns. Then scripted runs in the real room: a
## strike spawns sparks, a trail and a shake; hurt, enemy death, hero death and rest each show theirs.

const DT := 1.0 / 60.0
const SETTINGS_FILE := "user://fx_test_settings.json"

var failures: PackedStringArray = []


class Target:
	var rect: Rect2
	var pogo_able := true
	var blocks := false

	func _init(r: Rect2, blocking := false) -> void:
		rect = r
		blocks = blocking

	func combat_rect() -> Rect2:
		return rect

	func take_strike(_direction: Vector2, _damage: int, _origin: Vector2) -> bool:
		return not blocks


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Never touch the player's real settings file.
	Settings.settings_path = SETTINGS_FILE
	Settings.forget()
	Settings.ensure()
	_strike_points()
	_trail_rules()
	await _trail_cleans_up()
	await _shake_rules()
	await _burst_presets()
	await _shot_effects()
	await _scene_shot()
	await _scene_strike(true)
	await _scene_strike(false)
	await _scene_events()
	await _scene_pause()
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Fx tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


# --- Rules -----------------------------------------------------------------------------------

func _active(s: Melee, aim: float, on_floor: bool, facing: int) -> void:
	s.press()
	while not s.is_active():
		s.step(DT, aim, on_floor, facing)


func _strike_points() -> void:
	var s := Melee.new()
	var open := Target.new(Rect2(1.0, -1.0, 0.8, 2.0))
	var shield := Target.new(Rect2(1.2, -1.0, 0.8, 2.0), true)
	_active(s, 0.0, true, 1)
	var r := Combat.strike(s, Vector2.ZERO, [open, shield])
	_check(r["points"].size() == 1 and r["blocked_points"].size() == 1, "a hit and a block each report one point")
	var at: Vector2 = r["points"][0]
	_check(open.rect.grow(0.01).has_point(at) and s.hitbox(Vector2.ZERO).grow(0.01).has_point(at),
		"the hit point lies where blade and target overlap (%s)" % at)
	var idle := Combat.strike(Melee.new(), Vector2.ZERO, [open])
	_check(idle["points"].is_empty() and idle["blocked_points"].is_empty(), "no swing, no points")


func _trail_for(s: Melee, root_node: Node) -> SlashTrail:
	var trail := SlashTrail.new()
	trail.setup(s, Fx.load_data()["trail"])
	root_node.add_child(trail)
	return trail


## Steps a swing and its trail together; returns what the trail did.
func _run_swing(aim: float, on_floor: bool, facing: int) -> Dictionary:
	var s := Melee.new()
	var holder := Node3D.new()
	root.add_child(holder)
	s.press()
	s.step(DT, aim, on_floor, facing)
	var trail := _trail_for(s, holder)
	var view := trail.get_child(0) as MeshInstance3D
	var out := {"before": 0, "active": 0, "inside": true, "frames": 0, "trail": trail, "holder": holder}
	var box := s.hitbox(Vector2.ZERO).grow(0.02)
	while s.is_swinging() or is_instance_valid(trail) and not trail.is_queued_for_deletion():
		s.step(DT, aim, on_floor, facing)
		var phase := s.phase
		if is_instance_valid(trail) and not trail.is_queued_for_deletion():
			trail.step(DT)
			if phase == Melee.Phase.STARTUP:
				out["before"] = maxi(out["before"], trail.drawn)
			elif phase == Melee.Phase.ACTIVE:
				out["active"] = maxi(out["active"], trail.drawn)
			if trail.drawn > 0:
				var aabb := view.get_aabb()
				if not box.encloses(Rect2(aabb.position.x, aabb.position.y, aabb.size.x, aabb.size.y)):
					out["inside"] = false
		out["frames"] += 1
		if out["frames"] > 200:
			break
	return out


func _trail_rules() -> void:
	var cases := [
		[0.0, true, 1, "side facing right"],
		[0.0, true, -1, "side facing left"],
		[1.0, true, 1, "up"],
		[-1.0, false, 1, "down"],
	]
	for c: Array in cases:
		var r := _run_swing(c[0], c[1], c[2])
		_check(r["before"] == 0, "%s: nothing is drawn during startup" % c[3])
		_check(r["active"] > 0, "%s: the arc is drawn while the blade is active" % c[3])
		_check(r["inside"], "%s: the arc stays inside the strike's hit area" % c[3])
		_check(r["frames"] <= 200, "%s: the trail ends" % c[3])
		(r["holder"] as Node).queue_free()


func _trail_cleans_up() -> void:
	# A swing cancelled before its active frames never draws and goes away at once.
	var s := Melee.new()
	s.press()
	s.step(DT, 0.0, true, 1)
	var trail := _trail_for(s, root)
	s.cancel()
	trail.step(DT)
	_check(trail.drawn == 0 and trail.is_queued_for_deletion(), "a swing cancelled in startup leaves no trail")
	await process_frame
	# A swing cancelled in its active frames fades and frees itself.
	var s2 := Melee.new()
	_active(s2, 0.0, true, 1)
	var t2 := _trail_for(s2, root)
	t2.step(DT)
	_check(t2.drawn > 0, "an active swing draws")
	s2.cancel()
	var frames := 0
	while not t2.is_queued_for_deletion() and frames < 60:
		t2.step(DT)
		frames += 1
	_check(t2.is_queued_for_deletion() and frames <= ceili(0.12 / DT) + 2, "a cancelled swing fades out quickly (%d frames)" % frames)
	await process_frame


func _camera_shake() -> Dictionary:
	var cam := Camera3D.new()
	var shake := ScreenShake.new()
	shake.setup(Fx.load_data()["shake"])
	root.add_child(cam)
	root.add_child(shake)
	cam.current = true
	await process_frame
	return {"cam": cam, "shake": shake}


func _shake_rules() -> void:
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	var rig := await _camera_shake()
	var cam: Camera3D = rig["cam"]
	var shake: ScreenShake = rig["shake"]
	shake.kick(0.6)
	shake.step(DT)
	_check(shake.offset != Vector2.ZERO, "a kick moves the picture")
	_check(is_equal_approx(cam.h_offset, shake.offset.x) and is_equal_approx(cam.v_offset, shake.offset.y),
		"the picture moves through the camera's own offsets")
	_check(shake.offset.length() <= shake.max_offset, "the shift never exceeds max_offset")
	shake.kick(5.0)
	_check(shake.trauma == 1.0, "trauma is capped at 1")
	var frames := 0
	while shake.trauma > 0.0 and frames < 600:
		shake.step(DT)
		frames += 1
	_check(shake.trauma == 0.0 and cam.h_offset == 0.0 and cam.v_offset == 0.0, "shake drains and the camera is put back")
	_check(frames <= ceili(1.0 / shake.decay / DT) + 1, "a full kick lasts about 1/decay seconds (%d frames)" % frames)
	# Switched off: no kick takes, and one in progress stops dead.
	shake.kick(0.6)
	shake.step(DT)
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", false, false)
	shake.step(DT)
	_check(shake.offset == Vector2.ZERO and cam.h_offset == 0.0 and cam.v_offset == 0.0, "turning shake off stops it at once")
	shake.kick(1.0)
	shake.step(DT)
	_check(shake.trauma == 0.0 and cam.h_offset == 0.0 and cam.v_offset == 0.0, "no shake while the setting is off")
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	cam.queue_free()
	shake.queue_free()
	await process_frame


func _burst_presets() -> void:
	var fx := Fx.new()
	root.add_child(fx)
	await process_frame
	for preset: String in Fx.load_data()["bursts"]:
		var p := fx.burst(preset, Vector2(3.0, 2.0), Vector2.RIGHT)
		_check(p.emitting and p.one_shot and p.amount > 0 and p.lifetime > 0.0, "burst '%s' spawns a one-shot spray" % preset)
		_check(p.is_in_group(Fx.GROUP_BURST) and p.get_meta("preset") == preset, "burst '%s' is tagged" % preset)
		_check(absf(p.position.x - 3.0) < 0.001 and absf(p.position.y - 2.0) < 0.001, "burst '%s' appears at the point" % preset)
	var blow := fx.burst("hit", Vector2.ZERO, Vector2.LEFT)
	var back := fx.burst("block", Vector2.ZERO, Vector2.LEFT)
	_check(blow.direction.x < -0.9 and back.direction.x > 0.9, "hit sparks follow the blow, block sparks fly back")
	fx.queue_free()
	await process_frame


## P42: what a fired round draws, from hand-made Combat.shoot answers.
func _shot_effects() -> void:
	var fx := Fx.new()
	root.add_child(fx)
	await process_frame
	var reach := 10.0
	var along := Vector2.RIGHT
	var open := {"from": Vector2(1, 1), "to": Vector2(11, 1), "points": [], "blocked_points": []}
	var wall := {"from": Vector2(1, 1), "to": Vector2(6, 1), "points": [], "blocked_points": []}
	var body := {"from": Vector2(1, 1), "to": Vector2(6, 1), "points": [Vector2(6, 1)], "blocked_points": []}
	var shield := {"from": Vector2(1, 1), "to": Vector2(6, 1), "points": [], "blocked_points": [Vector2(6, 1)]}
	fx.shot(open, along, reach)
	_check(_presets("muzzle", Fx.GROUP_BURST) == 1, "every shot flashes at the muzzle")
	_check(get_nodes_in_group(Fx.GROUP_TRACER).size() == 1, "every shot draws a tracer")
	_check(_presets("wall_dust", Fx.GROUP_BURST) == 0 and _presets("blood", Fx.GROUP_BURST) == 0
		and _presets("shield", Fx.GROUP_BURST) == 0, "a shot into open air leaves no impact effect")
	var flash := _first_burst("muzzle")
	_check(absf(flash.position.x - 1.0) < 0.001 and absf(flash.position.y - 1.0) < 0.001, "the flash is at the muzzle")
	fx.shot(wall, along, reach)
	_check(_presets("wall_dust", Fx.GROUP_BURST) == 1, "a shot stopped by a wall raises dust")
	var dust := _first_burst("wall_dust")
	_check(absf(dust.position.x - 6.0) < 0.001 and dust.direction.x < -0.9, "the dust is at the wall and puffs back")
	fx.shot(body, along, reach)
	_check(_presets("blood", Fx.GROUP_BURST) == 1 and _presets("wall_dust", Fx.GROUP_BURST) == 1,
		"a shot that hits a body puffs blood, not dust")
	var blood := _first_burst("blood")
	_check(blood.direction.x > 0.9, "the blood flies on with the round")
	fx.shot(shield, along, reach)
	_check(_presets("shield", Fx.GROUP_BURST) == 1 and _presets("wall_dust", Fx.GROUP_BURST) == 1
		and _presets("blood", Fx.GROUP_BURST) == 1, "a shot that hits a shield sparks, not blood or dust")
	var spark := _first_burst("shield")
	_check(spark.direction.x < -0.9, "shield sparks fly back toward the hero")
	var up := {"from": Vector2(1, 1), "to": Vector2(1, 5), "points": [], "blocked_points": []}
	fx.shot(up, Vector2.UP, reach)
	_check(_presets("wall_dust", Fx.GROUP_BURST) == 2, "a shot into a ceiling raises dust too")
	fx.queue_free()
	await process_frame


func _first_burst(kind: String) -> CPUParticles3D:
	for n in get_nodes_in_group(Fx.GROUP_BURST):
		if n.get_meta("preset") == kind:
			return n
	return null


# --- Scripted runs in the room ---------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _end(main: Node3D) -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.MELEE, Controls.FIRE, Controls.AIM_UP, Controls.AIM_DOWN]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _dummy(main: Node3D) -> TrainingDummy:
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if n is TrainingDummy:
			return n
	return null


func _presets(kind: String, group: String) -> int:
	var count := 0
	for n in get_nodes_in_group(group):
		if n.get_meta("preset") == kind:
			count += 1
	return count


func _sample(main: Node3D, cam: Camera3D, seen: Dictionary) -> void:
	seen["hit"] = seen["hit"] or _presets("hit", Fx.GROUP_BURST) > 0
	for t: SlashTrail in get_nodes_in_group(SlashTrail.GROUP):
		seen["trail"] = maxi(seen["trail"], t.drawn)
	var fx := main.get_node_or_null(Fx.NODE_NAME) as Fx
	if fx != null:
		seen["shake"] = maxf(seen["shake"], fx.shake.offset.length())
	seen["cam"] = maxf(seen["cam"], absf(cam.h_offset) + absf(cam.v_offset))


func _scene_strike(shake_on: bool) -> void:
	var label := "shake on" if shake_on else "shake off"
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", shake_on, false)
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var cam: Camera3D = main.get_node("SideCamera")
	var dummy := _dummy(main)
	Input.action_press(Controls.MOVE_RIGHT)
	for i in 120:
		await physics_frame
		if hero.position.x > dummy.position.x - 1.6:
			break
	Input.action_release(Controls.MOVE_RIGHT)
	for i in 10:
		await physics_frame
	var seen := {"hit": false, "trail": 0, "shake": 0.0, "cam": 0.0}
	Input.action_press(Controls.MELEE)
	await physics_frame
	Input.action_release(Controls.MELEE)
	for i in 40:
		_sample(main, cam, seen)
		await physics_frame
	_check(dummy.hits == 1, "(%s) the strike landed (%d)" % [label, dummy.hits])
	_check(seen["hit"], "(%s) a landed strike spawns hit sparks" % label)
	_check(seen["trail"] > 0, "(%s) a swing draws its trail" % label)
	_check(get_nodes_in_group(SlashTrail.GROUP).is_empty(), "(%s) the trail is gone after the swing" % label)
	if shake_on:
		_check(seen["shake"] > 0.0 and seen["cam"] > 0.0, "(%s) the hit shakes the camera" % label)
	else:
		_check(seen["shake"] == 0.0 and seen["cam"] == 0.0, "(%s) the camera stays still" % label)
	_check(cam.h_offset == 0.0 and cam.v_offset == 0.0, "(%s) the camera ends centred" % label)
	var fx := main.get_node_or_null(Fx.NODE_NAME)
	_check(fx != null and fx.get_parent() == main, "(%s) Fx lives beside the hero" % label)
	await _end(main)


## P42 in the real room: a shot at the dummy flashes, traces and puffs blood; a shot at the wall raises dust.
func _scene_shot() -> void:
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var dummy := _dummy(main)
	Input.action_press(Controls.MOVE_RIGHT)
	for i in 120:
		await physics_frame
		if hero.position.x > dummy.position.x - 4.0:
			break
	Input.action_release(Controls.MOVE_RIGHT)
	for i in 10:
		await physics_frame
	var seen := {"muzzle": false, "blood": false, "tracer": false}
	Input.action_press(Controls.FIRE)
	await physics_frame
	Input.action_release(Controls.FIRE)
	for i in 6:
		seen["muzzle"] = seen["muzzle"] or _presets("muzzle", Fx.GROUP_BURST) > 0
		seen["blood"] = seen["blood"] or _presets("blood", Fx.GROUP_BURST) > 0
		seen["tracer"] = seen["tracer"] or not get_nodes_in_group(Fx.GROUP_TRACER).is_empty()
		await physics_frame
	_check(dummy.hits == 1, "the shot hit the dummy (%d)" % dummy.hits)
	_check(seen["muzzle"] and seen["tracer"], "a shot in the room flashes and traces")
	_check(seen["blood"], "a shot that hits the dummy puffs blood")
	_check(_presets("wall_dust", Fx.GROUP_BURST) == 0, "a shot that hits a body raises no wall dust")
	await _end(main)


func _scene_events() -> void:
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	for i in 10:
		await physics_frame
	# Hurt: sparks and a shake, no death burst.
	hero.take_damage(1, hero.position.x + 1.0)
	var fx := main.get_node_or_null(Fx.NODE_NAME) as Fx
	_check(fx != null and _presets("hurt", Fx.GROUP_BURST) == 1, "a blow that hurts spawns hurt sparks")
	_check(fx != null and fx.shake.trauma > 0.0, "a blow that hurts shakes the camera")
	_check(_presets("hero_death", Fx.GROUP_BURST) == 0, "a survived blow is not a death")
	# Enemy death: an ordinary one and a boss one (stronger shake).
	var ordinary: Enemy = null
	var boss: Enemy = null
	for e: Enemy in main.room.enemies:
		if e.is_boss():
			boss = e
		elif ordinary == null:
			ordinary = e
	_check(ordinary != null and boss != null, "the room has an ordinary enemy and a boss")
	fx.shake.trauma = 0.0
	ordinary.defeat()
	var small := fx.shake.trauma
	_check(_presets("enemy_death", Fx.GROUP_BURST) == 1 and small > 0.0, "a slain enemy bursts and shakes")
	fx.shake.trauma = 0.0
	boss.defeat()
	_check(fx.shake.trauma > small, "a slain boss shakes harder (%.2f vs %.2f)" % [fx.shake.trauma, small])
	# Rest: motes and a warm light that frees itself.
	var shrine: Shrine = main.room.shrines[0]
	main.loop.rest_at(shrine)
	_check(_presets("rest", Fx.GROUP_BURST) == 1 and _presets("rest", Fx.GROUP_LIGHT) == 1, "resting spawns motes and a light")
	var frames := 0
	while _presets("rest", Fx.GROUP_LIGHT) > 0 and frames < 240:
		await physics_frame
		frames += 1
	_check(_presets("rest", Fx.GROUP_LIGHT) == 0, "the rest light fades away (%d frames)" % frames)
	# Death: the hero's own burst.
	hero.health.points = 1
	hero.motor.reset()
	hero.position = Vector3(5.0, 6.0, 0.0)
	var hurt_before := _presets("hurt", Fx.GROUP_BURST)
	hero.take_damage(1, 4.0)
	_check(_presets("hero_death", Fx.GROUP_BURST) == 1, "dying spawns the hero's death burst")
	_check(_presets("hurt", Fx.GROUP_BURST) == hurt_before, "the killing blow shows death, not a hurt burst")
	await _end(main)


func _scene_pause() -> void:
	Settings.set_value(Settings.GAMEPLAY, "screen_shake", true, false)
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var cam: Camera3D = main.get_node("SideCamera")
	var fx := Fx.of(hero)
	fx.shake.kick(0.9)
	await physics_frame
	_check(fx.shake.offset != Vector2.ZERO and (cam.h_offset != 0.0 or cam.v_offset != 0.0), "the kick shows on the camera")
	paused = true
	await physics_frame
	await physics_frame
	_check(fx.shake.offset == Vector2.ZERO and cam.h_offset == 0.0 and cam.v_offset == 0.0,
		"pausing puts the picture back instead of freezing it off-centre")
	paused = false
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
