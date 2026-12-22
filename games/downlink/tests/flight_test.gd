extends SceneTree
## D3: leader flight, dash, collision, bounds, aim and the named input actions. Headless.

const Controls := preload("res://src/input/controls.gd")
const Cursor := preload("res://src/input/cursor.gd")
const TEMP_BINDINGS := "user://flight_test_controls.cfg"

var ship: CharacterBody3D
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/main.tscn") != OK:
		_fail("Could not load the main scene.")
		_finish()
		return
	await scene_changed
	current_scene.get_node("Briefing").free()  # the opening briefing would pause the room
	ship = current_scene.get_node("RoomViewport/CanyonRoom/Leader")
	# The flight is tested alone: the enemy fighters would shoot the leader down.
	current_scene.get_node("RoomViewport/CanyonRoom/Enemies").free()
	var pilot: Node = ship.get_node("Pilot")

	_test_cursor_mapping()
	_test_controls()
	await _test_pilot_reads_actions(pilot)
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	await _test_screen_directions()
	await _test_inertia()
	await _test_dash()
	await _test_rock_collision()
	await _test_bounds()
	await _test_turning()
	_finish()


# --- input ---------------------------------------------------------------------------------------

func _test_cursor_mapping() -> void:
	# 1920×1080 window showing a 640×360 viewport: scale 3, no bars.
	_check(Cursor.viewport_point(Vector2(960, 540), Vector2(1920, 1080), Vector2(640, 360))
		.is_equal_approx(Vector2(320, 180)), "cursor maps the window center to the viewport center")
	# 1920×1200 window: scale 3, 60-pixel bars top and bottom.
	_check(Cursor.viewport_point(Vector2(0, 60), Vector2(1920, 1200), Vector2(640, 360))
		.is_equal_approx(Vector2.ZERO), "cursor accounts for letterbox bars")


func _test_controls() -> void:
	Controls.reset(TEMP_BINDINGS)
	for action: String in Controls.defaults():
		_check(InputMap.has_action(action), "action %s exists" % action)
	var shift := InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	_check(Controls.rebind("dash", [shift], TEMP_BINDINGS) == OK, "dash can be rebound")
	Controls.install(TEMP_BINDINGS)  # simulates a restart: defaults, then saved overrides
	var events := InputMap.action_get_events("dash")
	_check(events.size() == 1 and events[0] is InputEventKey \
		and events[0].physical_keycode == KEY_SHIFT, "a rebinding survives a reload")
	Controls.reset(TEMP_BINDINGS)
	events = InputMap.action_get_events("dash")
	_check(events.size() == 1 and events[0].physical_keycode == KEY_SPACE, "reset restores Space")


func _test_pilot_reads_actions(pilot: Node) -> void:
	_reset_ship(Vector3.ZERO)
	Input.action_press("move_right")
	await physics_frame
	await physics_frame
	_check(ship.move_input.is_equal_approx(Vector2.RIGHT), "the pilot turns move_right into stick right")
	Input.action_release("move_right")
	Input.action_press("dash")
	await physics_frame
	await physics_frame
	Input.action_release("dash")
	_check(ship.is_dashing() or not ship.dash_ready(), "the pilot turns the dash action into a dash")
	await _frames(60)


# --- flight --------------------------------------------------------------------------------------

func _test_screen_directions() -> void:
	var camera := ship.get_viewport().get_camera_3d()
	var screen_up := Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	var screen_right := Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
	_reset_ship(Vector3.ZERO)
	ship.move_input = Vector2.UP
	await _seconds(0.5)
	var moved := ship.global_position - Vector3(0, ship.global_position.y, 0)
	_check(moved.normalized().dot(screen_up) > 0.99, "W flies up the screen")
	_reset_ship(Vector3.ZERO)
	ship.move_input = Vector2.RIGHT
	await _seconds(0.5)
	moved = ship.global_position - Vector3(0, ship.global_position.y, 0)
	_check(moved.normalized().dot(screen_right) > 0.99, "D flies right on the screen")
	_check(absf(ship.global_position.y - ship.settings["hover_height"]) < 0.001, "the ship holds its hover height")


func _test_inertia() -> void:
	var max_speed: float = ship.settings["max_speed"]
	_reset_ship(ship.ground_direction(Vector2.RIGHT) * 2.5)
	ship.move_input = Vector2.LEFT  # the clearest lane from the start
	await physics_frame
	_check(ship.velocity.length() < max_speed * 0.5, "the ship accelerates rather than jumping to full speed")
	await _seconds(0.45)
	_check(absf(ship.velocity.length() - max_speed) < 0.01, "the ship reaches and holds its top speed")
	ship.move_input = Vector2.ZERO
	await physics_frame
	_check(ship.velocity.length() > max_speed * 0.5, "the ship drifts after the keys are released")
	await _seconds(max_speed / float(ship.settings["deceleration"]) + 0.1)
	_check(ship.velocity.length() < 0.01, "the drift settles to a stop")


func _test_dash() -> void:
	var dash: Dictionary = ship.settings["dash"]
	_reset_ship(_open_point())
	ship.move_input = Vector2.ZERO
	var start := ship.global_position
	ship.request_dash()
	await physics_frame
	_check(ship.is_dashing() and ship.is_invulnerable(), "a dash starts and grants invulnerability")
	await _seconds(dash["duration"])
	var dash_distance := ship.global_position.distance_to(start)
	_check(dash_distance > float(dash["speed"]) * float(dash["duration"]) * 0.8,
		"a dash from rest covers its full distance along the nose")
	_check(ship.velocity.length() <= float(ship.settings["max_speed"]) + 0.01,
		"the ship leaves the dash at no more than top speed")
	await _seconds(float(dash["invulnerable"]) - float(dash["duration"]) + 2.0 / Engine.physics_ticks_per_second)
	_check(not ship.is_invulnerable(), "invulnerability ends after its window")

	# A press well before the cooldown ends is dropped; one within the input buffer is kept.
	_check(not ship.dash_ready(), "the dash is on cooldown")
	ship.request_dash()
	await _seconds(float(dash["input_buffer"]) + 0.05)
	_check(not ship.is_dashing(), "an early press during the cooldown is ignored")
	while not ship.dash_ready():
		await physics_frame
	var waited_from := ship.global_position
	ship.request_dash()
	await physics_frame
	_check(ship.is_dashing(), "the dash works again once the cooldown ends")
	await _seconds(0.5)
	_check(ship.global_position.distance_to(waited_from) > 1.0, "the second dash moved the ship")

	_reset_ship(_open_point())
	while not ship.dash_ready():
		await physics_frame
	ship.request_dash()
	await physics_frame
	_check(ship.is_dashing(), "a ready dash starts")
	await _seconds(float(dash["cooldown"]) - float(dash["input_buffer"]) * 0.5)
	_check(not ship.dash_ready(), "the cooldown has not quite ended")
	ship.request_dash()  # buffered: pressed just before the cooldown ends
	await _seconds(float(dash["input_buffer"]))
	_check(ship.is_dashing(), "a press just before the cooldown ends is buffered into a dash")
	await _seconds(1.0)


func _test_rock_collision() -> void:
	var rock: Node3D = current_scene.get_node("RoomViewport/CanyonRoom/Cover/EastCover")
	var rock_ground := Vector3(rock.global_position.x, 0, rock.global_position.z)
	# Approach square-on to the rock's face so the ship cannot slide around a corner.
	var direction := Vector3(rock.global_basis.x.x, 0, rock.global_basis.x.z).normalized()
	for dashing in [false, true]:
		_reset_ship(rock_ground - direction * 5.0)
		ship.move_input = _stick_for(direction)
		await _seconds(0.3)
		if dashing:
			while not ship.dash_ready():
				await physics_frame
			ship.request_dash()
		await _seconds(1.2)
		var ground := Vector3(ship.global_position.x, 0, ship.global_position.z)
		var past_center := (ground - rock_ground).dot(direction)
		_check(past_center < -0.5, "the ship %s stops at the rock instead of passing through" \
			% ("dashing" if dashing else "flying"))
	ship.move_input = Vector2.ZERO
	await _seconds(0.5)


func _test_bounds() -> void:
	# Rocks off, so only the room bounds can stop the ship.
	var rocks := current_scene.get_node("RoomViewport/CanyonRoom/Cover").get_children()
	for rock: StaticBody3D in rocks:
		rock.collision_layer = 0
	for stick in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_reset_ship(Vector3.ZERO)
		ship.move_input = stick
		await _seconds(4.0)
		var camera := ship.get_viewport().get_camera_3d()
		var on_screen := camera.unproject_position(ship.global_position)
		var size := Vector2(ship.get_viewport().size)
		var inside := on_screen.x > 0 and on_screen.y > 0 and on_screen.x < size.x and on_screen.y < size.y
		var travelled := Vector2(ship.global_position.x, ship.global_position.z).length()
		_check(inside and travelled > 8.0, "flying %s stops at the room edge, on screen" % stick)
	for rock: StaticBody3D in rocks:
		rock.collision_layer = 1
	ship.move_input = Vector2.ZERO


func _test_turning() -> void:
	_reset_ship(_open_point())
	var rate := float(ship.settings["turn_rate_degrees"])
	_check(is_equal_approx(rate, 180.0), "the nose turns at 180 degrees per second")
	# Facing -Z at the start. Hold a key straight opposite (a half turn): fully turned in 1 second.
	var back: Vector3 = ship.facing() * -1.0
	ship.move_input = _stick_for(back)
	await _seconds(0.5)
	var halfway: float = ship.facing().dot(back)
	_check(halfway > -0.2 and halfway < 0.2, "turning is gradual: a quarter turn after half a second (dot %.2f)" % halfway)
	await _seconds(0.55)
	_check(ship.facing().dot(back) > 0.999, "a half turn is complete after one second (dot %.4f)" % ship.facing().dot(back))
	# A different key turns the nose to the new direction, by the short way, within a second.
	var sideways: Vector3 = ship.ground_direction(Vector2.RIGHT)
	ship.move_input = Vector2.RIGHT
	await _seconds(1.05)
	_check(ship.facing().dot(sideways) > 0.999, "pressing a new direction points the nose there within a second")
	# With no key held the nose keeps its heading.
	ship.move_input = Vector2.ZERO
	await _seconds(0.5)
	_check(ship.facing().dot(sideways) > 0.999, "with no key held the nose keeps its heading")


# --- helpers -------------------------------------------------------------------------------------

## A spot clear of the rocks, in front of the start, used by tests that need room to move.
func _open_point() -> Vector3:
	return Vector3(2.5, 0, 2.5)


func _reset_ship(ground: Vector3) -> void:
	ship.global_position = Vector3(ground.x, ship.settings["hover_height"], ground.z)
	ship.velocity = Vector3.ZERO
	ship.move_input = Vector2.ZERO
	ship.rotation = Vector3.ZERO


## The screen stick that flies in a ground direction.
func _stick_for(direction: Vector3) -> Vector2:
	var right: Vector3 = ship.ground_direction(Vector2.RIGHT)
	var up: Vector3 = ship.ground_direction(Vector2.UP)
	return Vector2(direction.dot(right), -direction.dot(up)).normalized()


func _seconds(seconds: float) -> void:
	await _frames(ceili(seconds * Engine.physics_ticks_per_second))


func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("  ok   ", label)
	else:
		failures += 1
		push_error("FAIL " + label)


func _fail(message: String) -> void:
	failures += 1
	push_error(message)


func _finish() -> void:
	if FileAccess.file_exists(TEMP_BINDINGS):
		DirAccess.remove_absolute(TEMP_BINDINGS)
	if failures == 0:
		print("Downlink flight test passed.")
		quit()
	else:
		push_error("Downlink flight test: %d failure(s)." % failures)
		quit(1)
