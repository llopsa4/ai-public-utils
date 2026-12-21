extends SceneTree
## godot.cmd --headless --path . --script res://tests/rig_preview_test.gd -- --rig-preview


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/arena/arena.tscn") != OK:
		_fail("The arena did not load.")
		return
	await scene_changed
	await physics_frame
	var squad: Squad = current_scene.get_node("Squad")
	squad.set_physics_process(false)
	var trike := squad.get_robot(0)
	var interceptor := squad.get_robot(1)
	var chassis := trike.find_child("ScrapChassis", true, false) as Node3D
	if chassis == null or interceptor == null:
		_fail("Launch this test with -- --rig-preview to load both chassis.")
		return

	trike.step(0.12)
	if not _is_planted(chassis, trike):
		_fail("The idle trike should stay planted on its wheels.")
		return

	trike.set_move_direction(Vector3.RIGHT)
	var before := trike.global_position
	trike.step(0.08)
	if trike.global_position.is_equal_approx(before) or not _is_planted(chassis, trike):
		_fail("The trike should move with its wheels planted during normal driving.")
		return

	if not trike.try_dash(Vector3.RIGHT):
		_fail("The trike should be able to boost.")
		return
	trike.step(0.08)
	if not _is_planted(chassis, trike):
		_fail("The trike should stay level on its wheels while boosting on the floor.")
		return

	var perch: Perch = current_scene.get_node("Perches/WestPerch")
	if not squad.begin_perch_order(perch) or not squad.confirm_perch_order():
		_fail("The trike should accept a perch order.")
		return
	trike.step(0.2)
	if chassis.global_position.y <= 0.1:
		_fail("The trike chassis should rise with the robot during a perch boost.")
		return
	for _tick in 180:
		trike.step(1.0 / 60.0)
	if not trike.is_elevated() or not _is_planted(chassis, trike):
		_fail("The trike should settle level on its wheels on the perch.")
		return
	if not squad.command_recall():
		_fail("The trike should accept recall.")
		return
	for _tick in 180:
		trike.step(1.0 / 60.0)
	if not trike.is_mobile() or not _is_planted(chassis, trike):
		_fail("The trike should be planted on the floor after recall.")
		return

	var interceptor_model := interceptor.find_child("ScrapChassis", true, false) as Node3D
	var hover_root := interceptor.get_node("Visual") as Node3D
	interceptor.step(0.12)
	if interceptor_model == null or not interceptor_model.global_position.is_equal_approx(hover_root.global_position):
		_fail("The interceptor should still follow the hover pose.")
		return

	var camera := root.get_camera_3d()
	var lineup_position := camera.global_position
	var camera_key := InputEventKey.new()
	camera_key.physical_keycode = KEY_C
	camera_key.pressed = true
	squad.select_slot(1)
	Input.parse_input_event(camera_key)
	await process_frame
	await process_frame
	if camera.size != 26.0 or not camera.is_position_in_frustum(interceptor.global_position):
		_fail("C should switch the preview to the selected-robot camera.")
		return
	Input.parse_input_event(camera_key)
	await process_frame
	await process_frame
	if camera.size != 7.0 or not camera.global_position.is_equal_approx(lineup_position):
		_fail("C should return to the fixed close-up.")
		return
	print("Rig preview grounded trike test passed.")
	quit()


func _is_planted(chassis: Node3D, robot: Robot) -> bool:
	return is_equal_approx(chassis.global_position.y, robot.global_position.y) \
		and chassis.global_basis.y.is_equal_approx(Vector3.UP)


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
