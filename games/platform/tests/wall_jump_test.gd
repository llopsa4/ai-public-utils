extends SceneTree
## P8: wall cling and wall jump. The rules are stepped on PlayerMotor with fixed 1/60 s steps and a
## wall reported by side; a scripted run then climbs the test room's shaft (right of the Warden's
## yard), which a hero without the unlock cannot get out of.

const DT := 1.0 / 60.0
## The top of the shaft's left wall and of the high rampart beside it (data/test_room.json).
const SHAFT_TOP := 11.0
const SHAFT_X := 40.0

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Abilities.clear()
	_locked_does_nothing()
	_cling_slows_the_fall()
	_wall_jump_pushes_off()
	_wall_coyote()
	_wall_restores_air_dodge()
	await _scene_shaft(false)
	Abilities.grant(Abilities.WALL_JUMP)
	await _scene_shaft(true)
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Wall jump tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


## A falling motor against a wall on the right, holding toward it.
func _falling(enabled: bool) -> PlayerMotor:
	var m := PlayerMotor.new()
	m.wall_jump_enabled = enabled
	m.velocity = Vector2(0.0, -10.0)
	return m


func _locked_does_nothing() -> void:
	var m := _falling(false)
	m.step(1.0, false, false, false, false, DT, 1)
	_check(not m.is_clinging() and m.velocity.y < -10.0, "without the unlock a wall does not slow the fall")
	m.step(1.0, true, true, false, false, DT, 1)
	_check(m.velocity.y < 0.0, "without the unlock there is no wall jump")


func _cling_slows_the_fall() -> void:
	var m := _falling(true)
	for i in 10:
		m.step(1.0, false, false, false, false, DT, 1)
	_check(m.is_clinging(), "holding toward a wall while falling clings")
	_check(absf(m.velocity.y + m.wall_slide_speed) < 0.01, "the cling slides at wall_slide_speed (%.2f)" % m.velocity.y)
	_check(m.facing == -1, "a clinging hero faces away from the wall")
	m.step(0.0, false, false, false, false, DT, 1)
	_check(m.is_clinging(), "letting go of the direction keeps the cling")
	m.step(-1.0, false, false, false, false, DT, 1)
	_check(not m.is_clinging(), "holding away from the wall drops the cling")
	var touch := _falling(true)
	touch.step(0.0, false, false, false, false, DT, 1)
	_check(touch.is_clinging(), "touching a wall while falling clings with no input")
	var rising := PlayerMotor.new()
	rising.wall_jump_enabled = true
	rising.velocity = Vector2(0.0, 5.0)
	rising.step(1.0, false, true, false, false, DT, 1)
	_check(not rising.is_clinging(), "a hero still rising does not cling")


func _wall_jump_pushes_off() -> void:
	var m := _falling(true)
	m.step(1.0, false, false, false, false, DT, 1)
	var y := m.step(1.0, true, true, false, false, DT, 1).y * DT
	_check(m.velocity.x < -m.wall_jump_x * 0.9 and m.velocity.y > m.wall_jump_velocity * 0.9,
		"a wall jump launches up and away from the wall (%s)" % str(m.velocity))
	_check(m.facing == -1 and not m.is_clinging(), "and turns the hero away from it")
	var held := m.velocity.x
	y += m.step(1.0, false, true, false, false, DT, 0).y * DT
	_check(is_equal_approx(m.velocity.x, held), "holding toward the wall does not cancel the push at once")
	var top := y
	for i in 60:
		y += m.step(0.0, false, true, false, false, DT, 0).y * DT
		top = maxf(top, y)
	_check(absf(top - 3.0) < 0.35, "the wall jump rises ~wall_jump_height (%.2f)" % top)
	var cut := _falling(true)
	cut.step(1.0, false, false, false, false, DT, 1)
	cut.step(1.0, true, true, false, false, DT, 1)
	var cy := 0.0
	var ctop := 0.0
	for i in 60:
		cy += cut.step(0.0, false, i < 3, false, false, DT, 0).y * DT
		ctop = maxf(ctop, cy)
	_check(ctop < top * 0.6, "releasing jump early cuts the wall jump short (%.2f)" % ctop)


func _wall_coyote() -> void:
	var m := _falling(true)
	m.step(1.0, false, false, false, false, DT, 1)
	for i in 3:
		m.step(0.0, false, false, false, false, DT, 0)
	m.step(0.0, true, true, false, false, DT, 0)
	_check(m.velocity.y > 0.0, "a wall jump still works a few frames after leaving the wall")
	var late := _falling(true)
	late.step(1.0, false, false, false, false, DT, 1)
	for i in 12:
		late.step(0.0, false, false, false, false, DT, 0)
	late.step(0.0, true, true, false, false, DT, 0)
	_check(late.velocity.y < 0.0, "but not long after")


func _wall_restores_air_dodge() -> void:
	var m := _falling(true)
	m.step(1.0, false, false, true, false, DT, 0)
	for i in 30:
		m.step(1.0, false, false, false, false, DT, 0)
	m.step(1.0, false, false, true, false, DT, 0)
	_check(not m.is_dodging(), "the air dodge is spent")
	m.velocity.y = -5.0
	m.step(1.0, false, false, false, false, DT, 1)
	m.step(-1.0, false, false, true, false, DT, 1)
	_check(m.is_dodging(), "clinging to a wall gives the air dodge back")


## Start on the shaft floor and climb by wall jumping from side to side: hold away from the wall
## just jumped from, and jump again at the next wall.
func _scene_shaft(unlocked: bool) -> void:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var hero: Player = main.get_node("Hero")
	hero.position = Vector3(SHAFT_X, 0.95, 0.0)
	for i in 5:
		await physics_frame
	var hold := 1
	var jump_frames := 18
	var jumps := 0
	var top := hero.position.y
	var on_top := false
	for i in 900:
		var w := hero.wall_side
		if jump_frames == 0 and w != 0 and not Input.is_action_pressed(Controls.JUMP):
			hold = -w
			jump_frames = 18
			jumps += 1
		_hold(hold)
		if jump_frames > 0:
			Input.action_press(Controls.JUMP)
			jump_frames -= 1
		else:
			Input.action_release(Controls.JUMP)
		await physics_frame
		top = maxf(top, hero.position.y)
		if hero.is_on_floor() and hero.position.y > SHAFT_TOP:
			on_top = true
			break
	if unlocked:
		_check(on_top, "with the unlock the hero climbs out of the shaft (%d wall jumps, top %.2f)" % [jumps, top])
	else:
		_check(not on_top and top < SHAFT_TOP - 4.0, "without it the shaft cannot be climbed (top %.2f)" % top)
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.JUMP]:
		Input.action_release(a)
	main.queue_free()
	await process_frame


func _hold(direction: int) -> void:
	if direction > 0:
		Input.action_release(Controls.MOVE_LEFT)
		Input.action_press(Controls.MOVE_RIGHT)
	else:
		Input.action_release(Controls.MOVE_RIGHT)
		Input.action_press(Controls.MOVE_LEFT)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
