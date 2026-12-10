extends Control


func _ready() -> void:
	var renderer := RenderingServer.get_current_rendering_method()
	var adapter := RenderingServer.get_video_adapter_name()
	$Status.text += "\nRenderer: %s\nGPU: %s" % [renderer, adapter]
	print("READY renderer=%s adapter=%s" % [renderer, adapter])

	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		return
	if arguments.size() != 1 or DisplayServer.get_name() == "headless":
		push_error("Pass one PNG output path to a graphical run.")
		get_tree().quit(1)
		return

	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(arguments[0])
	if result != OK:
		push_error("Could not save fixture capture: %s" % error_string(result))
	get_tree().quit(result)
