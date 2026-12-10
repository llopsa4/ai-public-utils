extends SceneTree

const MAIN_SCENE := preload("res://src/main.tscn")
const WARMUP_FRAMES := 300
const SAMPLE_FRAMES := 1800
const FRAME_BUDGET_MS := 16.7


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main := MAIN_SCENE.instantiate()
	root.add_child(main)
	await process_frame

	var display: SubViewportContainer = main.get_node("PixelDisplay")
	var world: SubViewport = display.get_node("World")
	var fog: WorldEnvironment = world.get_node("Greybox/Fog")
	var shadow: MeshInstance3D = world.get_node("Greybox/Khai/Model/BlobShadow")
	var jungle_color := fog.environment.fog_light_color
	var jungle_end := fog.environment.fog_depth_end
	if (
		world.size != Vector2i(854, 480)
		or display.stretch
		or display.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST
		or not fog.environment.fog_enabled
		or fog.environment.fog_mode != Environment.FOG_MODE_DEPTH
		or not fog.apply_preset("tunnel")
		or fog.environment.fog_light_color.get_luminance() >= jungle_color.get_luminance()
		or fog.environment.fog_depth_end >= jungle_end
		or not fog.apply_preset("jungle")
		or not shadow.visible
	):
		push_error("Red Earth render setup failed.")
		quit(1)
		return

	var fit := minf(main.size.x / 854.0, main.size.y / 480.0)
	if not display.scale.is_equal_approx(Vector2(fit, fit)):
		push_error("The pixel display does not preserve the game image's aspect ratio.")
		quit(1)
		return

	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		await _capture_and_benchmark(args[0], fog, shadow)
		return

	print("Red Earth render test passed.")
	quit(0)


func _capture_and_benchmark(
	output_path: String, fog: WorldEnvironment, shadow: MeshInstance3D
) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The render benchmark needs a display.")
		quit(1)
		return

	root.mode = Window.MODE_FULLSCREEN
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for frame in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw

	if root.size != Vector2i(1920, 1080):
		push_error("The benchmark needs a 1920 × 1080 display. Got %s." % root.size)
		quit(1)
		return

	var samples := PackedFloat64Array()
	samples.resize(SAMPLE_FRAMES)
	var previous := Time.get_ticks_usec()
	for frame in SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples[frame] = (now - previous) / 1000.0
		previous = now

	samples.sort()
	var p99 := samples[ceili(SAMPLE_FRAMES * 0.99) - 1]
	print("Red Earth 1080p frame time over %d frames: median %.2f ms, p99 %.2f ms." % [
		SAMPLE_FRAMES, samples[SAMPLE_FRAMES / 2], p99
	])
	var capture := root.get_texture().get_image()
	var capture_error := capture.save_png(output_path)
	fog.environment.fog_enabled = false
	await RenderingServer.frame_post_draw
	var without_fog := root.get_texture().get_image()
	fog.environment.fog_enabled = true
	shadow.hide()
	await RenderingServer.frame_post_draw
	var without_shadow := root.get_texture().get_image()

	if (
		capture_error != OK
		or capture.get_size() != Vector2i(1920, 1080)
		or capture.get_data() == without_fog.get_data()
		or capture.get_data() == without_shadow.get_data()
		or p99 > FRAME_BUDGET_MS
	):
		push_error("Red Earth capture or frame budget check failed.")
		quit(1)
		return
	print("Red Earth render capture saved to " + output_path)
	quit(0)
