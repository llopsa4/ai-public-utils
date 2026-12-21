extends RefCounted


const Console := preload("res://art/ui/console.gd")


## Capture the rendered canvas and add the window's letterbox if the drawable has one.
static func save(window: Window, path: String) -> Error:
	var frame := window.get_texture().get_image()
	var target := window.size
	var source := frame.get_size()
	if source == target:
		return frame.save_png(path)
	var feed := Console.fit_rect(Vector2(target), Vector2(source))
	var shown := Vector2i(feed.size.round())
	if source != shown:
		if window.content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT:
			return ERR_INVALID_DATA
		frame.resize(shown.x, shown.y, Image.INTERPOLATE_NEAREST)
	var capture := Image.create_empty(target.x, target.y, false, frame.get_format())
	capture.fill(Color.BLACK)
	capture.blit_rect(frame, Rect2i(Vector2i.ZERO, shown), Vector2i(feed.position.floor()))
	return capture.save_png(path)
