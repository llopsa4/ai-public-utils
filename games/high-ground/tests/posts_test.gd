extends SceneTree
## HG3: hold orders and perches. Loads the startup arena, switches off the live keyboard and steps the
## squad by exact deltas. The cursor is placed by projecting world points through the game camera.
## Checks ground posts and their aim, the perch order preview and its cancel, valid and duplicate
## perch orders, selection during ascent, squad movement with a posted robot, the firing cone, recall
## from the ground and from both perches, and the world-space cues.
## Headless: godot.cmd --headless --path . --script res://tests/posts_test.gd

const STEP := 1.0 / 60.0
const WEST_SLOT := Vector3(-7, 2, 0)
const WEST_BASE := Vector3(-4.6, 0, 1.1)
const EAST_SLOT := Vector3(2, 2, -6.5)
const EAST_BASE := Vector3(3.1, 0, -4.1)

var squad: Squad
var preview: PostPreview
var camera: Camera3D
var west: Perch
var east: Perch
var robots: Array[Robot] = []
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
	preview = current_scene.get_node("PostPreview") as PostPreview
	camera = root.get_camera_3d()
	west = current_scene.get_node("Perches/WestPerch") as Perch
	east = current_scene.get_node("Perches/EastPerch") as Perch
	squad.live_input = false
	squad.set_physics_process(false)
	squad.add_robot("balanced", Vector3(-8, 0, 8))
	squad.add_robot("balanced", Vector3(8, 0, 8))
	for slot in 3:
		robots.append(squad.get_robot(slot))
	await physics_frame

	_test_setup()
	await _test_ground_post()
	await _test_zero_aim()
	await _test_cone()
	await _test_preview_and_cancel()
	await _test_perch_order_and_ascent()
	await _test_selection_during_ascent()
	await _test_posted_robot_ignores_squad()
	await _test_duplicate_orders()
	await _test_second_perch()
	await _test_recall_from_perches()
	await _test_input_actions()
	_finish()


func _test_setup() -> void:
	for action in ["post", "recall", "perch_order", "order_confirm", "order_cancel"]:
		_check(InputMap.has_action(action), "Input action %s is not defined." % action)
	_check(squad.perches.size() == 10 and west != null and east != null, "The squad should know all ten perches.")
	_check(west.is_free() and east.is_free(), "Both perches should start free.")
	_check(squad.robot_count() == 3 and robots.all(func(robot: Robot) -> bool: return robot.is_mobile()),
			"The fixture should hold three mobile robots.")
	_check(squad.pending_robot == null and preview.post_cones.size() == 3, "No preview should be open at the start.")


func _test_ground_post() -> void:
	var robot := robots[0]
	await _place(robot, Vector3(2, 0, 9))
	_aim_at(Vector3(7, 0, 9))
	_check(squad.command_post(), "E should post the active mobile robot.")
	_check(robot.posted and not robot.transitioning and robot.perch == null, "A ground post holds position.")
	_check(not robot.is_mobile() and not robot.is_elevated(), "A ground-posted robot is not mobile or elevated.")
	_check(robot.post_direction.distance_to(Vector3.RIGHT) < 0.01, "The post should aim at the cursor (%s)." % robot.post_direction)
	_check(robot.heading.distance_to(Vector3.RIGHT) < 0.01, "The robot should face its post direction.")
	_check(robot.aim_direction().distance_to(Vector3.RIGHT) < 0.01, "Combat should read the aim direction.")
	_check(robot.global_position.is_equal_approx(Vector3(2, 0, 9)), "Posting should not move the robot.")
	_check(not squad.command_post(), "A posted robot cannot be posted again.")
	_check(squad.command_dash() == 0 and not robot.try_dash(Vector3.RIGHT), "A posted robot cannot dash.")
	squad.screen_input = Vector2(0, -1)
	_advance(0.4)
	_check(robot.global_position.is_equal_approx(Vector3(2, 0, 9)), "A posted robot cannot move.")
	squad.screen_input = Vector2.ZERO
	preview.refresh()
	var cone := preview.post_cones[0]
	_check(cone.visible and not preview.preview_cone.visible, "The post cone should show without a preview.")
	_check(_forward(cone).distance_to(Vector3.RIGHT) < 0.01, "The post cone should point along the aim.")
	_check(absf(cone.global_position.y - 0.05) < 0.01 and cone.global_position.x == 2.0, "The cone should sit at the post.")
	_check(absf((cone.get_node("Shape") as Node3D).scale.x - robot.weapon_range) < 0.01, "The cone radius should be the range.")
	_check(not preview.post_cones[1].visible and not preview.post_cones[2].visible, "Empty posts should show no cone.")
	# A ground recall clears immediately and the robot is mobile again.
	_check(squad.command_recall(), "R should recall a ground post.")
	_check(robot.is_mobile() and not robot.posted and robot.post_direction == Vector3.ZERO, "A ground recall clears at once.")
	_check(not squad.command_recall(), "Recall with nothing posted should do nothing.")
	preview.refresh()
	_check(not preview.post_cones[0].visible, "A cleared post should hide its cone.")
	squad.screen_input = Vector2(0, -1)
	_advance(0.2)
	_check(robot.global_position.distance_to(Vector3(2, 0, 9)) > 0.5, "A recalled robot should move again.")
	squad.screen_input = Vector2.ZERO


func _test_zero_aim() -> void:
	var robot := robots[0]
	await _place(robot, Vector3(0, 0, 9))
	robot.heading = Vector3(0, 0, -1)
	_aim_at(robot.global_position)
	_check(squad.command_post(), "The robot should post with the cursor on top of it.")
	_check(robot.post_direction.distance_to(Vector3(0, 0, -1)) < 0.01, "A zero-length aim should use the last heading.")
	_check(squad.command_recall(), "The zero-aim post should recall.")
	# A dash in progress is dropped by posting.
	robot.cooldown_left = 0.0
	_check(robot.try_dash(Vector3.RIGHT) and robot.is_dashing(), "The robot should start a dash.")
	_aim_at(Vector3(0, 0, 5))
	_check(squad.command_post() and not robot.is_dashing(), "Posting should end a dash.")
	_check(squad.command_recall(), "Recall should end the post.")


func _test_cone() -> void:
	var robot := robots[1]
	_check(robot.can_aim_at(Vector3.RIGHT), "A mobile robot fires in every direction.")
	robot.post_here(Vector3.RIGHT)
	_check(robot.can_aim_at(Vector3.RIGHT), "A post fires along its aim.")
	_check(robot.can_aim_at(Vector3(1, 0, 0.98)) and robot.can_aim_at(Vector3(1, 0, -0.98)), "The cone should reach 44 degrees either side.")
	_check(not robot.can_aim_at(Vector3(1, 0, 1.05)) and not robot.can_aim_at(Vector3(1, 0, -1.05)), "The cone should end at 45 degrees.")
	_check(not robot.can_aim_at(Vector3.LEFT) and not robot.can_aim_at(Vector3.BACK), "Targets behind and beside the post are outside.")
	_check(robot.can_aim_at(Vector3(1, 3, 0)), "Height should not affect the cone test.")
	robot.recall()
	_check(robot.can_aim_at(Vector3.LEFT), "A recalled robot fires in every direction again.")


func _test_preview_and_cancel() -> void:
	var robot := robots[0]
	await _place(robot, Vector3(-3.5, 0, 4))
	_aim_at(Vector3(0, 0, 8))
	_check(squad.perch_under_cursor() == null and not squad.begin_perch_order(), "Right-click on the ground should open no order.")
	_aim_at(WEST_SLOT)
	_check(squad.perch_under_cursor() == west, "The cursor over the west perch top should find it.")
	_aim_at(EAST_SLOT + Vector3(1.4, 0, 1.4))
	_check(squad.perch_under_cursor() == east, "The cursor near the east perch corner should find it.")
	_aim_at(EAST_SLOT + Vector3(1.9, 0, 0))
	_check(squad.perch_under_cursor() == null, "Beside the perch should find nothing.")
	_aim_at(WEST_SLOT)
	_check(squad.begin_perch_order(), "Right-click on an empty perch should open the preview.")
	_check(squad.pending_robot == robot and squad.pending_perch == west, "The preview should name the robot and perch.")
	_check(west.is_free() and robot.is_mobile(), "A preview should reserve nothing and not move the robot.")
	_aim_at(WEST_SLOT + Vector3(4, 0, 0))
	preview.refresh()
	_check(preview.preview_cone.visible, "The preview cone should show.")
	_check(_forward(preview.preview_cone).distance_to(Vector3.RIGHT) < 0.01, "The preview cone should follow the cursor.")
	_check(preview.preview_cone.global_position.distance_to(WEST_SLOT + Vector3(0, 0.05, 0)) < 0.01, "The preview should sit at the perch slot height.")
	_aim_at(WEST_SLOT + Vector3(0, 0, 4))
	preview.refresh()
	_check(_forward(preview.preview_cone).distance_to(Vector3.BACK) < 0.01, "The preview cone should turn with the cursor.")
	# Esc cancels with no change to the robot or the perch.
	var before := robot.global_position
	squad.cancel_perch_order()
	preview.refresh()
	_check(squad.pending_robot == null and not preview.preview_cone.visible, "Cancel should close the preview.")
	_check(west.is_free() and robot.is_mobile() and robot.global_position == before, "Cancel should leave everything as it was.")
	_check(not squad.confirm_perch_order(), "Confirm without a preview should do nothing.")
	# Posting or changing selection closes an open preview as well.
	_aim_at(WEST_SLOT)
	squad.begin_perch_order()
	squad.select_slot(1)
	_check(squad.pending_robot == null, "Switching selection should close the preview.")
	squad.select_slot(0)
	squad.begin_perch_order()
	_aim_at(robot.global_position)
	squad.command_post()
	_check(squad.pending_robot == null, "Posting should close the preview.")
	squad.command_recall()


func _test_perch_order_and_ascent() -> void:
	var robot := robots[0]
	await _place(robot, Vector3(-3.5, 0, 4))
	robot.cooldown_left = 0.0
	_aim_at(WEST_SLOT)
	_check(squad.begin_perch_order(), "The order should open.")
	_aim_at(WEST_SLOT + Vector3(0, 0, 5))  # aim toward the south-west of the screen
	_check(squad.confirm_perch_order(), "Left-click should confirm the order.")
	_check(squad.pending_robot == null, "Confirming should close the preview.")
	_check(west.reserved_by == robot and not west.is_free(), "Confirming should reserve the perch.")
	_check(robot.transitioning and not robot.posted and not robot.is_mobile(), "The robot should be ascending.")
	_check(robot.post_direction.distance_to(Vector3.BACK) < 0.01, "The perch aim should be fixed at confirmation.")
	_check(not squad.command_post() and squad.command_dash() == 0 and not squad.command_recall(),
			"Post, dash and recall should be rejected during ascent.")
	_check(not squad.begin_perch_order(west) and not squad.begin_perch_order(east), "A new perch order should be rejected during ascent.")
	_check(not robot.can_aim_at(Vector3.BACK), "A transitioning robot cannot fire.")
	preview.refresh()
	_check(preview.post_cones[0].visible and absf(preview.post_cones[0].global_position.y - 2.05) < 0.01,
			"The planned cone should show at the perch while climbing.")
	squad.screen_input = Vector2(1, 0)
	var peak := 0.0
	var steps := 0
	while robot.transitioning and steps < 300:
		_advance(STEP)
		peak = maxf(peak, robot.global_position.y)
		steps += 1
	squad.screen_input = Vector2.ZERO
	_check(not robot.transitioning and robot.posted and robot.is_elevated(), "The robot should settle as posted on the perch.")
	_check(steps > 30 and steps < 150, "The ascent should take about a second (%d steps)." % steps)
	_check(peak > 2.7, "The boost path should rise clear of the perch top (peak %.2f)." % peak)
	_check(robot.global_position.distance_to(WEST_SLOT) < 0.01, "The robot should rest in the perch slot (%s)." % robot.global_position)
	_check(robot.heading.distance_to(Vector3.BACK) < 0.01 and robot.aim_direction().distance_to(Vector3.BACK) < 0.01,
			"The settled robot should face the chosen direction.")
	_check(west.reserved_by == robot, "The perch should stay reserved while occupied.")
	_advance(0.5)
	_check(robot.global_position.distance_to(WEST_SLOT) < 0.01, "A settled robot should hold still.")
	preview.refresh()
	_check(absf(preview.post_cones[0].global_position.y - 2.05) < 0.01 and _forward(preview.post_cones[0]).distance_to(Vector3.BACK) < 0.01,
			"The posted cone should sit at the elevated slot.")
	_check(robot.can_aim_at(Vector3(0.3, 0, 1)) and not robot.can_aim_at(Vector3.RIGHT), "The perched cone should limit fire.")


func _test_selection_during_ascent() -> void:
	# Robot 2 climbs to the east perch while the selection moves around, and a posted robot stays put.
	var robot := robots[1]
	await _place(robot, Vector3(0, 0, -3))
	squad.select_slot(1)
	_aim_at(EAST_SLOT)
	_check(squad.begin_perch_order(), "Robot 2 should open an order on the east perch.")
	_aim_at(EAST_SLOT + Vector3(-4, 0, 0))
	_check(squad.confirm_perch_order() and robot.transitioning, "Robot 2 should start climbing.")
	_advance(0.3)
	_check(robot.transitioning, "Robot 2 should still be climbing.")
	_check(squad.select_slot(0) and squad.active_slot == 0, "Selection should change during an ascent.")
	_check(squad.select_slot(1) and squad.select_slot(2) and squad.active_slot == 2, "Every slot should stay selectable.")
	var third_before := robots[2].global_position
	squad.screen_input = Vector2(0, -1)
	_advance(0.2)
	_check(robots[2].global_position.distance_to(third_before) > 0.5, "The new active robot should move.")
	_check(robot.transitioning, "Robot 2 should be unaffected by its siblings' movement.")
	squad.screen_input = Vector2.ZERO
	_advance(1.5)
	_check(robot.posted and robot.is_elevated() and robot.global_position.distance_to(EAST_SLOT) < 0.01,
			"Robot 2 should settle on the east perch.")
	_check(squad.select_slot(1), "A posted robot can be selected.")
	squad.select_slot(2)


func _test_posted_robot_ignores_squad() -> void:
	var before := [robots[0].global_position, robots[1].global_position]
	await _place(robots[2], Vector3(0, 0, 9))
	squad.toggle_squad_mode()
	squad.screen_input = Vector2(1, 0)
	var third_before := robots[2].global_position
	_advance(0.5)
	_check(robots[0].global_position == before[0] and robots[1].global_position == before[1],
			"Squad movement should never drag a posted or perched robot.")
	_check(robots[2].global_position.distance_to(third_before) > 1.5, "The free robot should follow squad input.")
	_check(squad.command_dash() == 1, "Squad dash should skip posted robots.")
	_advance(0.5)
	squad.screen_input = Vector2.ZERO
	_check(robots[0].global_position == before[0] and robots[1].global_position == before[1], "A squad dash should not move posted robots.")
	_advance(1.6)
	squad.toggle_squad_mode()


func _test_duplicate_orders() -> void:
	# Robot 3 (mobile) may not take either occupied perch; the reservation is exclusive.
	squad.select_slot(2)
	_aim_at(WEST_SLOT)
	_check(squad.perch_under_cursor() == west and not squad.begin_perch_order(), "An occupied perch should refuse an order.")
	_aim_at(EAST_SLOT)
	_check(not squad.begin_perch_order(), "The second occupied perch should refuse an order too.")
	_check(not west.reserve(robots[2]) and west.reserved_by == robots[0], "The perch should refuse a second reservation.")
	west.release(robots[2])
	_check(west.reserved_by == robots[0], "Only the holder can release a perch.")
	_check(west.reserve(robots[0]), "The holder may reserve again without changing anything.")
	_check(not robots[2].begin_ascent(west, Vector3.RIGHT) and robots[2].is_mobile(), "An unreserved ascent should be rejected.")


func _test_second_perch() -> void:
	_check(west.reserved_by == robots[0] and east.reserved_by == robots[1], "Both perches should hold their own robot.")
	preview.refresh()
	_check(preview.post_cones[0].visible and preview.post_cones[1].visible and not preview.post_cones[2].visible,
			"Only the two posted robots should show cones.")
	_check(absf(preview.post_cones[1].global_position.y - 2.05) < 0.01 and absf(preview.post_cones[1].global_position.x - 2.0) < 0.001,
			"The second cone should sit on the east perch.")
	_check(_forward(preview.post_cones[1]).distance_to(Vector3.LEFT) < 0.01, "The second cone should face its own direction.")
	_check(absf(robots[0].global_position.y - 2.0) < 0.001 and absf(robots[1].global_position.y - 2.0) < 0.001, "Both robots should be at perch height.")
	_check(absf(robots[2].global_position.y) < 0.001, "The free robot stays on the ground.")


func _test_recall_from_perches() -> void:
	# Recall in squad mode, from the perch: the active robot descends to the marked ground landing.
	squad.toggle_squad_mode()
	squad.select_slot(0)
	var robot := robots[0]
	_check(squad.command_recall(), "R should recall a perched robot in squad mode.")
	_check(robot.transitioning and not robot.posted and robot.post_direction == Vector3.ZERO, "The robot should be descending.")
	_check(west.reserved_by == robot, "The perch stays reserved during descent.")
	_check(not squad.command_post() and squad.command_dash() == 1 and not robot.is_dashing(),
			"A descending robot cannot post or dash (the squad dash goes to the free robot).")
	_check(not squad.command_recall(), "A descending robot cannot be recalled again.")
	_aim_at(WEST_SLOT)
	_check(not squad.begin_perch_order(), "The perch stays closed to orders until the descent finishes.")
	preview.refresh()
	_check(not preview.post_cones[0].visible, "The post cone should clear when the descent starts.")
	var steps := 0
	while robot.transitioning and steps < 300:
		_advance(STEP)
		steps += 1
	_check(robot.is_mobile() and not robot.posted and robot.perch == null, "The robot should be mobile after arrival.")
	_check(robot.global_position.distance_to(WEST_BASE) < 0.01, "The robot should land on the marked ground point (%s)." % robot.global_position)
	_check(west.is_free(), "The perch should be released when the descent finishes.")
	squad.toggle_squad_mode()
	# Overlapping orders: another order takes the perch between the preview and the confirmation.
	squad.select_slot(2)
	_aim_at(WEST_SLOT)
	_check(squad.begin_perch_order() and squad.pending_robot == robots[2], "Robot 3 should preview the freed west perch.")
	_check(west.reserve(robots[0]), "A rival order should be able to reserve the perch.")
	_check(not squad.confirm_perch_order() and robots[2].is_mobile() and west.reserved_by == robots[0],
			"A confirmation should fail when the perch was taken meanwhile.")
	_check(squad.pending_robot == null, "A failed confirmation should close the preview.")
	west.release(robots[0])
	# Recall from the east perch in solo mode, then the freed perch takes a new robot.
	squad.select_slot(1)
	_check(squad.command_recall(), "R should recall the east perch.")
	steps = 0
	while robots[1].transitioning and steps < 300:
		_advance(STEP)
		steps += 1
	_check(robots[1].is_mobile() and robots[1].global_position.distance_to(EAST_BASE) < 0.01, "Robot 2 should land at the east base (%s)." % robots[1].global_position)
	_check(east.is_free(), "The east perch should be free again.")
	squad.select_slot(0)
	_aim_at(EAST_SLOT)
	_check(squad.begin_perch_order() and squad.confirm_perch_order(), "A freed perch should take a new order.")
	_advance(2.5)
	_check(robot.is_elevated() and east.reserved_by == robot, "Robot 1 should now hold the east perch.")
	_check(squad.command_recall(), "Robot 1 should recall again.")
	_advance(2.0)
	_check(robot.is_mobile() and east.is_free(), "The east perch should free once more.")


func _test_input_actions() -> void:
	var robot := robots[0]
	squad.select_slot(0)
	await _place(robot, Vector3(0, 0, 9))
	_aim_at(Vector3(5, 0, 9))
	_press("post")
	_check(robot.posted and robot.post_direction.distance_to(Vector3.RIGHT) < 0.01, "The post action should post the robot.")
	_press("recall")
	_check(robot.is_mobile(), "The recall action should clear the post.")
	_aim_at(WEST_SLOT)
	_press("perch_order")
	_check(squad.pending_robot == robot, "The perch_order action should open the preview.")
	_press("order_cancel")
	_check(squad.pending_robot == null and west.is_free(), "The order_cancel action should close it.")
	_press("perch_order")
	_aim_at(WEST_SLOT + Vector3(4, 0, 0))
	_press("order_confirm")
	_check(west.reserved_by == robot and robot.transitioning, "The order_confirm action should confirm it.")
	_advance(2.0)
	_press("recall")
	_advance(2.0)
	_check(robot.is_mobile() and west.is_free(), "The robot should be back on the ground.")


# --- helpers -------------------------------------------------------------------------------------


# Put the cursor over a world point as the game camera sees it.
func _aim_at(world_point: Vector3) -> void:
	squad.cursor_screen = camera.unproject_position(world_point)


func _forward(node: Node3D) -> Vector3:
	return -node.global_basis.z


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	root.push_input(event)


func _place(robot: Robot, position: Vector3) -> void:
	robot.global_position = position
	robot.velocity = Vector3.ZERO
	await physics_frame


func _advance(seconds: float) -> void:
	for _i in int(round(seconds / STEP)):
		squad.step(STEP)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if failures == 0:
		print("High Ground posts test passed.")
	else:
		print("High Ground posts test failed with %d problem(s)." % failures)
	quit(1 if failures > 0 else 0)
