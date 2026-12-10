extends SceneTree
## P4: run, variable-height jump, coyote time, jump buffer and dodge with i-frames.
## Rules are stepped on PlayerMotor with a flat floor at y = 0 and fixed 1/60 s steps; one scripted
## run is then played in the real room.

const DT := 1.0 / 60.0

var failures: PackedStringArray = []


class Sim:
	var motor := PlayerMotor.new()
	var pos := Vector2.ZERO
	var floor_until_x := INF
	var _jump_was := false
	var _dodge_was := false

	func on_floor() -> bool:
		return pos.y <= 0.0 and pos.x < floor_until_x

	func frame(move := 0.0, jump := false, dodge := false) -> void:
		var v := motor.step(move, jump and not _jump_was, jump, dodge and not _dodge_was, on_floor(), DT)
		_jump_was = jump
		_dodge_was = dodge
		pos += v * DT
		if pos.y < 0.0 and pos.x < floor_until_x:
			pos.y = 0.0
			motor.velocity.y = 0.0

	func frames(n: int, move := 0.0, jump := false, dodge := false) -> void:
		for i in n:
			frame(move, jump, dodge)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_run_and_stop()
	_variable_jump()
	_coyote_time()
	_jump_buffer()
	_dodge()
	_air_dodge()
	await _scene_run_and_jump()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Player tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _run_and_stop() -> void:
	var s := Sim.new()
	s.frames(20, 1.0)
	_check(is_equal_approx(s.motor.velocity.x, s.motor.run_speed), "reaches run speed within 20 frames")
	_check(s.motor.facing == 1, "faces right while running right")
	s.frames(10)
	_check(s.motor.velocity.x == 0.0, "stops within 10 frames of release")
	s.frames(1, -1.0)
	_check(s.motor.facing == -1, "turns to face left at once")


func _peak(hold_frames: int) -> float:
	var s := Sim.new()
	var peak := 0.0
	for i in 120:
		s.frame(0.0, i < hold_frames)
		peak = maxf(peak, s.pos.y)
	return peak


func _variable_jump() -> void:
	var height: float = PlayerMotor.load_data()["jump_height"]
	var full := _peak(120)
	var tap := _peak(1)
	_check(absf(full - height) < 0.2, "held jump reaches jump_height (%.2f of %.2f)" % [full, height])
	_check(tap < full * 0.5, "tapped jump is under half height (%.2f)" % tap)
	_check(_peak(10) > tap and _peak(10) < full, "holding longer jumps higher")


func _jump_after_edge(frames_after: int) -> bool:
	var s := Sim.new()
	s.floor_until_x = 1.0
	while s.on_floor():
		s.frame(1.0)
	s.frames(frames_after - 1, 1.0)
	s.frame(1.0, true)
	return s.motor.velocity.y > 0.0


func _coyote_time() -> void:
	_check(_jump_after_edge(4), "jump 4 frames after leaving the edge still jumps")
	_check(not _jump_after_edge(9), "jump 9 frames after leaving the edge does not")


func _buffered_jump(frames_early: int) -> bool:
	var probe := Sim.new()
	probe.pos.y = 4.0
	var land := 0
	while not probe.on_floor():
		probe.frame()
		land += 1
	var s := Sim.new()
	s.pos.y = 4.0
	for i in land - frames_early:
		s.frame()
	s.frame(0.0, true)
	s.frames(frames_early, 0.0, true)
	return s.motor.velocity.y > 0.0 and s.pos.y > 0.0


func _jump_buffer() -> void:
	_check(_buffered_jump(5), "jump pressed 5 frames before landing fires on landing")
	_check(not _buffered_jump(10), "jump pressed 10 frames before landing is dropped")


func _dodge() -> void:
	var m := PlayerMotor.new()
	var s := Sim.new()
	s.frame(0.0, false, true)
	_check(s.motor.is_dodging() and s.motor.is_invulnerable(), "dodge starts invulnerable")
	_check(is_equal_approx(s.motor.velocity.x, m.dodge_speed), "dodge goes the facing way at dodge speed")
	var dodge_frames := 1
	while s.motor.is_dodging():
		s.frame()
		dodge_frames += 1
	_check(absf(s.pos.x - m.dodge_speed * m.dodge_duration) < 0.4, "dodge covers speed × duration (%.2f)" % s.pos.x)
	_check(not s.motor.is_invulnerable(), "i-frames are over when the dodge ends")
	s.frames(1)
	s.frame(0.0, false, true)
	_check(not s.motor.is_dodging(), "cooldown blocks an immediate second dodge")
	s.frames(ceili(m.dodge_cooldown / DT))
	s.frame(-1.0, false, true)
	_check(s.motor.is_dodging() and s.motor.velocity.x < 0.0, "after cooldown, dodge follows the input direction")


func _air_dodge() -> void:
	var m := PlayerMotor.new()
	var s := Sim.new()
	s.pos.y = 20.0
	s.frames(3)
	var y := s.pos.y
	s.frame(0.0, false, true)
	s.frames(5)
	_check(s.motor.is_dodging() and is_equal_approx(s.pos.y, y), "air dodge holds height")
	s.frames(ceili((m.dodge_duration + m.dodge_cooldown) / DT) + 1)
	_check(not s.on_floor(), "still airborne for the second try")
	s.frame(0.0, false, true)
	_check(not s.motor.is_dodging(), "only one air dodge per jump")
	while not s.on_floor():
		s.frame()
	s.frames(1)
	s.frame(0.0, false, true)
	_check(s.motor.is_dodging(), "landing restores the dodge")


func _scene_run_and_jump() -> void:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var hero: Player = main.get_node("Hero")
	Input.action_press(Controls.MOVE_RIGHT)
	var jumped := false
	var landed_high := false
	for i in 180:
		if not jumped and hero.position.x > -8.5:
			Input.action_press(Controls.JUMP)
			jumped = true
		await physics_frame
		if jumped and hero.is_on_floor() and hero.position.y > 2.5:
			landed_high = true
			break
	Input.action_release(Controls.MOVE_RIGHT)
	Input.action_release(Controls.JUMP)
	_check(landed_high, "scripted run and jump lands on the low ledge (y=%.2f)" % hero.position.y)
	_check(absf(hero.position.z) < 0.0001, "hero stays on the play plane")
	main.queue_free()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
