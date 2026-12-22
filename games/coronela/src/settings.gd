extends RefCounted
## Video settings kept in the user folder. The render scale shrinks only the 3D
## picture; the UI is always drawn at native resolution.

const PATH := "user://settings.cfg"
const RENDER_SCALES: Array[float] = [1.0, 0.75, 0.5]

var render_scale := 1.0


func load_from(path := PATH) -> void:
	var config := ConfigFile.new()
	render_scale = 1.0
	if config.load(path) != OK:
		return
	var stored: Variant = config.get_value("video", "render_scale", 1.0)
	if (stored is float or stored is int) and float(stored) in RENDER_SCALES:
		render_scale = float(stored)


func save_to(path := PATH) -> Error:
	var config := ConfigFile.new()
	config.set_value("video", "render_scale", render_scale)
	return config.save(path)


func apply(viewport: Viewport) -> void:
	viewport.scaling_3d_scale = render_scale
