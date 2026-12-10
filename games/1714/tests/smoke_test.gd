extends SceneTree

var failures: PackedStringArray = []


func _initialize() -> void:
	_check(ProjectSettings.get_setting("application/config/name") == "1714", "project name")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "Compatibility renderer")
	var packed: PackedScene = load("res://src/main.tscn")
	_check(packed != null, "main scene loads")
	if packed != null:
		var main := packed.instantiate()
		_check(main.get_node_or_null("Camera3D") is Camera3D, "main scene has a camera")
		_check(main.get_node_or_null("FrontMap") != null, "main scene has the front map")
		main.free()
	if failures.is_empty():
		print("smoke_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
