extends "res://tests/slice_geometry_test.gd"
## Exercise a full mission plus checkpoint persistence through title, failure and Continue.

const Menu := preload("res://src/game/greybox_menu.gd")
const Storage := preload("res://src/save/slice_checkpoint.gd")

var _menu: Menu
var _mission: Node
var _save_path := "user://slice-test-%d.cfg" % OS.get_process_id()
var _capture_prefix := ""


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_capture_prefix = args[0]
		root.borderless = true
		root.size = Vector2i(1280, 800)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("Connected joypads: %s" % str(Input.get_connected_joypads()))
	change_scene_to_packed(LAUNCHER)
	await scene_changed
	_menu = current_scene.get_node("GreyboxMenu")
	_menu.checkpoint_path = _save_path
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 90
	await process_frame
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _pad_button(JOY_BUTTON_A, true)
	_check(paused and _menu.screen == Menu.Screen.BRIEFING, "Play slice should open the briefing.")
	await _pad_button(JOY_BUTTON_A, true)
	_check(paused and _menu.screen == Menu.Screen.BRIEFING, "Held A must not also confirm the briefing.")
	await _pad_button(JOY_BUTTON_A, false)
	await _press(JOY_BUTTON_B)
	_check(root.gui_get_focus_owner() == _menu._slice, "Backing out should return focus to the slice button.")
	await _press(JOY_BUTTON_A)
	await _capture("briefing")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _press(JOY_BUTTON_A)
	if _menu.mission == null:
		push_error("Begin did not start a mission.")
		quit(1)
		return
	await _bind_level()
	await _check_equipment()
	_check(Storage.read(_save_path).get("id") == "CP0", "Starting should save CP0.")
	level.get_node("Stealth/P1").kill()
	if not await _walk_ok("camp approach", [Vector3(1, 0, 1), Vector3(1, 0, -18)]):
		return
	var gate := Storage.read(_save_path)
	_check(gate.get("id") == "CP1" and gate.get("entry") == "gate", "Crossing the centre gate should save CP1 at the gate.")
	_check(gate.get("record", {}).get("kills", {}).get("vc") == 1, "The checkpoint should persist the first kill.")

	var guard := level.get_node("Stealth/P2")
	guard.fired.emit(guard, player.position)
	_check(player.get_node("Vitals").health < 100.0, "A guard shot should damage Khai.")
	guard.kill()
	player.get_node("Vitals").damage(100.0)
	_check(paused and _menu.screen == Menu.Screen.FAILED, "Lethal damage should open the failure screen.")
	await _press(JOY_BUTTON_A)
	await _bind_level()
	_check(player.position.distance_to(Vector3(1, 0, -16)) < 0.1, "Restart should restore the correct hedge entrance.")
	_check(level.get_node("KillRecord").total_kills() == 1, "Restart should roll back post-checkpoint kills.")
	_check(not level.get_node("Stealth/P1").is_active() and level.get_node("Stealth/P2").is_active(),
		"Restart should restore guard conditions consistently with the recorded kills.")

	if not await _walk_ok("camp", [Vector3(1, 0, -33), Vector3(8, 0, -33),
			Vector3(8, 0, -41), Vector3(18, 0, -45), Vector3(20, 0, -46)]):
		return
	await _interact(Vector3(20, -4, -48))
	for i in 4:
		await physics_frame
	_check(Storage.read(_save_path).get("id") == "CP2", "Reaching the landing should save CP2.")

	# Recreate the launcher to test disk-backed Continue rather than the in-memory restart.
	reload_current_scene()
	await scene_changed
	_menu = current_scene.get_node("GreyboxMenu")
	_menu.checkpoint_path = _save_path
	_menu._show_screen(Menu.Screen.TITLE)
	await process_frame
	_check(_menu._continue.visible, "The title should offer Continue for a valid save.")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == _menu._continue, "The D-pad should reach Continue.")
	await _press(JOY_BUTTON_A)
	await _bind_level()
	_check(player.position.distance_to(Vector3(20, -4, -48)) < 0.1, "Continue should load the landing.")
	player.get_node("Vitals").damage(52.0)
	if not await _walk_ok("landing ration", [Vector3(21.3, -4, -49.3), Vector3(20, -4, -49.3)]):
		return
	_check(is_equal_approx(player.get_node("Vitals").health, 83.0) and not level.get_node("Locations/R3").visible,
		"R3 should heal once and disappear.")
	await _pad_stance("crawl")
	if not await _walk_ok("crawl to the north branch", [Vector3(20, -4, -56), Vector3(20, -4, -62)]):
		return
	await _pad_stance("stand")
	if not await _walk_ok("north branch", [Vector3(20, -4, -72)]):
		return
	await _pad_stance("crawl")
	if not await _walk_ok("crawl duct", [Vector3(30, -4, -72), Vector3(30, -4, -78)]):
		return
	await _pad_stance("stand")
	if not await _walk_ok("rice store and unarmed exit", [Vector3(33, -4, -80),
			Vector3(34, -4, -81.2), Vector3(42, -4, -81.2), Vector3(42, -4, -84)]):
		return
	await _press(JOY_BUTTON_A)
	_check(not _mission.planted and absf(player.position.y + 4.0) < 0.1,
		"The far shaft should stay closed before planting.")
	if not await _walk_ok("return to the rice sacks", [Vector3(42, -4, -81.2),
			Vector3(34, -4, -81.2), Vector3(34, -4, -80)]):
		return

	await _check_radio()
	await _pad_stance("crawl")
	await _press(JOY_BUTTON_A)
	_check(is_zero_approx(_mission._plant_left), "Crawling must not start planting.")
	await _pad_stance("crouch")
	await _press(JOY_BUTTON_A)
	_check(player.locked and not _mission.planted, "Planting should hold Khai in place.")
	var limit := 150
	while not _mission.planted and limit > 0:
		await physics_frame
		limit -= 1
	_check(_mission.planted and not player.locked, "After the plant interval the objective should be complete.")
	_check(not Storage.read(_save_path).get("planted", true), "Planting must not overwrite CP2.")
	if not await _walk_ok("far shaft", [Vector3(34, -4, -81.2), Vector3(42, -4, -81.2), Vector3(42, -4, -84)]):
		return
	await _interact(Vector3(42, 0, -84))
	await create_timer(0.65).timeout
	_check(paused and _menu.screen == Menu.Screen.COMPLETE and "Kills   1" in _menu._details.text,
		"Reaching the far clearing should show the kill record and ending.")
	_check(root.gui_get_focus_owner() == _menu._secondary, "Completion should focus Quit to title.")
	await _capture("complete")
	await _pad_button(JOY_BUTTON_A, true)
	await _pad_button(JOY_BUTTON_A, true)
	_check(current_scene != null and current_scene.get_node("GreyboxMenu").screen == Menu.Screen.TITLE,
		"A returns to title without immediately starting another scene.")
	await _pad_button(JOY_BUTTON_A, false)
	_finish()


func _check_equipment() -> void:
	var equipment = player.get_node("Equipment")
	var rounds: int = equipment.ammo["pistol"]
	_check(rounds == 24 and player.pad_aim_direction().is_zero_approx(), "Held triggers must stay inactive after Begin.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await physics_frame
	await physics_frame
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await physics_frame
	await physics_frame
	var direction: Vector3 = player.pad_aim_direction()
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await physics_frame
	await physics_frame
	_check(direction.x > 0.9 and player.pad_aim_direction().is_equal_approx(direction),
		"Third-person aim must hold the stick's last direction.")
	await _capture("aim")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await physics_frame
	await physics_frame
	_check(equipment.ammo["pistol"] == rounds - 1, "R2 must use the selected gun when aimed.")
	await _press(JOY_BUTTON_START)
	await _press(JOY_BUTTON_B)
	await create_timer(0.5).timeout
	_check(equipment.ammo["pistol"] == rounds - 1 and player.pad_aim_direction().is_zero_approx(),
		"Held triggers must not activate after pause.")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _press(JOY_BUTTON_Y)
	_check(player.first_person, "Y must enter first-person view.")
	var yaw: float = player.facing_yaw
	_axis(JOY_AXIS_RIGHT_X, 0.55)
	await create_timer(0.12).timeout
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(not is_equal_approx(yaw, player.facing_yaw), "The right stick must look in first person without L2.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await physics_frame
	await physics_frame
	_check(not player.pad_aim_direction().is_zero_approx(), "L2 should also aim in first person.")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await physics_frame
	await physics_frame
	_check(equipment.ammo["pistol"] == rounds - 2, "R2 must also use the selected gun in first person.")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _press(JOY_BUTTON_Y)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(equipment.item() == "dart_pistol", "D-pad right should select the next item.")
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check(equipment.item() == "pistol", "D-pad left should select the previous item.")
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check(equipment.flashlight_on, "D-pad down should toggle the flashlight.")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(not current_scene.get_node("SensorScope").visible, "D-pad up should toggle the sensor.")
	await _press(JOY_BUTTON_DPAD_UP)

	var guard = level.get_node("Stealth/P1")
	var behind := player.position + Vector3(0, 0, -1.0)
	guard.position = behind - Vector3.UP * 4.0
	guard.facing_yaw = 0.0
	await _press(JOY_BUTTON_A)
	_check(guard.is_active(), "A should not take down a guard on the floor below.")
	guard.position = behind
	await _press(JOY_BUTTON_A)
	_check(not guard.is_active(), "A should knock out a guard from behind.")
	await create_timer(0.85).timeout
	guard.position = behind - Vector3.UP * 4.0
	await _press(JOY_BUTTON_A)
	_check(not equipment.drag.is_dragging(), "A should not drag a body on the floor below.")
	guard.position = behind
	await _press(JOY_BUTTON_A)
	_check(equipment.drag.is_dragging(), "A should drag a downed guard.")
	await _press(JOY_BUTTON_A)
	_check(not equipment.drag.is_dragging(), "A should drop a dragged guard.")


func _check_radio() -> void:
	var trigger = level.get_node("RiceStoreCall")
	_check(trigger.check(player.global_position), "The store should trigger the radio.")
	var radio := get_first_node_in_group("radio_call")
	if radio == null:
		return
	await _capture("radio")
	await _pad_button(JOY_BUTTON_A, true)
	await _pad_button(JOY_BUTTON_A, true)
	_check(radio.line_index == 0 and radio.line_done(), "Holding A should only finish the first line.")
	await _pad_button(JOY_BUTTON_A, false)
	await _press(JOY_BUTTON_A)
	_check(radio.line_index == 1, "A fresh A press should advance the radio.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var rounds: int = player.get_node("Equipment").ammo["pistol"]
	await _press(JOY_BUTTON_B)
	_check(not radio.active and not paused, "B should skip the radio and resume the slice.")
	_check(player.get_node("Equipment").ammo["pistol"] == rounds and player.pad_aim_direction().is_zero_approx(),
		"Held triggers must stay inactive after radio.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)


func _capture(label: String) -> void:
	if _capture_prefix.is_empty():
		return
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	_check(pixels.get_size() == Vector2i(1280, 800), "Expected a 1280 × 800 controller viewport.")
	_check(pixels.save_png("%s-%s.png" % [_capture_prefix, label]) == OK, "Could not capture %s." % label)


func _bind_level() -> void:
	level = current_scene.get_node("PixelDisplay/World/Slice")
	player = level.get_node("Khai")
	camera = player.get_node("FollowCamera")
	_mission = _menu.mission
	level.get_node("RiceStoreCall").set_physics_process(false)
	for guard: Node in level.get_node("Stealth").get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	level.get_node("Stealth").footsteps_enabled = false
	await physics_frame


func _press(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		await _pad_button(button, pressed)


func _pad_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame
	await physics_frame
	await process_frame


func _pad_stance(target: String) -> void:
	for i in 3:
		if player.stance == target:
			break
		await _press(JOY_BUTTON_X)
	_check(player.stance == target, "X could not reach stance %s." % target)


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drive(stick: Vector2) -> void:
	_axis(JOY_AXIS_LEFT_X, stick.x)
	_axis(JOY_AXIS_LEFT_Y, stick.y)


func _walk_ok(label: String, points: Array[Vector3]) -> bool:
	var before := failures.size()
	await _walk(label, points)
	if failures.size() != before:
		_finish()
		return false
	return true


func _finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	for failure: String in failures:
		push_error(failure)
	if failures.is_empty():
		print("Red Earth S11 mission and checkpoint test passed.")
	quit(0 if failures.is_empty() else 1)
