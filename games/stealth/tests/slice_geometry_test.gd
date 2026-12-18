extends SceneTree
## S10 traversal and render checks. S11 owns the objective and checkpoint tests.

const LEVEL := "res://src/levels/slice.tscn"
const LAUNCHER := preload("res://src/game/launcher.tscn")
const MOVE := [&"move_right", &"move_left", &"move_forward", &"move_back"]

var level: Node3D
var player: CharacterBody3D
var camera: Camera3D
var failures: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var launcher := LAUNCHER.instantiate()
	root.add_child(launcher)
	await process_frame
	var menu := launcher.get_node("GreyboxMenu")
	menu._mount_slice()
	menu._play()
	level = launcher.get_node_or_null("PixelDisplay/World/Slice")
	if level == null:
		push_error("The title could not start the slice.")
		quit(1)
		return
	player = level.get_node("Khai")
	camera = player.get_node("FollowCamera")
	level.get_node("RiceStoreCall").set_physics_process(false)
	await physics_frame
	await process_frame
	_check(level.get_node("Stealth").guards.size() == 8, "Eight guards must register.")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		await _benchmark(args[0])
	else:
		Engine.time_scale = 3.0
		Engine.physics_ticks_per_second = 90
		for guard: Node in level.get_node("Stealth").guards:
			guard.process_mode = Node.PROCESS_MODE_DISABLED
		level.get_node("Stealth").footsteps_enabled = false
		await _check_routes()
		if failures.is_empty():
			print("Red Earth slice traversal passed.")
	for failure: String in failures:
		push_error(failure)
	quit(0 if failures.is_empty() else 1)


func _check_routes() -> void:
	await _walk("centre gate", [Vector3(1, 0, 1), Vector3(1, 0, -18), Vector3(1, 0, -33),
		Vector3(8, 0, -33), Vector3(8, 0, -41), Vector3(18, 0, -45), Vector3(20, 0, -46)])
	await _place(Vector3(21, 0, -11))
	await _walk("east gap", [Vector3(24, 0, -12), Vector3(24, 0, -18),
		Vector3(26, 0, -27), Vector3(26, 0, -42), Vector3(20, 0, -46)])
	await _place(Vector3(-19, 0, -3.7))
	_stance("crawl")
	await _walk("culvert", [Vector3(-19, -1.2, -17), Vector3(-19, 0, -27)])
	await _walk("under the west hut", [Vector3(-19, 0, -28), Vector3(-11, 0, -28)])
	_stance("stand")
	await _walk("west camp", [Vector3(-11, 0, -41), Vector3(-4, 0, -44.4),
		Vector3(17, 0, -44.4), Vector3(20, 0, -46)])

	await _interact(Vector3(20, -4, -48))
	_check(camera.zone_name == "slice_tunnel", "The landing should use the tunnel camera.")
	await _walk("standing approach to crawl roof", [Vector3(20, -4, -51.45)])
	Input.action_press("move_forward")
	for i in 45:
		player.view_yaw = 0.0
		await physics_frame
	Input.action_release("move_forward")
	_check(player.position.z > -52.1, "The low approach must stop a standing Khai.")
	_stance("crawl")
	await _walk("crawl and junction", [Vector3(20, -4, -56), Vector3(20, -4, -60)])
	_stance("stand")
	await _walk("west branch and rest", [Vector3(20, -4, -62), Vector3(8, -4, -62),
		Vector3(8, -4, -78), Vector3(27.4, -4, -78), Vector3(27.4, -4, -80),
		Vector3(32, -4, -80)])
	_check(camera.zone_name == "slice_store", "The rice store camera must take priority.")
	await _place(Vector3(20, -4, -62))
	await _walk("north branch", [Vector3(20, -4, -72)])
	_stance("crawl")
	await _walk("duct to rice store", [Vector3(30, -4, -72), Vector3(30, -4, -78)])
	_stance("stand")
	await _walk("objective and exit", [Vector3(32, -4, -80), Vector3(34, -4, -80),
		Vector3(34, -4, -81.2), Vector3(42, -4, -81.2), Vector3(42, -4, -84)])
	await _interact(Vector3(42, 0, -84))
	await _place(Vector3(32, -4, -80))
	level.get_node("RiceStoreCall").set_physics_process(true)
	await physics_frame
	await process_frame
	var radio := get_first_node_in_group("radio_call")
	_check(paused and radio != null, "Entering the store must trigger the radio call.")
	if radio != null:
		radio.skip()
	_check(not paused, "Skipping the call must return to the slice.")


func _place(at: Vector3) -> void:
	player.position = at
	player.velocity = Vector3.ZERO
	player.wall_pressed = false
	for i in 3:
		await physics_frame
	camera.snap()


func _interact(expected: Vector3) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
	await process_frame
	_check(player.position.distance_to(expected) < 0.2, "Shaft should reach %s, got %s." % [expected, player.position])


func _stance(name: String) -> void:
	_check(player._set_stance(name), "Could not change stance to %s at %s." % [name, player.position])


func _walk(segment: String, waypoints: Array[Vector3]) -> void:
	for point: Vector3 in waypoints:
		var travelled := false
		var closest := INF
		var stalled := 0
		for i in 2200:
			var offset := point - player.position
			offset.y = 0
			if offset.length() < 0.10:
				travelled = true
				break
			if offset.length() < closest - 0.015:
				closest = offset.length()
				stalled = 0
			else:
				stalled += 1
				if stalled > 80:
					break
			var yaw: float = player.view_yaw
			var step := offset.normalized() * minf(1.0, offset.length() * 5.0)
			var right := step.dot(Vector3(cos(yaw), 0, -sin(yaw)))
			var forward := step.dot(Vector3(-sin(yaw), 0, -cos(yaw)))
			_drive(Vector2(right, -forward))
			await physics_frame
		_drive(Vector2.ZERO)
		if not travelled or absf(player.position.y - point.y) > 0.19:
			_check(false, "%s cannot reach %s. Stopped at %s." % [segment, point, player.position])
			return


func _drive(stick: Vector2) -> void:
	var strengths := [stick.x, -stick.x, -stick.y, stick.y]
	for action: int in MOVE.size():
		if strengths[action] > 0.001:
			Input.action_press(MOVE[action], strengths[action])
		else:
			Input.action_release(MOVE[action])


func _benchmark(capture_prefix: String) -> void:
	if DisplayServer.get_name() == "headless":
		_check(false, "The slice benchmark requires a display.")
		return
	if DisplayServer.screen_get_size() == Vector2i(1920, 1080):
		root.mode = Window.MODE_FULLSCREEN
	else:
		root.borderless = true
		root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print(RenderingServer.get_video_adapter_name())
	var views := {
		"approach": [Vector3(0, 0, 2), 0.0],
		"camp": [Vector3(10, 0, -28), -0.75],
		"tunnel": [Vector3(20, -4, -60.3), -0.75],
		"store": [Vector3(32, -4, -80), -1.57],
	}
	for id: String in views:
		await _place(views[id][0])
		player.view_yaw = views[id][1]
		camera.snap()
		for i in 180:
			await RenderingServer.frame_post_draw
		if root.size != Vector2i(1920, 1080):
			_check(false, "Expected 1920 × 1080, got %s." % root.size)
			return
		var samples := PackedFloat64Array()
		var previous := Time.get_ticks_usec()
		for i in 900:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			samples.append((now - previous) / 1000.0)
			previous = now
		samples.sort()
		var p99 := samples[ceili(samples.size() * 0.99) - 1]
		print("Slice %s at 1080p: median %.2f ms, p99 %.2f ms." % [id, samples[450], p99])
		_check(p99 <= 16.7, "%s exceeded the 16.7 ms frame budget." % id)
		var image := root.get_texture().get_image()
		_check(image.save_png("%s-%s.png" % [capture_prefix, id]) == OK, "Could not save %s capture." % id)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		print(message)
