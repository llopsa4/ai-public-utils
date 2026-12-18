extends SceneTree
## Movement rules, stances, wall pressing, camera zones, first person and rebinding (S3).

const MAIN_SCENE := preload("res://src/main.tscn")
const Controls := preload("res://src/player/controls.gd")
const TEMP_CONTROLS := "user://player_test_controls.cfg"

var _failures: Array[String] = []
var _khai: CharacterBody3D
var _camera: Camera3D
var _fog: WorldEnvironment
var _world: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await process_frame
	_world = main.get_node("PixelDisplay/World")
	_khai = _world.get_node("Greybox/Khai")
	_camera = _khai.get_node("FollowCamera")
	_fog = _world.get_node("Greybox/Fog")
	await _frames(2)

	_test_controls()
	await _test_walking_speeds()
	await _test_stances()
	await _test_headroom()
	await _test_wall_pressing()
	await _test_camera_zones()
	await _test_camera_turn()
	await _test_first_person()
	_test_rebinding()
	await _test_controller()

	if _failures.is_empty():
		print("Red Earth player test passed.")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_controls() -> void:
	for action: String in Controls.DEFAULTS:
		_check(InputMap.has_action(action), "Action %s is not registered." % action)
	_check(Controls.binding_of("move_forward") == {"key": KEY_W}, "W is not forward by default.")
	_check(Controls.binding_of("quiet_walk") == {"key": KEY_SHIFT}, "Shift is not quiet walk.")
	_check(Controls.binding_of("cycle_stance") == {"key": KEY_CTRL}, "Ctrl is not the stance key.")
	_check(Controls.binding_of("toggle_first_person") == {"key": KEY_F}, "F is not first person.")


func _test_walking_speeds() -> void:
	var expected := {
		"stand": [3.4, 1.7, 7.0, 2.5],
		"crouch": [1.9, 1.0, 4.0, 1.5],
		"crawl": [0.9, 0.5, 2.0, 0.8],
	}
	_stop_all()
	await _set_stance_by_cycling("stand")
	for stance_name: String in ["stand", "crouch", "crawl"]:
		await _set_stance_by_cycling(stance_name)
		var numbers: Array = expected[stance_name]
		_place(Vector3(1.0, 0.0, 6.0), 0.0)
		Input.action_press("move_forward")
		await _frames(25)
		var speed := _horizontal_speed()
		_check(absf(speed - numbers[0]) < 0.05, "%s walks at %.2f, not %.2f." % [stance_name, speed, numbers[0]])
		_check(absf(_khai.noise_radius() - numbers[2]) < 0.01, "%s noise is %.2f." % [stance_name, _khai.noise_radius()])
		Input.action_press("quiet_walk")
		await _frames(40)
		speed = _horizontal_speed()
		_check(absf(speed - numbers[1]) < 0.05, "%s quiet walk is %.2f, not %.2f." % [stance_name, speed, numbers[1]])
		_check(absf(_khai.noise_radius() - numbers[3]) < 0.01, "%s quiet noise is %.2f." % [stance_name, _khai.noise_radius()])
		_stop_all()
		await _frames(30)
		_check(_horizontal_speed() < 0.05, "Khai does not stop when the keys are released.")
		_check(_khai.noise_radius() == 0.0, "A stationary Khai makes noise.")
	await _set_stance_by_cycling("stand")


func _test_stances() -> void:
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	await _set_stance_by_cycling("stand")
	var shape := _khai.get_node("Collision").shape as CapsuleShape3D
	_check(is_equal_approx(shape.height, 1.7), "Standing capsule is %.2f tall." % shape.height)
	await _press_once("cycle_stance")
	await _frames(3)
	_check(_khai.stance == "crouch" and is_equal_approx(shape.height, 1.1), "First Ctrl press does not crouch.")
	await _press_once("cycle_stance")
	await _frames(3)
	_check(_khai.stance == "crawl" and is_equal_approx(shape.height, 0.7), "Second Ctrl press does not crawl.")
	await _press_once("cycle_stance")
	await _frames(3)
	_check(_khai.stance == "stand" and is_equal_approx(shape.height, 1.7), "Third Ctrl press does not stand.")
	Input.action_press("cycle_stance")
	await _frames(10)
	_check(_khai.stance == "crouch", "Holding Ctrl changes the stance more than once.")
	_stop_all()
	await _frames(2)
	await _set_stance_by_cycling("stand")


func _test_headroom() -> void:
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	await _set_stance_by_cycling("crawl")
	var ceiling := StaticBody3D.new()
	var box := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(3.0, 0.2, 3.0)
	box.shape = box_shape
	ceiling.add_child(box)
	_world.add_child(ceiling)
	ceiling.global_position = Vector3(1.0, 1.4, 6.0)
	await _frames(2)
	await _press_once("cycle_stance")
	await _frames(3)
	_check(_khai.stance == "crouch", "Under a low ceiling Khai should rise to crouch, not %s." % _khai.stance)
	ceiling.global_position = Vector3(1.0, 1.0, 6.0)
	await _frames(2)
	await _set_stance_by_cycling("crawl")
	await _press_once("cycle_stance")
	await _frames(3)
	_check(_khai.stance == "crawl", "Khai rose into a ceiling that is %s." % _khai.stance)
	ceiling.queue_free()
	await _frames(2)
	await _set_stance_by_cycling("stand")


func _test_wall_pressing() -> void:
	_place(Vector3(-1.5, 0.0, -5.0), 0.0)
	_check(not _khai.wall_pressed, "Khai starts pressed against a wall.")
	Input.action_press("move_forward")
	await _frames(110)
	_check(_khai.wall_pressed, "Walking into the back wall does not press against it.")
	_check(_khai.wall_normal.distance_to(Vector3(0, 0, 1)) < 0.01, "Wall normal is %s." % _khai.wall_normal)
	_check(absf(_khai.global_position.z - (-9.0 + 0.3)) < 0.06, "Khai stops at z %.3f." % _khai.global_position.z)
	_check(absf(angle_difference(_khai.facing_yaw, PI)) < 0.1, "Khai does not turn his back to the wall.")

	Input.action_release("move_forward")
	Input.action_press("move_left")
	var before := _khai.global_position
	await _frames(30)
	_check(_khai.wall_pressed, "Sliding along the wall releases the press.")
	var slid := before.x - _khai.global_position.x
	_check(slid > 0.6 and slid < 1.0, "Khai slid %.2f m along the wall in 0.5 s." % slid)
	_check(absf(_khai.global_position.z - before.z) < 0.05, "Khai drifted off the wall.")

	Input.action_release("move_left")
	Input.action_press("move_back")
	await _frames(20)
	_check(not _khai.wall_pressed, "Walking away does not release the wall.")
	_stop_all()

	_place(Vector3(-1.5, 0.0, -5.0), 0.0)
	await _set_stance_by_cycling("crouch")
	Input.action_press("move_forward")
	await _frames(130)
	_check(_khai.wall_pressed, "A crouching Khai does not press against the wall.")
	_stop_all()
	await _set_stance_by_cycling("stand")


func _test_camera_zones() -> void:
	_place(Vector3(-1.8, 0.0, 3.1), 0.0)
	_camera.snap()
	await _frames(2)
	_check(_camera.zone_name == "jungle", "Open ground is zone %s." % _camera.zone_name)
	var jungle_tilt := float(_camera.blended["tilt_degrees"])
	var jungle_distance := float(_camera.blended["distance"])
	var jungle_height := _camera.global_position.y - _khai.global_position.y
	_check(_camera.global_position.z > _khai.global_position.z + 3.0, "The camera is not behind Khai.")
	_check((-_camera.global_transform.basis.z).z < -0.5, "The camera does not look ahead of Khai.")
	_check(_fog.environment.fog_depth_end == 31.0, "Jungle fog is not applied.")

	_khai.view_yaw = PI * 0.5
	_khai.facing_yaw = PI * 0.5
	_camera.snap()
	await _frames(2)
	_check(_camera.global_position.x > _khai.global_position.x + 3.0, "The camera does not follow a turn.")
	_check((-_camera.global_transform.basis.z).x < -0.5, "The camera does not face where Khai faces.")

	_place(Vector3(2.4, 0.0, -5.0), 0.0)
	_camera.snap()
	await _frames(2)
	_check(_camera.zone_name == "tunnel", "The tunnel is zone %s." % _camera.zone_name)
	_check(float(_camera.blended["tilt_degrees"]) < jungle_tilt, "The tunnel tilt is not lower.")
	_check(float(_camera.blended["distance"]) < jungle_distance, "The tunnel camera is not closer.")
	_check(_camera.global_position.y - _khai.global_position.y < jungle_height, "The tunnel camera is not lower.")
	_check(_fog.environment.fog_depth_end == 20.0, "Tunnel fog is not applied.")

	_place(Vector3(-1.8, 0.0, 3.1), 0.0)
	for step in 120:
		await physics_frame
		_camera.update_camera(1.0 / 60.0)
	_check(_camera.zone_name == "jungle", "The camera does not return to the jungle zone.")
	_check(absf(float(_camera.blended["tilt_degrees"]) - jungle_tilt) < 0.5, "The tilt does not blend back.")


func _test_camera_turn() -> void:
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	_camera.snap()
	# Walking and turning Khai never turns the camera.
	Input.action_press("move_right")
	await _frames(90)
	Input.action_release("move_right")
	_check(_khai.facing_yaw < -1.0, "Khai does not turn toward his walking direction.")
	_check(is_zero_approx(_khai.view_yaw), "The camera turned by itself to %.2f." % _khai.view_yaw)
	# It still follows his position.
	_camera.update_camera(1.0, true)
	_check(absf(_camera.global_position.x - _khai.global_position.x) < 0.5, "The camera does not follow Khai.")
	# The camera buttons turn it, to the right and back.
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	Input.action_press("camera_right")
	await _frames(30)
	Input.action_release("camera_right")
	var turned := float(_khai.view_yaw)
	_check(turned < -0.5, "The right camera button does not turn the camera right (%.2f)." % turned)
	await _frames(30)
	_check(is_equal_approx(_khai.view_yaw, turned), "The camera keeps turning after the button is released.")
	Input.action_press("camera_left")
	await _frames(30)
	Input.action_release("camera_left")
	_check(_khai.view_yaw > turned + 0.5, "The left camera button does not turn it back.")
	# Forward now runs along where the camera looks.
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	_khai.view_yaw = -PI * 0.5
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	_check(_khai.velocity.x > 1.0, "Forward does not follow the turned camera.")
	# The right stick turns the camera too.
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(20)
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	_check(_khai.view_yaw < -0.3 and is_zero_approx(_khai.facing_yaw), "The right stick does not turn the camera alone.")
	_stop_all()


func _test_first_person() -> void:
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	_check(not _khai.first_person, "Khai starts in first person.")
	await _press_once("toggle_first_person")
	await _frames(3)
	_check(_khai.first_person, "F does not switch to first person.")
	_check(not (_khai.get_node("Model") as Node3D).visible, "Khai's body shows in first person.")
	var eye := _khai.global_position.y + 1.55
	_check(absf(_camera.global_position.y - eye) < 0.02, "The first-person eye is at %.2f." % _camera.global_position.y)
	_check(is_equal_approx(_camera.fov, 75.0), "First-person field of view is %.1f." % _camera.fov)

	var yaw: float = _khai.facing_yaw
	_khai.apply_mouse_look(Vector2(100.0, 0.0))
	_check(_khai.facing_yaw < yaw, "Moving the mouse right does not turn Khai right.")
	_khai.apply_mouse_look(Vector2(0.0, -100000.0))
	_check(is_equal_approx(_khai.pitch, deg_to_rad(80.0)), "Looking up is not limited to 80 degrees.")
	_khai.apply_mouse_look(Vector2(0.0, 100000.0))
	_check(is_equal_approx(_khai.pitch, deg_to_rad(-80.0)), "Looking down is not limited to 80 degrees.")
	_khai.pitch = 0.0

	_khai.facing_yaw = PI * 0.5
	var start := _khai.global_position
	Input.action_press("move_forward")
	await _frames(30)
	_stop_all()
	var moved := _khai.global_position - start
	_check(moved.x < -1.0 and absf(moved.z) < 0.1, "First-person forward went %s." % moved)

	await _press_once("toggle_first_person")
	await _frames(3)
	_check(not _khai.first_person, "F does not return to the third-person view.")
	_check((_khai.get_node("Model") as Node3D).visible, "Khai's body stays hidden after leaving first person.")
	_check(_camera.global_position.y - _khai.global_position.y > 2.0, "The third-person camera is not elevated.")
	_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "The mouse stays captured in third person.")


func _test_rebinding() -> void:
	_check(Controls.rebind("move_forward", {"key": KEY_UP}), "Rebinding forward failed.")
	_check(Controls.binding_of("move_forward") == {"key": KEY_UP}, "Forward is not Up after rebinding.")
	_check(not Controls.rebind("not_an_action", {"key": KEY_Q}), "Unknown actions can be rebound.")
	_check(not Controls.rebind("move_back", {"axis": 1}), "A malformed binding was accepted.")
	_check(Controls.rebind("toggle_first_person", {"mouse": MOUSE_BUTTON_MIDDLE}), "Mouse rebinding failed.")
	_check(Controls.save(TEMP_CONTROLS) == OK, "Saving the bindings failed.")
	Controls.reset_to_defaults()
	_check(Controls.binding_of("move_forward") == {"key": KEY_W}, "Reset does not restore W.")
	_check(Controls.load_saved(TEMP_CONTROLS) == OK, "Loading the bindings failed.")
	_check(Controls.binding_of("move_forward") == {"key": KEY_UP}, "Saved forward binding is lost.")
	_check(
		Controls.binding_of("toggle_first_person") == {"mouse": MOUSE_BUTTON_MIDDLE},
		"Saved mouse binding is lost."
	)
	Controls.reset_to_defaults()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_CONTROLS))
	_check(Controls.load_saved("user://does_not_exist.cfg") == OK, "A missing file should keep the defaults.")
	_check(Controls.label_of("move_forward") == "W", "Label of forward is %s." % Controls.label_of("move_forward"))


func _test_controller() -> void:
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	Controls.rebind("move_forward", {"key": KEY_UP})
	_pad_axis(JOY_AXIS_LEFT_Y, -0.1)
	await _frames(8)
	_check(_horizontal_speed() < 0.01, "Centered left stick drifts.")
	_pad_axis(JOY_AXIS_LEFT_Y, -0.6)
	await _frames(22)
	_check(_horizontal_speed() > 0.5 and _horizontal_speed() < 3.3, "The rebound forward action lost analog movement.")
	_pad_button(JOY_BUTTON_LEFT_SHOULDER, true)
	_pad_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(22)
	_check(_khai.quiet and absf(_horizontal_speed() - 1.7) < 0.05, "L1 does not quiet-walk.")
	_pad_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	Controls.reset_to_defaults()

	_place(Vector3(-1.5, 0.0, -8.3), 0.0)
	_pad_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(28)
	_check(_khai.wall_pressed, "The stick does not press Khai against a wall.")
	_pad_axis(JOY_AXIS_LEFT_Y, 0.0)
	_place(Vector3(1.0, 0.0, 6.0), 0.0)
	_pad_button(JOY_BUTTON_X, true)
	await _frames(8)
	_check(_khai.stance == "crouch", "Holding X should cycle stance once.")
	_pad_button(JOY_BUTTON_X, false)
	_pad_button(JOY_BUTTON_Y, true)
	await _frames(3)
	_pad_button(JOY_BUTTON_Y, false)
	_check(_khai.first_person, "Y does not enter first person.")
	_pad_axis(JOY_AXIS_RIGHT_X, 0.1)
	await _frames(12)
	_check(is_zero_approx(_khai.facing_yaw), "Centered right stick drifts.")
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(25)
	_check(_khai.facing_yaw < -0.7, "The right stick does not turn the first-person view to the right.")
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(42)
	_check(is_equal_approx(_khai.pitch, deg_to_rad(80.0)), "The right stick bypasses the pitch limit.")
	_pad_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_pad_button(JOY_BUTTON_Y, true)
	await _frames(3)
	_pad_button(JOY_BUTTON_Y, false)
	_check(not _khai.first_person, "Y does not leave first person.")

	_place(Vector3(1.0, 0.0, 6.0), PI * 0.5)
	_camera.snap()
	_pad_axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _frames(3)
	_check(is_equal_approx(_khai.facing_yaw, PI * 0.5), "The right stick changes third-person facing without L2.")
	_pad_axis(JOY_AXIS_RIGHT_Y, 0.0)
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(3)
	_check(_khai.pad_aim_direction().is_equal_approx(Vector3.LEFT), "L2 does not start aiming from Khai's facing.")
	_pad_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(3)
	_check(_khai.pad_aim_direction().is_equal_approx(Vector3.FORWARD), "Right-stick aim is not camera-relative.")
	_pad_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(3)
	_check(_khai.pad_aim_direction().is_equal_approx(Vector3.FORWARD), "Centering the stick loses the aim direction.")
	_pad_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(3)
	_check(_khai.pad_aim_direction().is_zero_approx(), "Releasing L2 does not clear aim.")


func _pad_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _pad_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _place(position: Vector3, yaw: float) -> void:
	_stop_all()
	_khai.global_position = position
	_khai.velocity = Vector3.ZERO
	_khai.facing_yaw = yaw
	_khai.view_yaw = yaw
	_khai.set("wall_pressed", false)
	_khai.set("wall_normal", Vector3.ZERO)
	_khai.get_node("Model").rotation.y = yaw


func _set_stance_by_cycling(target: String) -> void:
	for attempt in 3:
		if _khai.stance == target:
			return
		await _press_once("cycle_stance")
		await _frames(3)
	_check(_khai.stance == target, "Could not reach stance %s." % target)


func _press_once(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)


func _stop_all() -> void:
	for action: String in Controls.DEFAULTS:
		Input.action_release(action)


func _horizontal_speed() -> float:
	return Vector3(_khai.velocity.x, 0.0, _khai.velocity.z).length()


func _frames(count: int) -> void:
	for step in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
