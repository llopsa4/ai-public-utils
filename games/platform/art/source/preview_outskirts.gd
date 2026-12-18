extends SceneTree
## Capture three clean views of the installed art using the game's side camera.

const SLICE := preload("res://src/level/outskirts.tscn")
const OUTPUT := "res://out/p24-installed"
const VIEWS := [
	["broken-rampart", Vector3(39.35, 0.9, 0.0), -0.34],
	["courtyard", Vector3(81.0, 0.9, 0.0), 0.70],
	["gatehouse", Vector3(114.1, 0.9, 0.0), 0.50],
]


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var demo := SLICE.instantiate()
	paused = true
	root.add_child(demo)
	var level := demo.get_node("Level") as Outskirts
	var hero := demo.get_node("Hero") as Player
	var camera := demo.get_node("SideCamera") as SideCamera
	var controller := demo.room_camera as RoomCamera
	for enemy: Enemy in level.enemies:
		enemy.hide()
	for overlay: Node in demo.find_children("*", "CanvasLayer", true, false):
		overlay.hide()
	var directory := ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		_fail("Could not create " + directory)
		return
	camera.make_current()
	await process_frame
	for view: Array in VIEWS:
		hero.position = view[1]
		hero.force_update_transform()
		controller.snap()
		camera.position.y += float(view[2])
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := directory.path_join(str(view[0]) + ".png")
		if image == null or image.is_empty() or image.save_png(path) != OK:
			_fail("Could not capture " + path)
			return
		print(path, " ", image.get_size())
	demo.free()
	quit()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
