extends SceneTree

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(ProjectSettings.get_setting("application/config/name") == "Platform", "project name")
	_check(
		ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility",
		"Compatibility renderer"
	)
	var scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	_check(scene_path == "res://src/ui/title.tscn", "main scene is the title screen")
	var packed := load(scene_path) as PackedScene
	_check(packed != null, "main scene loads")
	if packed != null:
		var main := packed.instantiate()
		root.add_child(main)
		await process_frame
		_check(main.menu is TitleMenu, "the title has its menu")
		_check(main.camera is Camera3D, "the title has a camera")
		main.queue_free()
	var slice := load("res://src/level/outskirts.tscn") as PackedScene
	_check(slice != null, "the castle outskirts slice loads")
	if slice != null:
		var level := slice.instantiate()
		root.add_child(level)
		_check(level.get_node_or_null("SideCamera") is Camera3D, "the slice has a camera")
		await process_frame
		level.queue_free()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Smoke tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
