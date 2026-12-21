extends SceneTree

const WindowCapture := preload("res://tests/window_capture.gd")
const Cursor := preload("res://src/input/cursor.gd")
const Console := preload("res://art/ui/console.gd")
const GlassSample := preload("res://tests/glass_sample.tscn")

const WARMUP_FRAMES := 300
const SAMPLE_FRAMES := 1800
const FRAME_BUDGET_MS := 16.7
const OUTPUT_SIZE := Vector2i(1920, 1080)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file("res://src/main.tscn") != OK:
		_fail("Could not load the canyon room.")
		return
	await scene_changed
	current_scene.get_node("Briefing").free()  # the opening briefing would pause the room

	var viewport: SubViewport = current_scene.get_node("RoomViewport")
	var image: TextureRect = current_scene.get_node("RoomImage")
	var camera := viewport.get_camera_3d()
	var sun: DirectionalLight3D = viewport.get_node("CanyonRoom/Sun")
	var ship: Node3D = viewport.get_node("CanyonRoom/Leader")
	# Freeze the flying ship (bob, banking, mouse aim) so frames differ only by what the test changes.
	ship.process_mode = Node.PROCESS_MODE_DISABLED
	var ship_meshes: Node3D = ship.get_node("Visual")
	var covers: Node3D = viewport.get_node("CanyonRoom/Cover")

	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_fail("The room needs an active orthographic camera.")
		return
	if image.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST or image.texture == null:
		_fail("The room image must display the viewport with nearest filtering.")
		return
	if not sun.shadow_enabled or ship.position.y <= 0.0 or covers.get_child_count() < 3:
		_fail("The room needs ground shadows, a hovering leader and several cover blocks.")
		return

	var settings: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/render.json")
	)
	var default_resolution := _size_from(settings["internal_resolution"])
	if viewport.size != default_resolution:
		_fail("The room did not start at the configured internal resolution.")
		return
	for candidate: Array in settings["comparison_resolutions"]:
		var resolution := _size_from(candidate)
		if resolution.x <= 0 or resolution.x * 9 != resolution.y * 16:
			_fail("Comparison resolutions must be positive and 16:9.")
			return
		current_scene.set_internal_resolution(resolution)
		if viewport.size != resolution:
			_fail("Could not set the comparison resolution %s." % resolution)
			return
	current_scene.set_internal_resolution(default_resolution)

	if root.content_scale_mode != Window.CONTENT_SCALE_MODE_CANVAS_ITEMS:
		_fail("The cockpit canvas must render at the window's output resolution.")
		return
	var deck_feed := Console.fit_rect(Vector2(1280, 800), Vector2(default_resolution))
	if deck_feed != Rect2(0, 40, 1280, 720) or not Cursor.viewport_point(
			Vector2(730, 322), Vector2(1280, 800), Vector2(default_resolution)
		).is_equal_approx(Vector2(365, 141)):
		_fail("The 16:10 window must preserve the full feed and map aim through its top bar.")
		return

	if DisplayServer.get_name() == "headless":
		print("Downlink headless render test passed.")
		quit()
		return

	var arguments := OS.get_cmdline_user_args()
	if arguments.size() == 2 and arguments[0] == "--cockpit":
		await _check_cockpit(viewport, camera, ship, arguments[1])
		return
	if arguments.size() != 1 or DirAccess.make_dir_recursive_absolute(arguments[0]) != OK:
		_fail("Pass a writable absolute capture directory after --.")
		return

	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	for frame in range(10):
		await RenderingServer.frame_post_draw
	if root.size != OUTPUT_SIZE:
		_fail("Expected a 1920×1080 drawable area, got %s." % root.size)
		return

	# Keep the materials and lighting fixed to isolate the leader's cast shadow.
	var with_shadow := viewport.get_texture().get_image().get_data()
	for mesh: MeshInstance3D in ship_meshes.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	await RenderingServer.frame_post_draw
	var without_shadow := viewport.get_texture().get_image().get_data()
	for mesh: MeshInstance3D in ship_meshes.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if with_shadow == without_shadow:
		_fail("The leader's cast shadow did not change any rendered pixels.")
		return

	var within_budget := true
	for candidate: Array in settings["comparison_resolutions"]:
		var resolution := _size_from(candidate)
		current_scene.set_internal_resolution(resolution)
		for frame in range(WARMUP_FRAMES):
			await RenderingServer.frame_post_draw

		var samples := PackedFloat64Array()
		samples.resize(SAMPLE_FRAMES)
		var previous_tick := Time.get_ticks_usec()
		for frame in range(SAMPLE_FRAMES):
			await RenderingServer.frame_post_draw
			var tick := Time.get_ticks_usec()
			samples[frame] = (tick - previous_tick) / 1000.0
			previous_tick = tick

		samples.sort()
		var median := (samples[SAMPLE_FRAMES / 2 - 1] + samples[SAMPLE_FRAMES / 2]) / 2.0
		var p99 := samples[ceili(SAMPLE_FRAMES * 0.99) - 1]
		print("%dx%d: median %.2f ms, p99 %.2f ms" % [resolution.x, resolution.y, median, p99])
		within_budget = within_budget and p99 <= FRAME_BUDGET_MS
		var filename := "canyon-%dx%d.png" % [resolution.x, resolution.y]
		if WindowCapture.save(root, arguments[0].path_join(filename)) != OK:
			_fail("Could not save " + filename)
			return

	if not within_budget:
		_fail("One or more comparison resolutions exceeded the %.1f ms p99 budget." % FRAME_BUDGET_MS)
		return
	print("Downlink 1080p render test passed.")
	quit()


func _check_cockpit(viewport: SubViewport, camera: Camera3D, ship: Node3D, output: String) -> void:
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Could not create the cockpit capture directory.")
		return
	var panel := GlassSample.instantiate() as PanelContainer
	current_scene.add_child(panel)
	panel.get_node("Stack/Resolution").text = "%d × %d source" % [viewport.size.x, viewport.size.y]
	var height := ship.global_position.y
	var plane := Plane(Vector3.UP, height)
	var aim_points := [Vector2(181, 111), Vector2(365, 141), Vector2(493, 242)]
	var world_anchors: Array[Vector3] = []
	for aim: Vector2 in aim_points:
		world_anchors.append(plane.intersects_ray(
			camera.project_ray_origin(aim), camera.project_ray_normal(aim)))

	root.borderless = true
	root.grab_focus()
	var deck := Vector2i(1280, 800)
	for output_size: Vector2i in [deck, OUTPUT_SIZE, deck]:
		root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN if output_size == OUTPUT_SIZE else Window.MODE_WINDOWED
		if output_size == deck:
			root.position = DisplayServer.screen_get_position(root.current_screen)
			root.size = deck
		for frame in range(10):
			await RenderingServer.frame_post_draw
		var draw_scale := 3 if output_size == OUTPUT_SIZE else 2
		var offset := Vector2(0, 40) if output_size == deck else Vector2.ZERO
		var output_frame := root.get_texture().get_image().get_size()
		if (root.size != output_size or viewport.size != Vector2i(640, 360)
				or output_frame != viewport.size * draw_scale):
			_fail("Unexpected drawable, canvas or feed size: %s, %s, %s." %
				[root.size, output_frame, viewport.size])
			return

		for index in range(aim_points.size()):
			var expected: Vector2 = aim_points[index]
			var pixel := offset + expected * draw_scale
			var global_pixel := root.position + Vector2i(pixel)
			DisplayServer.warp_mouse(global_pixel)
			for frame in range(3):
				await process_frame
			var point: Variant = Cursor.ground_point(camera, height)
			var projected := camera.unproject_position(world_anchors[index])
			if (point == null or DisplayServer.mouse_get_position() != global_pixel
					or not root.get_mouse_position().is_equal_approx(expected)
					or projected.distance_to(expected) > 0.01
					or camera.unproject_position(point).distance_to(expected) > 0.01):
				_fail("Pointer or camera projection drift at %s, drawable pixel %s." % [root.size, pixel])
				return
			print("%dx%d  pixel=%s  canvas=%s  aim=%s  camera=%s" %
				[output_size.x, output_size.y, pixel, root.get_mouse_position(),
					camera.unproject_position(point), projected])
		if Cursor._factor != draw_scale:
			_fail("The native reticle did not follow the drawable resize.")
			return
		var bars: Control = current_scene.get_node("EnemyBars")
		var hulls: Array = bars.bar_hulls()
		if hulls.is_empty():
			_fail("The room has no hostile HUD anchors to check.")
			return
		var max_bar_error := 0.0
		for hull: Node in hulls:
			var anchor: Vector3 = hull.body.global_position
			anchor.y += float(bars.settings["lift"])
			var expected_pixel := offset + camera.unproject_position(anchor) * draw_scale
			var bar: Rect2 = bars.bar_rect(hull, Vector2(output_size))
			var bottom_center := Vector2(bar.get_center().x, bar.end.y)
			var error := (bottom_center - expected_pixel).abs()
			max_bar_error = maxf(max_bar_error, maxf(error.x, error.y) / draw_scale)
		if max_bar_error > 1.01:
			_fail("The hostile HUD anchor drifted beyond its one-pixel snap.")
			return
		print("Hostile bar anchors: max %.2f feed pixels of snap across %d bars." %
			[max_bar_error, hulls.size()])
		var filename := "cockpit-%dx%d.png" % [output_size.x, output_size.y]
		await RenderingServer.frame_post_draw
		if WindowCapture.save(root, output.path_join(filename)) != OK:
			_fail("Could not save " + filename)
			return
		print("Captured drawable %s with canvas %s, feed %s, hotspot %s." %
			[root.size, output_frame, viewport.size, Cursor.hotspot(draw_scale)])
	print("Downlink cockpit resize and aiming checks passed.")
	quit()


func _size_from(values: Array) -> Vector2i:
	return Vector2i(int(values[0]), int(values[1]))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
