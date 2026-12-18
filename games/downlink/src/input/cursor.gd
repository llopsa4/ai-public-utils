extends RefCounted
## Maps the mouse from the window onto the low-resolution room viewport, which the main scene shows
## scaled to fit and centered (keep aspect), then onto the ground plane the ships fly in.


## Window pixel -> room viewport pixel for a viewport drawn keep-aspect-centered in the window.
static func viewport_point(mouse: Vector2, window_size: Vector2, viewport_size: Vector2) -> Vector2:
	var scale := minf(window_size.x / viewport_size.x, window_size.y / viewport_size.y)
	var offset := (window_size - viewport_size * scale) / 2.0
	return (mouse - offset) / scale


## The point under the mouse on the horizontal plane at `height`, or null when the ray misses it.
static func ground_point(camera: Camera3D, height: float) -> Variant:
	var viewport := camera.get_viewport()
	var root := camera.get_tree().root
	var point := root.get_mouse_position()
	if viewport != root:
		point = viewport_point(point, root.get_visible_rect().size, Vector2(viewport.size))
	var plane := Plane(Vector3.UP, height)
	return plane.intersects_ray(camera.project_ray_origin(point), camera.project_ray_normal(point))
