extends SceneTree
## HG4: independent autofire and test targets. Loads the startup arena, switches off the live keyboard, the
## automatic spawning and every node's own physics step, then drives the squad, targets and autofire by
## exact deltas. Checks the live cap from the data file, nearest-target choice with spawn-order ties, range,
## the posted cone, cover, an elevated shot over low cover, a shot from a perch to its own foot, parallel
## fire with independent cooldowns, no fire while transitioning, one destruction count per block, block
## goals, blocked climbing and edge spawning.
## Headless: godot.cmd --headless --path . --script res://tests/autofire_test.gd

const STEP := 1.0 / 60.0
const PARK := [Vector3(0, 0, 9), Vector3(-10, 0, -10), Vector3(10, 0, -10)]
const WEST_SLOT := Vector3(-7, 2, 0)

var squad: Squad
var targets: Targets
var autofire: Autofire
var west: Perch
var east: Perch
var robots: Array[Robot] = []
var destroyed_signals := 0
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
	targets = current_scene.get_node("Targets") as Targets
	autofire = current_scene.get_node("Autofire") as Autofire
	west = current_scene.get_node("Perches/WestPerch") as Perch
	east = current_scene.get_node("Perches/EastPerch") as Perch
	squad.live_input = false
	for node in [squad, targets, autofire]:
		node.set_physics_process(false)
	targets.auto_spawn = false
	targets.target_destroyed.connect(func(_target: Target) -> void: destroyed_signals += 1)
	squad.add_robot("balanced", PARK[1])
	squad.add_robot("balanced", PARK[2])
	for slot in 3:
		robots.append(squad.get_robot(slot))
	await _reset()

	await _test_setup_and_cap()
	await _test_nearest_range_and_ties()
	await _test_cone()
	await _test_cover()
	await _test_parallel_fire()
	await _test_one_kill_count()
	await _test_goals_and_blocked_climbing()
	await _test_elevated()
	await _test_auto_spawn()
	_finish()


func _test_setup_and_cap() -> void:
	_check(targets != null and autofire != null, "The arena should hold Targets and Autofire nodes.")
	_check(targets.squad == squad and autofire.squad == squad and autofire.targets == targets, "The nodes should find the squad and targets.")
	_check(targets.max_live == 30, "The live cap should come from the data file (%d)." % targets.max_live)
	_check(squad.robot_count() == 3, "The fixture should hold three robots.")
	for index in 30:
		var target := targets.spawn_target(Vector3(-11 + (index % 10) * 2.4, 0, -11 + (index / 10) * 0.5))
		_check(target != null, "Block %d should spawn under the cap." % index)
	_check(targets.live_count() == 30 and targets.spawn_target(Vector3(0, 0, 11)) == null, "A 31st block should be refused.")
	targets.step(STEP)
	_check(targets.live_count() == 30, "Stepping at the cap should not add blocks.")
	await _reset()
	_check(targets.live_count() == 0 and targets.destroyed_total == 0, "Clearing should empty the arena and the count.")


func _test_nearest_range_and_ties() -> void:
	var robot := robots[0]
	_check(autofire.find_target(robot) == null, "With no blocks, the robot holds fire.")
	var far := _spawn(Vector3(5, 0, 9))
	var near_a := _spawn(Vector3(3, 0, 9))
	var near_b := _spawn(Vector3(-3, 0, 9))
	_check(autofire.find_target(robot) == near_a, "The nearest block should win, with a tie going to the earlier spawn.")
	near_a.take_damage(99)
	_check(autofire.find_target(robot) == near_b, "A destroyed block should no longer be chosen.")
	near_b.take_damage(99)
	_check(autofire.find_target(robot) == far, "The next nearest block should follow.")
	far.global_position = Vector3(8.5, 0, 9)
	_check(autofire.find_target(robot) == null, "A block beyond the 8 m range should be ignored.")
	far.global_position = Vector3(7.9, 0, 9)
	_check(autofire.find_target(robot) == far, "A block inside the range should be chosen.")
	robot.weapon_range = 11.0
	far.global_position = Vector3(10.5, 0, 9)
	_check(autofire.find_target(robot) == far, "The range should come from the robot, so a long-range variant reaches further.")
	robot.weapon_range = 8.0
	_check(autofire.find_target(robot) == null, "The range should be restored.")
	await _reset()


func _test_cone() -> void:
	var robot := robots[0]
	var inside := _spawn(Vector3(4.33, 0, 6.5))  # 30 degrees off the post direction
	var outside := _spawn(Vector3(2.5, 0, 4.67))  # 60 degrees off
	var behind := _spawn(Vector3(-4, 0, 9))
	_check(autofire.find_target(robot) == behind, "A mobile robot fires in any direction, so the nearest block behind it wins.")
	_check(robot.post_here(Vector3.RIGHT), "The robot should post facing east.")
	_check(autofire.find_target(robot) == inside, "A posted robot should pick the block inside its cone.")
	inside.take_damage(99)
	_check(autofire.find_target(robot) == null, "Blocks outside the cone (60 degrees, behind) should be ignored.")
	robot.global_position = Vector3(0, 0, 9)
	_check(not robot.can_aim_at(outside.global_position - robot.global_position), "The cone test should refuse the 60-degree block.")
	_check(behind != null and not behind.dead, "The blocks outside the cone should be untouched.")
	_check(robot.recall(), "The ground post should recall.")
	_check(autofire.find_target(robot) == behind, "After the recall the robot should fire in any direction again.")
	await _reset()


func _test_cover() -> void:
	# WestBlocker is 3.2 x 1.1 m and 0.8 m high at (-2, 3).
	var ground := robots[0]
	var target := _spawn(Vector3(-2, 0, 6))
	await _place(ground, Vector3(-2, 0, 0.5))
	_check(not autofire.has_clear_shot(ground, target), "Low cover should block a shot from the ground.")
	_check(autofire.find_target(ground) == null, "A robot with only a covered block in range should hold fire.")
	await _place(ground, Vector3(-2, 0, 4.8))
	_check(autofire.has_clear_shot(ground, target), "The same block should be visible from the other side of the cover.")
	_check(autofire.find_target(ground) == target, "A clear block should be chosen.")
	# A nearer covered block does not hide a farther clear one.
	await _place(ground, Vector3(-2, 0, 0.5))
	var clear := _spawn(Vector3(4, 0, -2))
	_check(autofire.find_target(ground) == clear, "A farther block in the clear should replace a nearer covered one.")
	# A perch is solid: from the ground a shot through the structure is refused.
	clear.global_position = Vector3(-4.6, 0, 0)
	await _place(ground, Vector3(-10.5, 0, 0))
	_check(not autofire.has_clear_shot(ground, clear), "A perch should block a shot through it.")
	await _reset()


func _test_parallel_fire() -> void:
	var left := robots[0]
	var right := robots[1]
	await _place(left, Vector3(-6, 0, 9))
	await _place(right, Vector3(6, 0, 9))
	left.post_here(Vector3.LEFT)
	right.post_here(Vector3.RIGHT)
	var left_block := _spawn(Vector3(-10, 0, 9))
	var right_block := _spawn(Vector3(10, 0, 9))
	_step_all(1)
	_check(autofire.shots_by(left) == 1 and autofire.shots_by(right) == 1, "Both posted robots should fire in the same step.")
	_check(left_block.hp == 2 and right_block.hp == 2, "Each robot should hit its own lane (%d, %d)." % [left_block.hp, right_block.hp])
	_check(autofire.shots_by(robots[2]) == 0, "A robot with nothing in range should hold fire.")
	_check(autofire.tracer_count() == 2, "Each shot should draw a tracer.")
	_step_all(8)
	_check(autofire.tracer_count() == 0, "Tracers should be short-lived.")
	_step_all(75)
	_check(left_block.dead and right_block.dead and targets.destroyed_total == 2, "Both lanes should be cleared (%d)." % targets.destroyed_total)
	_check(autofire.shots_by(left) == 3 and autofire.shots_by(right) == 3, "Three 1-damage shots kill a 3 HP block (%d, %d)." % [autofire.shots_by(left), autofire.shots_by(right)])
	await _reset()
	# Independent cooldowns: a shorter shot interval fires more often.
	await _place(robots[0], Vector3(-6, 0, 9))
	await _place(robots[1], Vector3(6, 0, 9))
	robots[0].post_here(Vector3.LEFT)
	robots[1].post_here(Vector3.RIGHT)
	robots[1].shot_interval = 0.25
	for block in [_spawn(Vector3(-10, 0, 9)), _spawn(Vector3(10, 0, 9))]:
		block.hp = 100
	_step_all(36)
	_check(autofire.shots_by(robots[1]) > autofire.shots_by(robots[0]), "Each robot should keep its own cooldown (%d vs %d)." % [autofire.shots_by(robots[1]), autofire.shots_by(robots[0])])
	_check(autofire.cooldown_of(robots[0]) > 0.0, "A robot that just fired should be cooling down.")
	await _reset()


func _test_one_kill_count() -> void:
	var first := robots[0]
	var second := robots[1]
	await _place(first, Vector3(0, 0, 9))
	await _place(second, Vector3(1, 0, 9))
	first.damage = 5
	second.damage = 5
	var block := _spawn(Vector3(4, 0, 9))
	destroyed_signals = 0
	_step_all(1)
	_check(block.dead and targets.destroyed_total == 1 and destroyed_signals == 1, "Two robots killing one block together should count once (%d)." % targets.destroyed_total)
	_check(autofire.shots_by(first) + autofire.shots_by(second) == 1, "The second robot should find nothing left to shoot.")
	_check(not block.take_damage(5) and targets.destroyed_total == 1, "A dead block takes no further damage and is not counted again.")
	await physics_frame
	_check(targets.live_count() == 0 and not is_instance_valid(block), "A destroyed block should disappear.")
	await _reset()


func _test_goals_and_blocked_climbing() -> void:
	var robot := robots[0]
	var other := robots[1]
	await _place(robot, Vector3(0, 0, 9))
	await _place(other, Vector3(8, 0, 9))
	var block := _spawn(Vector3(-8, 0, 9))
	_check((targets.goal_for(block) as Vector3).is_equal_approx(robot.global_position), "A block should head for the nearest ground-level robot.")
	for _i in 240:
		targets.step(STEP)
	var distance := Vector2(block.global_position.x - robot.global_position.x, block.global_position.z - robot.global_position.z).length()
	_check(absf(distance - block.stop_distance) < 0.15, "A block should stop at its stop distance (%.2f)." % distance)
	_check(block.global_position.y == 0.0, "A block should stay at ground level.")
	await _reset()
	# Blocked climbing: a robot on the far side of the west perch draws the block into its wall.
	await _place(robots[0], Vector3(-10.5, 0, 0))
	await _place(robots[1], Vector3(-10.5, 0, -2))
	await _place(robots[2], Vector3(-10.5, 0, 2))
	var climber := _spawn(Vector3(-3.5, 0, 0))
	for _i in 300:
		targets.step(STEP)
	_check(climber.global_position.y == 0.0, "A block cannot climb a perch (y = %.2f)." % climber.global_position.y)
	_check(climber.global_position.x > -5.2 and climber.global_position.x < -4.0, "A block should stop against the perch wall (x = %.2f)." % climber.global_position.x)
	await _reset()


func _test_elevated() -> void:
	var high := robots[0]
	var low := robots[1]
	var block := _spawn(Vector3(-2, 0, 4.6))
	await _place(high, Vector3(-4.6, 0, -2))
	await _place(low, Vector3(-4.2, 0, 1.2))
	_check(west.reserve(high) and high.begin_ascent(west, Vector3(5, 0, 4.6).normalized()), "The robot should start climbing the west perch.")
	var steps := 0
	while high.transitioning and steps < 400:
		autofire.step(STEP)  # before the squad moves, so no shot lands on the step the robot settles
		squad.step(STEP)
		steps += 1
	_check(not high.transitioning and high.is_elevated(), "The robot should settle on the perch.")
	_check(autofire.shots_by(high) == 0 and block.hp == 3, "A transitioning robot must not fire, and the ground robot behind cover cannot reach the block.")
	_check(not autofire.has_clear_shot(low, block), "The ground robot's shot should be covered.")
	_check(autofire.has_clear_shot(high, block), "The elevated robot should have a clear shot over the low cover.")
	_check(autofire.find_target(high) == block, "The elevated robot should choose the block behind the cover.")
	autofire.step(STEP)
	_check(autofire.shots_by(high) == 1 and block.hp == 2, "The elevated robot should hit the block over the cover.")
	# A block at the foot of the perch is reachable from the top, but not by a ground robot behind it.
	var foot := _spawn(Vector3(-4.6, 0, 1.1))
	await _place(low, Vector3(-10.5, 0, 0))
	_check(autofire.has_clear_shot(high, foot), "A perched robot should be able to hit a block at the foot of its perch.")
	_check(not autofire.has_clear_shot(low, foot), "The perch should shield that block from a robot behind it.")
	# With every robot perched or absent, blocks head for the foot of the occupied perch.
	squad.robots[1] = null
	squad.robots[2] = null
	_check((targets.goal_for(foot) as Vector3).is_equal_approx(west.ground_landing()), "Blocks should head for the foot of the occupied perch.")
	squad.robots[1] = robots[1]
	squad.robots[2] = robots[2]
	_check((targets.goal_for(foot) as Vector3).distance_to(robots[1].global_position) < 0.01 or (targets.goal_for(foot) as Vector3).distance_to(robots[2].global_position) < 0.01, "A ground-level robot should be preferred over a perch foot.")
	# Recall finishes the descent and the robot fires from the ground again.
	_check(squad.get_robot(0) == high and high.recall(), "The perched robot should recall.")
	steps = 0
	while high.transitioning and steps < 400:
		autofire.step(STEP)
		squad.step(STEP)
		steps += 1
	_check(high.is_mobile() and high.perch == null, "The recalled robot should be back on the ground.")
	await _reset()


func _test_auto_spawn() -> void:
	var active := squad.get_active_robot()
	await _place(active, Vector3(36, 0, -36))
	targets.auto_spawn = true
	targets.rng.seed = 7
	targets.max_live = 5
	var known := 0
	for _i in 600:
		targets.step(STEP)
		if targets.live_count() > known:
			var fresh := targets.targets[targets.live_count() - 1]
			var edge := maxf(absf(fresh.global_position.x), absf(fresh.global_position.z))
			_check(fresh.global_position.y == 0.0, "Blocks should spawn at ground level.")
			_check(edge < 38.0 and is_equal_approx(fresh.global_position.distance_to(active.global_position), 12.0),
				"Blocks should spawn near the selected robot and inside the floor (%s)." % fresh.global_position)
		known = targets.live_count()
	_check(targets.live_count() == 5, "Auto-spawn should fill the arena up to the cap (%d)." % targets.live_count())
	targets.targets[0].take_damage(99)
	targets.step(STEP)
	for _i in 120:
		targets.step(STEP)
	_check(targets.live_count() == 5, "Spawning should resume once a block is destroyed.")
	targets.auto_spawn = false
	targets.max_live = 30
	await _reset()


# Bring the arena back to a known state: no blocks, parked mobile robots, cleared fire state.
func _reset() -> void:
	targets.clear()
	autofire.reset()
	for index in robots.size():
		var robot := robots[index]
		if robot.posted and robot.perch == null:
			robot.recall()
		robot.damage = 1
		robot.shot_interval = 0.5
		robot.weapon_range = 8.0
		robot.global_position = PARK[index]
		robot.velocity = Vector3.ZERO
	await physics_frame
	destroyed_signals = 0


func _spawn(position: Vector3) -> Target:
	var target := targets.spawn_target(position)
	_check(target != null, "A test block should spawn.")
	return target


func _step_all(count: int) -> void:
	for _i in count:
		squad.step(STEP)
		targets.step(STEP)
		autofire.step(STEP)


func _place(robot: Robot, position: Vector3) -> void:
	robot.global_position = position
	robot.velocity = Vector3.ZERO
	await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("High Ground autofire test passed.")
	else:
		print("High Ground autofire test failed with %d problem(s)." % failures)
	quit(1 if failures > 0 else 0)
