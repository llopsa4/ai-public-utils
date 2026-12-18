extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main_scene.is_empty() or change_scene_to_file(main_scene) != OK:
		push_error("Downlink could not load its configured main scene.")
		quit(1)
		return

	await scene_changed
	var play_button := current_scene.get_node_or_null("%Primary") as Button
	if play_button == null or play_button.text != "Play":
		push_error("Downlink's main scene has no Play button.")
		quit(1)
		return
	play_button.pressed.emit()
	await scene_changed
	var room_viewport := current_scene.get_node_or_null("RoomViewport") as SubViewport
	if room_viewport == null or room_viewport.get_camera_3d() == null:
		push_error("Downlink's main scene has no active 3D camera.")
		quit(1)
		return

	print("Downlink smoke test passed.")
	quit()
