extends SceneTree
## Headless check: the main scene starts and the render-scale setting works.

const Settings := preload("res://src/settings.gd")
const TEMP := "user://smoke_settings.cfg"

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(main)
	await process_frame
	check(main.is_node_ready(), "main scene is ready")
	check(root.scaling_3d_scale == main.settings.render_scale, "main applies the saved render scale")

	for scale in Settings.RENDER_SCALES:
		var written := Settings.new()
		written.render_scale = scale
		check(written.save_to(TEMP) == OK, "save %s" % scale)
		var read := Settings.new()
		read.load_from(TEMP)
		read.apply(root)
		check(read.render_scale == scale, "load %s" % scale)
		check(is_equal_approx(root.scaling_3d_scale, scale), "apply %s" % scale)

	for bad: Variant in [0.1, "half"]:
		var config := ConfigFile.new()
		config.set_value("video", "render_scale", bad)
		config.save(TEMP)
		var read := Settings.new()
		read.load_from(TEMP)
		check(read.render_scale == 1.0, "unsupported value %s falls back to 100%%" % str(bad))

	DirAccess.remove_absolute(TEMP)
	var missing := Settings.new()
	missing.load_from(TEMP)
	check(missing.render_scale == 1.0, "missing file gives 100%")

	print("smoke_test: %s" % ("OK" if failures == 0 else "%d failed" % failures))
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + what)
