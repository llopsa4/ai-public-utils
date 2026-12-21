extends SceneTree
## HG2: hover movement and squad switching. Loads the startup arena, switches off the live keyboard and
## steps the squad by exact deltas. Checks screen-relative movement, solo and squad modes, switching
## on the spot, empty slots, independent dash cooldowns, dash collision and the facing and propulsion
## cues. Headless: godot.cmd --headless --path . --script res://tests/squad_test.gd

const STEP := 1.0 / 60.0
const SCREEN_UP := Vector3(-1, 0, -1)
const SCREEN_RIGHT := Vector3(1, 0, -1)

var squad: Squad
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/arena/arena.tscn") != OK:
		_fail("Could not load the arena.")
		_finish()
		return
	await scene_changed
	await physics_frame
	await physics_frame
	squad = current_scene.get_node("Squad") as Squad
	squad.live_input = false
	squad.set_physics_process(false)

	_test_actions()
	_test_startup()
	await _test_screen_movement()
	_test_empty_slots_and_unknown_variant()
	await _test_recruits()
	await _test_solo_and_squad_movement()
	await _test_switching()
	await _test_dash_cooldowns()
	await _test_dash_collision()
	await _test_squad_dash()
	await _test_posted_robot()
	await _test_cues()
	_finish()


func _test_actions() -> void:
	for action in ["move_up", "move_down", "move_left", "move_right", "select_1", "select_2",
			"select_3", "toggle_squad", "dash"]:
		_check(InputMap.has_action(action), "Input action %s is not defined." % action)


func _test_startup() -> void:
	_check(squad.robot_count() == 1, "The startup scene should hold exactly one robot.")
	var starter := squad.get_robot(0)
	_check(starter != null and starter == squad.get_active_robot(), "The starter should be active in slot 1.")
	_check(not squad.squad_mode, "The run should start in solo mode.")
	_check(starter != null and starter.global_position.is_equal_approx(Vector3(2, 0, 5)),
			"The starter should stand on its spawn marker.")


func _test_screen_movement() -> void:
	var robot := squad.get_active_robot()
	await _place(robot, Vector3(2, 0, 5))
	squad.screen_input = Vector2(0, -1)
	_advance(0.4)
	var moved := robot.global_position - Vector3(2, 0, 5)
	_check(absf(moved.length() - 2.0) < 0.05, "Cruising covers 5 m/s (moved %.2f m in 0.4 s)." % moved.length())
	_check(moved.normalized().dot(SCREEN_UP.normalized()) > 0.99, "Up should move away from the camera along the ground.")
	await _place(robot, Vector3(2, 0, 5))
	squad.screen_input = Vector2(1, 0)
	_advance(0.4)
	moved = robot.global_position - Vector3(2, 0, 5)
	_check(moved.normalized().dot(SCREEN_RIGHT.normalized()) > 0.99, "Right should move screen-right.")
	_check(robot.heading.dot(SCREEN_RIGHT.normalized()) > 0.99, "The robot should face its motion.")
	squad.screen_input = Vector2.ZERO
	_advance(0.1)
	_check(robot.velocity.length() < 0.01, "Without input the robot should rest.")


func _test_empty_slots_and_unknown_variant() -> void:
	_check(not squad.select_slot(1), "Selecting an empty slot should do nothing.")
	_check(not squad.select_slot(2) and not squad.select_slot(-1) and not squad.select_slot(7),
			"Empty and out-of-range slots should be refused.")
	_check(squad.active_slot == 0, "A refused selection should keep the active slot.")
	_check(squad.add_robot("no_such_variant", Vector3.ZERO) == null, "An unknown variant should be refused.")
	_check(squad.robot_count() == 1, "A refused recruit should not fill a slot.")


func _test_recruits() -> void:
	var second := squad.add_robot("balanced", Vector3(-6, 0, 8))
	var third := squad.add_robot("balanced", Vector3(6, 0, 8))
	_check(second != null and third != null, "The fixture should add two robots.")
	_check(squad.robot_count() == 3, "The roster should hold three robots.")
	_check(squad.add_robot("balanced", Vector3.ZERO) == null, "A fourth robot should be refused.")
	_check(squad.get_active_robot() == squad.get_robot(0), "Adding robots should not change the selection.")
	_check(second != null and second.slot == 1 and third != null and third.slot == 2, "Robots should fill slots in order.")
	await physics_frame


func _test_solo_and_squad_movement() -> void:
	var robots := [squad.get_robot(0), squad.get_robot(1), squad.get_robot(2)]
	await _place(robots[0], Vector3(0, 0, 8))
	await _place(robots[1], Vector3(-6, 0, 8))
	await _place(robots[2], Vector3(6, 0, 8))
	var before := _positions(robots)
	squad.screen_input = Vector2(-1, 0)
	_advance(0.4)
	_check(robots[0].global_position.distance_to(before[0]) > 1.5, "The active robot should move in solo mode.")
	_check(robots[1].global_position.is_equal_approx(before[1]) and robots[2].global_position.is_equal_approx(before[2]),
			"Unselected robots should stay put in solo mode.")
	squad.toggle_squad_mode()
	_check(squad.squad_mode and squad.active_slot == 0, "Tab should switch mode and keep the selection.")
	before = _positions(robots)
	squad.screen_input = Vector2(0, 1)
	_advance(0.4)
	var first: Vector3 = robots[0].global_position - before[0]
	for index in [1, 2]:
		var moved: Vector3 = robots[index].global_position - before[index]
		_check(moved.distance_to(first) < 0.05 and moved.length() > 1.5,
				"Robot %d should follow the shared squad input." % (index + 1))
	squad.screen_input = Vector2.ZERO
	squad.toggle_squad_mode()
	_check(not squad.squad_mode, "A second toggle should return to solo mode.")
	_advance(0.1)


func _test_switching() -> void:
	var robots := [squad.get_robot(0), squad.get_robot(1), squad.get_robot(2)]
	robots[1].cooldown_left = 0.7
	var before := _positions(robots)
	_check(squad.select_slot(1), "Selecting a recruited robot should work.")
	_check(squad.get_active_robot() == robots[1], "Slot 2 should be active.")
	_check(_positions(robots) == before, "Switching should not move any robot.")
	_check(is_equal_approx(robots[1].cooldown_left, 0.7), "Switching should keep cooldowns.")
	_check(robots[1].get_node("SelectRing").visible and not robots[0].get_node("SelectRing").visible,
			"Only the active robot should show the selection ring.")
	_check(squad.select_slot(2) and squad.active_slot == 2, "Slot 3 should be selectable.")
	_check(squad.select_slot(0) and squad.active_slot == 0, "Slot 1 should be selectable again.")
	robots[1].cooldown_left = 0.0
	await physics_frame


func _test_dash_cooldowns() -> void:
	var robots := [squad.get_robot(0), squad.get_robot(1), squad.get_robot(2)]
	await _place(robots[0], Vector3(-4, 0, 9))
	await _place(robots[1], Vector3(0, 0, 9))
	await _place(robots[2], Vector3(4, 0, 9))
	squad.screen_input = Vector2.ZERO
	robots[0].heading = Vector3.RIGHT
	var start: Vector3 = robots[0].global_position
	_check(squad.command_dash() == 1, "Solo dash should start only the active robot.")
	_check(robots[0].is_dashing() and not robots[1].is_dashing(), "Only robot 1 should be dashing.")
	_advance(0.3)
	var travelled: float = robots[0].global_position.distance_to(start)
	_check(absf(travelled - 3.75) < 0.1, "A dash covers 3.75 m (moved %.2f m)." % travelled)
	_check(not robots[0].is_dashing(), "The dash should end after 0.25 s.")
	_check(robots[0].cooldown_left > 1.1 and robots[0].cooldown_left < 1.3, "Robot 1 should be cooling down.")
	_check(squad.command_dash() == 0, "A cooling robot should refuse to dash.")
	squad.select_slot(1)
	_check(squad.command_dash() == 1, "Robot 2 should have its own cooldown and dash now.")
	_check(robots[1].cooldown_left > robots[0].cooldown_left, "Cooldowns should be independent.")
	_check(robots[2].cooldown_left == 0.0, "An idle robot should keep a ready dash.")
	_advance(1.3)
	_check(robots[0].dash_ready() and not robots[1].dash_ready(), "Robot 1 should recover before robot 2.")
	_advance(0.3)
	squad.select_slot(0)


func _test_dash_collision() -> void:
	var robot := squad.get_robot(0)
	robot.cooldown_left = 0.0
	await _place(robot, Vector3(4, 0, 1.5))  # west of the east blocker, whose near face is at x = 5.45
	_check(robot.try_dash(Vector3.RIGHT), "The dash toward the blocker should start.")
	_advance(0.4)
	_check(robot.global_position.x < 4.9 and robot.global_position.x > 4.0,
			"A dash should stop at the blocker (x = %.2f)." % robot.global_position.x)
	robot.cooldown_left = 0.0
	await _place(robot, Vector3(36, 0, -9))  # East wall's inner face is at x = 38.
	_check(robot.try_dash(Vector3.RIGHT), "The dash toward the wall should start.")
	_advance(0.4)
	_check(robot.global_position.x > 36.0 and robot.global_position.x < 37.45,
		"A dash should stop at the wall (x = %.2f)." % robot.global_position.x)
	robot.cooldown_left = 0.0
	await _place(robot, Vector3(-7, 0, 4.6))  # south of the west perch, whose face is at z = 1.6
	_check(robot.try_dash(Vector3(0, 0, -1)), "The dash toward the perch should start.")
	_advance(0.4)
	_check(robot.global_position.z > 2.15, "A dash should stop at the perch (z = %.2f)." % robot.global_position.z)
	robot.cooldown_left = 0.0


func _test_squad_dash() -> void:
	var robots := [squad.get_robot(0), squad.get_robot(1), squad.get_robot(2)]
	for robot in robots:
		robot.cooldown_left = 0.0
	robots[2].cooldown_left = 0.8
	await _place(robots[0], Vector3(-3, 0, 9))
	await _place(robots[1], Vector3(0, 0, 9))
	await _place(robots[2], Vector3(3, 0, 9))
	squad.toggle_squad_mode()
	# No input: each robot dashes along its own last heading.
	robots[0].heading = Vector3(0, 0, -1)
	robots[1].heading = Vector3(-1, 0, 0)
	var before := _positions(robots)
	_check(squad.command_dash() == 2, "Squad dash should skip the robot that is cooling down.")
	_advance(0.3)
	_check((robots[0].global_position - before[0]).normalized().dot(Vector3(0, 0, -1)) > 0.99,
			"Robot 1 should dash along its own heading.")
	_check((robots[1].global_position - before[1]).normalized().dot(Vector3(-1, 0, 0)) > 0.99,
			"Robot 2 should dash along its own heading.")
	_check(robots[2].global_position.is_equal_approx(before[2]), "A cooling robot should not move.")
	# With input: every eligible robot dashes along the shared direction.
	_advance(1.6)
	await _place(robots[0], Vector3(-3, 0, 6))
	await _place(robots[1], Vector3(0, 0, 6))
	await _place(robots[2], Vector3(3, 0, 6))
	before = _positions(robots)
	squad.screen_input = Vector2(-1, 0)
	_check(squad.command_dash() == 3, "Squad dash should start every ready robot.")
	_advance(0.25)
	for index in 3:
		var moved: Vector3 = robots[index].global_position - before[index]
		_check(moved.normalized().dot(-SCREEN_RIGHT.normalized()) > 0.99 and absf(moved.length() - 3.75) < 0.1,
				"Robot %d should share the dash input." % (index + 1))
	squad.screen_input = Vector2.ZERO
	squad.toggle_squad_mode()
	_advance(1.6)


func _test_posted_robot() -> void:
	var posted := squad.get_robot(1)
	await _place(posted, Vector3(0, 0, 9))
	posted.cooldown_left = 0.0
	posted.posted = true
	squad.toggle_squad_mode()
	squad.screen_input = Vector2(1, 0)
	var before := posted.global_position
	_advance(0.4)
	_check(posted.global_position.is_equal_approx(before), "Squad movement should never move a posted robot.")
	_check(squad.command_dash() == 2 and not posted.is_dashing(), "A posted robot should not dash.")
	squad.screen_input = Vector2.ZERO
	squad.toggle_squad_mode()
	posted.posted = false
	_advance(1.6)


func _test_cues() -> void:
	var robot := squad.get_robot(0)
	robot.cooldown_left = 0.0
	await _place(robot, Vector3(0, 0, 9))
	var plume := robot.get_node("Visual/LeftPlume") as Node3D
	squad.screen_input = Vector2.ZERO
	_advance(0.5)
	var idle := plume.scale.y
	squad.screen_input = Vector2(1, 0)
	_advance(0.2)
	var cruising := plume.scale.y
	_check(cruising > idle + 0.2, "The thrusters should flare while moving (%.2f to %.2f)." % [idle, cruising])
	var forward := -(robot.get_node("Visual") as Node3D).global_basis.z
	_check(forward.dot(SCREEN_RIGHT.normalized()) > 0.98, "The model should point along its heading.")
	_check((robot.get_node("Visual") as Node3D).rotation.x < -0.05, "The hull should lean into the motion.")
	squad.screen_input = Vector2.ZERO
	squad.command_dash()
	_advance(0.15)
	_check(plume.scale.y > cruising + 0.2, "A dash should flare the thrusters further.")
	_advance(1.0)


# --- helpers -------------------------------------------------------------------------------------


func _place(robot: Robot, position: Vector3) -> void:
	robot.global_position = position
	robot.velocity = Vector3.ZERO
	await physics_frame


func _advance(seconds: float) -> void:
	for _i in int(round(seconds / STEP)):
		squad.step(STEP)


func _positions(robots: Array) -> Array:
	return robots.map(func(robot: Robot) -> Vector3: return robot.global_position)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("High Ground squad test passed.")
	else:
		print("High Ground squad test failed with %d problem(s)." % failures)
	quit(1 if failures > 0 else 0)
