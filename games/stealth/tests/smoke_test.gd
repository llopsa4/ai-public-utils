extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if scene_path.is_empty():
		_fail("The project has no main scene.")
		return

	var scene := load(scene_path) as PackedScene
	if scene == null:
		_fail("Could not load the main scene at %s." % scene_path)
		return

	var main := scene.instantiate()
	root.add_child(main)
	await process_frame

	var world := main.get_node_or_null("PixelDisplay/World") as SubViewport
	if world == null or world.get_camera_3d() == null:
		_fail("The main scene did not activate a 3D camera.")
		return

	print("Red Earth smoke test passed.")
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
