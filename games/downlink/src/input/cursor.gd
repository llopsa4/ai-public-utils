extends RefCounted
## Maps the pointer through the centered room image to the plane the ships fly in.

const Console := preload("res://art/ui/console.gd")
const RETICLE := preload("res://art/ui/reticle.png")
const READY_RETICLE := preload("res://art/ui/reticle_ready.png")


static var _charge_ready := false
static var _factor := 0
static var _images: Array[Image] = []


## Uses a native cursor to keep the reticle responsive while the room pauses.
static func install(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Cursor sprites are native, so their scale follows the drawable window.
	var frame := window.get_tree().process_frame
	var refresh := _refresh_scale.bind(window)
	if not frame.is_connected(refresh):
		frame.connect(refresh)
		refresh.call()


static func _refresh_scale(window: Window) -> void:
	if scale_factor(window.size) != _factor:
		_apply(window)


static func set_charge_ready(window: Window, ready: bool) -> void:
	if _charge_ready == ready or DisplayServer.get_name() == "headless":
		return
	_charge_ready = ready
	_apply(window)


static func scale_factor(window_size: Vector2i) -> int:
	var fit := Console.fit_rect(Vector2(window_size), Console.GRID).size.x / Console.GRID.x
	return clampi(roundi(fit), 1, 8)


static func hotspot(factor: int) -> Vector2:
	# Both source sprites share the same center. For an even scale use the lower-right center pixel.
	return (Vector2(RETICLE.get_size()) * 0.5).floor() * factor + Vector2.ONE * floorf(factor * 0.5)


static func _apply(window: Window) -> void:
	var factor := scale_factor(window.size)
	if factor != _factor:
		_images.clear()
		for texture: Texture2D in [RETICLE, READY_RETICLE]:
			var image := texture.get_image()
			image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
			_images.append(image)
		_factor = factor
	Input.set_custom_mouse_cursor(_images[int(_charge_ready)], Input.CURSOR_ARROW,
		hotspot(factor))


## Pointer coordinate -> room viewport pixel. Mouse and area use the same coordinate space.
static func viewport_point(mouse: Vector2, area: Vector2, viewport_size: Vector2) -> Vector2:
	var feed := Console.fit_rect(area, viewport_size)
	return (mouse - feed.position) * viewport_size / feed.size


## The point under the mouse on the horizontal plane at `height`, or null when the ray misses it.
static func ground_point(camera: Camera3D, height: float) -> Variant:
	var viewport := camera.get_viewport()
	var root := camera.get_tree().root
	# Godot's root mouse coordinates already account for window stretch and letterboxing.
	var point := root.get_mouse_position()
	if viewport != root:
		point = viewport_point(point, root.get_visible_rect().size, Vector2(viewport.size))
	var plane := Plane(Vector3.UP, height)
	return plane.intersects_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
