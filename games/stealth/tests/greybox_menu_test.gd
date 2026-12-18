extends SceneTree

const Menu := preload("res://src/game/greybox_menu.gd")
const LAUNCHER := "res://src/game/launcher.tscn"

var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file(LAUNCHER)
	await scene_changed
	var menu: Menu = current_scene.get_node("GreyboxMenu")
	var khai := current_scene.get_node("PixelDisplay/World/Greybox/Khai")
	var scope: Control = current_scene.get_node("SensorScope")
	_check(paused and _focus_label() == "Start", "The title opens with Start focused.")
	_check(not scope.visible, "The gameplay HUD appears on the title.")
	_axis(JOY_AXIS_LEFT_Y, 1.0)
	await process_frame
	_check(_focus_label() in ["Play slice", "New slice"], "The left stick reaches the slice launch option.")
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await process_frame
	await _button(JOY_BUTTON_DPAD_UP)
	_check(_focus_label() == "Start", "The D-pad returns focus to Start.")

	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _button(JOY_BUTTON_A)
	_check(not paused and menu.screen == Menu.Screen.PLAYING, "A starts the greybox.")
	_check(scope.visible, "Starting the greybox does not show the sensor.")
	await physics_frame
	await physics_frame
	_check(khai.pad_aim_direction().is_zero_approx(), "L2 held on the title starts aiming in the greybox.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await physics_frame
	await physics_frame
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await physics_frame
	await physics_frame
	_check(not khai.pad_aim_direction().is_zero_approx(), "A fresh L2 press should start aiming.")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _button(JOY_BUTTON_DPAD_UP)
	_check(not scope.visible, "D-pad up hides the sensor.")
	await _button(JOY_BUTTON_DPAD_UP)
	_check(scope.visible, "D-pad up shows the sensor again.")

	await _button(JOY_BUTTON_Y)
	await physics_frame
	_check(khai.first_person, "Y enters first person.")
	await _button(JOY_BUTTON_START)
	_check(paused and _focus_label() == "Resume", "Menu pauses and focuses Resume.")
	var yaw: float = khai.facing_yaw
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(40.0, 0.0)
	Input.parse_input_event(mouse)
	await process_frame
	_check(is_equal_approx(khai.facing_yaw, yaw), "Mouse motion changes the paused view.")
	await _button(JOY_BUTTON_B)
	_check(not paused and khai.first_person, "B resumes in the same camera mode.")
	await _button(JOY_BUTTON_START)
	await _button(JOY_BUTTON_DPAD_DOWN)
	_check(_focus_label() == "Quit to title", "The pad reaches Quit to title.")
	await _button(JOY_BUTTON_A)
	_check(paused and _focus_label() == "Start", "A returns to the title with Start focused.")

	await _button(JOY_BUTTON_DPAD_DOWN)
	_check(_focus_label() in ["Play slice", "New slice"], "The pad reaches the slice launch option after returning to the title.")
	await _button(JOY_BUTTON_DPAD_DOWN)
	if _focus_label() == "Continue":
		await _button(JOY_BUTTON_DPAD_DOWN)
	_check(_focus_label() == "Quit", "The pad reaches Quit after returning to the title.")
	if not failures.is_empty():
		for failure in failures:
			push_error(failure)
		quit(1)
		return
	_verify_quit.call_deferred()


func _verify_quit() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = pressed
		root.push_input(event)
	print("Red Earth controller menu test passed.")
	process_frame.connect(_fail_quit, CONNECT_ONE_SHOT)


func _fail_quit() -> void:
	push_error("A did not quit the game from the title.")
	quit(1)


func _button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await physics_frame
	await process_frame


func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _focus_label() -> String:
	var focused := root.gui_get_focus_owner() as Button
	return focused.text if focused != null else ""


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
