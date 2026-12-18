extends SceneTree
## P5: sword timing and aim, one hit per swing, pogo, hurt knockback, i-frames and health.
## Rules are stepped on Sword / Combat / PlayerMotor with fixed 1/60 s steps; then scripted runs in
## the real room strike the dummy, pogo off it and off the spikes, and get hurt.

const DT := 1.0 / 60.0

var failures: PackedStringArray = []


class Target:
	var rect: Rect2
	var pogo_able: bool
	var hits := 0
	var last_direction := Vector2.ZERO

	func _init(r: Rect2, pogo := true) -> void:
		rect = r
		pogo_able = pogo

	func combat_rect() -> Rect2:
		return rect

	func take_strike(direction: Vector2, _damage: int, _origin: Vector2) -> bool:
		hits += 1
		last_direction = direction
		return true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_swing_timing()
	_attack_buffer()
	_aim()
	_hit_once_per_swing()
	_pogo_rules()
	_hurt_rules()
	_health_rules()
	await _scene_side_strike()
	await _scene_up_strike()
	await _scene_pogo_dummy()
	await _scene_pogo_spikes()
	await _scene_spike_hurt()
	await _scene_dodge_and_death()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Combat tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


# --- Rules -----------------------------------------------------------------------------------

func _swing_frames(s: Sword) -> Array[int]:
	## Returns [frames before active, active frames, total frames until idle].
	var before := 0
	var act := 0
	var total := 0
	s.press()
	while total < 120:
		s.step(DT, 0.0, true, 1)
		total += 1
		if s.is_active():
			act += 1
		elif act == 0:
			before += 1
		if not s.is_swinging():
			break
	return [before, act, total]


func _swing_timing() -> void:
	var s := Sword.new()
	var f := _swing_frames(s)
	_check(f[0] == ceili(s.startup / DT) or f[0] == floori(s.startup / DT), "startup lasts ~startup (%d frames)" % f[0])
	_check(absi(f[1] - roundi(s.active / DT)) <= 1, "active lasts ~active (%d frames)" % f[1])
	_check(absi(f[2] - roundi((s.startup + s.active + s.recovery) / DT)) <= 1, "swing ends after startup+active+recovery (%d frames)" % f[2])


func _attack_buffer() -> void:
	var s := Sword.new()
	var total := _swing_frames(Sword.new())[2]
	s.press()
	for i in total - 3:
		s.step(DT, 0.0, true, 1)
	s.press()
	for i in 4:
		s.step(DT, 0.0, true, 1)
	_check(s.is_swinging() and not s.is_active(), "press near the end of a swing queues the next one")
	var late := Sword.new()
	late.press()
	for i in 2:
		late.step(DT, 0.0, true, 1)
	late.press()
	for i in total + 2:
		late.step(DT, 0.0, true, 1)
	_check(not late.is_swinging(), "press at the start of a swing is dropped by the end")


func _aim() -> void:
	var cases := [
		[1.0, true, Sword.Dir.UP, "up on the ground strikes up"],
		[1.0, false, Sword.Dir.UP, "up in the air strikes up"],
		[-1.0, false, Sword.Dir.DOWN, "down in the air strikes down"],
		[-1.0, true, Sword.Dir.SIDE, "down on the ground strikes to the side"],
		[0.0, false, Sword.Dir.SIDE, "no aim strikes to the side"],
	]
	for c: Array in cases:
		var s := Sword.new()
		s.press()
		s.step(DT, c[0], c[1], 1)
		_check(s.dir == c[2], c[3])
	var left := Sword.new()
	left.press()
	left.step(DT, 0.0, true, -1)
	var box := left.hitbox(Vector2.ZERO)
	_check(box.end.x <= 0.0 and box.position.x < -1.0, "side strike facing left reaches left")


func _active(s: Sword, aim: float, on_floor: bool, facing: int) -> void:
	s.press()
	while not s.is_active():
		s.step(DT, aim, on_floor, facing)


func _hit_once_per_swing() -> void:
	var s := Sword.new()
	var ahead := Target.new(Rect2(1.0, -1.0, 0.8, 2.0))
	var behind := Target.new(Rect2(-1.8, -1.0, 0.8, 2.0))
	_active(s, 0.0, true, 1)
	var hits := 0
	while s.is_active():
		hits += Combat.strike(s, Vector2.ZERO, [ahead, behind])["hits"]
		s.step(DT, 0.0, true, 1)
	_check(ahead.hits == 1 and hits == 1, "a swing hits a target once over all its active frames")
	_check(behind.hits == 0, "a side strike misses what is behind")
	_check(ahead.last_direction == Vector2(1, 0), "the blow travels the facing way")
	while s.is_swinging():
		s.step(DT, 0.0, true, 1)
	_active(s, 0.0, true, 1)
	Combat.strike(s, Vector2.ZERO, [ahead])
	_check(ahead.hits == 2, "the next swing hits again")


func _pogo_rules() -> void:
	var below := Target.new(Rect2(-0.4, -2.5, 0.8, 1.0))
	var guard := Target.new(Rect2(-0.4, -2.5, 0.8, 1.0), false)
	var s := Sword.new()
	_active(s, -1.0, false, 1)
	_check(Combat.strike(s, Vector2.ZERO, [below])["pogo"], "down strike on a pogo-able target bounces")
	var s2 := Sword.new()
	_active(s2, -1.0, false, 1)
	var r := Combat.strike(s2, Vector2.ZERO, [guard])
	_check(r["hits"] == 1 and not r["pogo"], "down strike on a non-pogo target hits without a bounce")
	var s3 := Sword.new()
	_active(s3, 0.0, false, 1)
	_check(not Combat.strike(s3, Vector2.ZERO, [below])["pogo"], "side strike never bounces")

	# Bounce height is fixed whether or not jump is held, and the air dodge comes back.
	var m := PlayerMotor.new()
	m.velocity = Vector2(0.0, -10.0)
	m.step(0.0, false, false, true, false, DT)
	while m.is_dodging():
		m.step(0.0, false, false, false, false, DT)
	_check(m._air_dodges_left == 0, "air dodge spent")
	m.pogo(s.pogo_height)
	_check(m._air_dodges_left == m.air_dodges, "pogo gives the air dodge back")
	var y := 0.0
	var peak := 0.0
	m.velocity = Vector2.ZERO
	m.pogo(s.pogo_height)
	for i in 90:
		y += m.step(0.0, false, false, false, false, DT).y * DT
		peak = maxf(peak, y)
	_check(absf(peak - s.pogo_height) < 0.15, "pogo rises pogo_height without holding jump (%.2f)" % peak)


func _hurt_rules() -> void:
	var m := PlayerMotor.new()
	m.hurt(-1)
	_check(m.is_stunned() and m.is_invulnerable(), "a hit stuns and grants i-frames")
	_check(m.velocity.x < 0.0 and m.velocity.y > 0.0, "knockback goes away and up")
	var frames := 0
	while m.is_stunned():
		var v := m.step(1.0, false, false, true, false, DT)
		_check(v.x <= 0.0 and not m.is_dodging(), "no control while stunned (frame %d)" % frames)
		frames += 1
	_check(absi(frames - roundi(m.hurt_stun / DT)) <= 1, "stun lasts ~hurt_stun (%d frames)" % frames)
	while m.is_invulnerable():
		m.step(0.0, false, false, false, true, DT)
		frames += 1
	_check(absi(frames - roundi(m.hurt_iframes / DT)) <= 1, "i-frames last ~hurt_iframes (%d frames)" % frames)


func _health_rules() -> void:
	var h := Health.new(3)
	_check(not h.damage(1) and h.points == 2, "a blow removes a point")
	_check(h.damage(5) and h.points == 0 and h.is_dead(), "the emptying blow reports death")
	_check(not h.damage(1), "no second death")
	h.refill()
	_check(h.points == 3, "refill restores all points")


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


func _dummy(main: Node3D) -> TrainingDummy:
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if n is TrainingDummy:
			return n
	return null


func _spikes(main: Node3D) -> Spikes:
	for n in main.get_tree().get_nodes_in_group(Combat.HAZARDS):
		if n is Spikes:
			return n
	return null


func _tap_attack() -> void:
	Input.action_press(Controls.ATTACK)
	await physics_frame
	Input.action_release(Controls.ATTACK)


func _scene_side_strike() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var dummy := _dummy(main)
	_check(dummy != null, "the room has a training dummy")
	if dummy == null:
		await _end(main)
		return
	Input.action_press(Controls.MOVE_RIGHT)
	for i in 120:
		await physics_frame
		if hero.position.x > dummy.position.x - 1.6:
			break
	Input.action_release(Controls.MOVE_RIGHT)
	for i in 10:
		await physics_frame
	var x_before := hero.position.x
	await _tap_attack()
	for i in 30:
		await physics_frame
	_check(dummy.hits == 1, "side strike hits the dummy once (%d)" % dummy.hits)
	_check(hero.position.x < x_before - 0.05, "hitting pushes the hero back (%.2f → %.2f)" % [x_before, hero.position.x])
	_check(hero.health.points == hero.health.max_points, "the dummy never hurts")
	await _end(main)


func _scene_up_strike() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var dummy := _dummy(main)
	hero.position = Vector3(dummy.position.x, 1.0, 0.0)
	for i in 10:
		await physics_frame
	Input.action_press(Controls.AIM_UP)
	await _tap_attack()
	for i in 20:
		await physics_frame
	_check(dummy.hits == 1, "up strike from beside the post hits the dummy (%d)" % dummy.hits)
	await _end(main)


func _fall_and_pogo(main: Node3D, x: float, top: float) -> Dictionary:
	var hero: Player = main.get_node("Hero")
	hero.position = Vector3(x, top + 3.5, 0.0)
	hero.velocity = Vector3.ZERO
	Input.action_press(Controls.AIM_DOWN)
	var pressed := false
	var bounced := false
	var peak_after := -INF
	var health_after := -1
	var since := 0
	for i in 120:
		if not pressed and hero.position.y < top + 2.6:
			await _tap_attack()
			pressed = true
		else:
			await physics_frame
		if pressed and hero.velocity.y > 0.0:
			bounced = true
		if bounced:
			peak_after = maxf(peak_after, hero.position.y)
			since += 1
			if since == 20:
				health_after = hero.health.points
	Input.action_release(Controls.AIM_DOWN)
	return {"bounced": bounced, "peak": peak_after, "health": health_after}


func _scene_pogo_dummy() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var dummy := _dummy(main)
	var r := await _fall_and_pogo(main, dummy.position.x, dummy.combat_rect().end.y)
	_check(r["bounced"] and dummy.hits == 1, "down strike onto the dummy bounces the hero")
	_check(r["peak"] > dummy.combat_rect().end.y + 1.5, "the bounce clears the dummy (peak %.2f)" % r["peak"])
	_check(r["health"] == hero.health.max_points, "pogo costs no health")
	await _end(main)


func _scene_pogo_spikes() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var spikes := _spikes(main)
	_check(spikes != null, "the room has spikes")
	if spikes == null:
		await _end(main)
		return
	var r := await _fall_and_pogo(main, spikes.position.x, spikes.hazard_rect().end.y)
	_check(r["bounced"] and spikes.hits >= 1, "down strike onto the spikes bounces the hero")
	_check(r["health"] == hero.health.max_points, "pogo off spikes costs no health (%d)" % r["health"])
	await _end(main)


func _scene_spike_hurt() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	var spikes := _spikes(main)
	# Stand on the pillar left of the spikes, then walk off into them.
	hero.position = Vector3(spikes.hazard_rect().position.x - 1.3, 3.95, 0.0)
	for i in 20:
		await physics_frame
	var safe := hero.last_safe
	_check(hero.is_on_floor() and safe.distance_to(hero.position) < 0.05, "standing on the pillar is a safe spot")
	Input.action_press(Controls.MOVE_RIGHT)
	var hurt := false
	for i in 90:
		await physics_frame
		if hero.health.points < hero.health.max_points:
			hurt = true
			break
	Input.action_release(Controls.MOVE_RIGHT)
	_check(hurt, "walking into the spikes hurts")
	_check(hero.health.points == hero.health.max_points - Difficulty.HALVES, "spikes take one point (two halves)")
	var pillar_top := 3.0 + 0.9
	var left_of_spikes := spikes.hazard_rect().position.x - Player.SAFE_MARGIN
	safe = hero.last_safe
	_check(hero.position.distance_to(safe) < 0.05 and absf(safe.y - pillar_top) < 0.1 and safe.x < left_of_spikes,
		"spikes return the hero to the last safe ledge (%s)" % safe)
	_check(hero.is_invulnerable(), "the hero is invulnerable after a hit")
	hero.position = Vector3(spikes.position.x, 0.9, 0.0)
	for i in roundi(hero.motor.hurt_iframes / DT) - 10:
		await physics_frame
	_check(hero.health.points == hero.health.max_points - Difficulty.HALVES, "no second hit during i-frames")
	for i in 20:
		await physics_frame
	_check(hero.health.points == hero.health.max_points - 2 * Difficulty.HALVES, "after the i-frames the spikes hurt again")
	_check(hero.position.distance_to(safe) < 0.3, "and return the hero again")
	await _end(main)


func _scene_dodge_and_death() -> void:
	var main := _start()
	await physics_frame
	var hero: Player = main.get_node("Hero")
	for i in 5:
		await physics_frame
	Input.action_press(Controls.DODGE)
	await physics_frame
	Input.action_release(Controls.DODGE)
	_check(hero.motor.is_dodging(), "dodge started")
	hero.take_damage(1, hero.position.x + 1.0)
	_check(hero.health.points == hero.health.max_points, "a dodge ignores blows")
	for i in 30:
		await physics_frame
	hero.health.points = 1
	hero.position = Vector3(5.0, 6.0, 0.0)
	hero.take_damage(1, 4.0)
	_check(hero.health.points == hero.health.max_points, "dying refills health")
	_check(hero.position.distance_to(main.spawn_point()) < 0.01, "dying returns the hero to the spawn")
	await _end(main)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
