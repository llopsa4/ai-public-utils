extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main_scene.is_empty() or change_scene_to_file(main_scene) != OK:
		_fail("The project startup scene could not be loaded.")
		return

	await scene_changed
	await process_frame
	await process_frame
	var camera := root.get_camera_3d()
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		_fail("The startup arena needs an active orthographic camera.")
		return

	var floor: CollisionShape3D = current_scene.get_node("Floor/Collision")
	var floor_box := floor.shape as BoxShape3D
	if floor_box == null or floor_box.size.x != 76.0 or floor_box.size.z != 76.0:
		_fail("The arena floor should be 76 × 76 m.")
		return

	for marker_path: NodePath in [
		^"Perches/WestPerch/Landing", ^"Perches/WestPerch/Base",
		^"Perches/EastPerch/Landing", ^"Perches/EastPerch/Base",
		^"StarterSpawn",
	]:
		var marker := current_scene.get_node_or_null(marker_path) as Marker3D
		if marker == null:
			_fail("Missing marker at %s." % marker_path)
			return

	var squad: Squad = current_scene.get_node("Squad")
	var starter := squad.get_active_robot()
	if starter == null or not camera.is_position_in_frustum(starter.global_position):
		_fail("The camera should show the selected starter.")
		return
	var offset := camera.global_position - starter.global_position
	var recruit := squad.add_robot("rapid", Vector3(31, 0, -32))
	squad.select_slot(1)
	await process_frame
	await process_frame
	if camera.size != 26.0 or not camera.global_position.is_equal_approx(recruit.global_position + offset):
		_fail("The camera should follow a distant selection at the same zoom.")
		return
	recruit.global_position += Vector3(4, 2, 0)
	await process_frame
	await process_frame
	if not camera.global_position.is_equal_approx(recruit.global_position + offset):
		_fail("The camera should follow movement and elevation.")
		return
	squad.select_slot(0)
	await process_frame
	await process_frame
	if not camera.global_position.is_equal_approx(starter.global_position + offset):
		_fail("The camera should return to the starter when reselected.")
		return

	print("High Ground startup smoke passed.")
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
