extends SceneTree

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

	if DisplayServer.get_name() == "headless":
		print("Downlink headless render test passed.")
		quit()
		return

	var arguments := OS.get_cmdline_user_args()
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
		if root.get_texture().get_image().save_png(arguments[0].path_join(filename)) != OK:
			_fail("Could not save " + filename)
			return

	if not within_budget:
		_fail("One or more comparison resolutions exceeded the %.1f ms p99 budget." % FRAME_BUDGET_MS)
		return
	print("Downlink 1080p render test passed.")
	quit()


func _size_from(values: Array) -> Vector2i:
	return Vector2i(int(values[0]), int(values[1]))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
