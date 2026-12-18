extends Control
## A hull bar over every hostile ship (DESIGN §11), drawn at window resolution so it stays crisp over
## the pixelated room. It projects each ship through the room's camera, then maps the low-resolution
## viewport onto the window the same way the room image is shown (scaled to fit, centered). Sizes are
## in pixels for a 1080-pixel-high window and scale with it; tuning is `bars` in data/enemies.json.

const SETTINGS_PATH := "res://data/enemies.json"
const Hull := preload("res://src/combat/hull.gd")

const FRAME := Color(0.86, 0.87, 0.89, 0.92)
const BACK := Color(0.06, 0.07, 0.08, 0.82)
const FILL := Color(0.95, 0.4, 0.38)

@export var viewport_path: NodePath

var viewport: SubViewport
var settings: Dictionary


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = get_node_or_null(viewport_path)
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))["bars"]


func _process(_delta: float) -> void:
	queue_redraw()


## The bar's outer rectangle for a hull on a window of `area`, or an empty rect when it cannot be
## placed (no camera yet).
func bar_rect(hull: Node, area: Vector2 = size) -> Rect2:
	if viewport == null or viewport.get_camera_3d() == null or not is_instance_valid(hull.body):
		return Rect2()
	var camera := viewport.get_camera_3d()
	var anchor: Vector3 = hull.body.global_position + Vector3(0, float(settings["lift"]), 0)
	var at_viewport := camera.unproject_position(anchor)
	var view_size := Vector2(viewport.size)
	var scale := minf(area.x / view_size.x, area.y / view_size.y)
	var at_window := at_viewport * scale + (area - view_size * scale) / 2.0
	var unit := area.y / 1080.0
	var bar_size := Vector2(float(settings["width"]), float(settings["height"])) * unit
	return Rect2(at_window - Vector2(bar_size.x / 2.0, bar_size.y), bar_size)


## The hulls that get a bar: living hostile ships.
func bar_hulls() -> Array:
	return Hull.hostiles_of(get_tree(), "squad")


func _draw() -> void:
	var frame := float(settings["frame_width"]) * size.y / 1080.0
	for hull: Node in bar_hulls():
		var rect := bar_rect(hull)
		if rect.size == Vector2.ZERO:
			continue
		draw_rect(rect.grow(frame), FRAME)
		draw_rect(rect, BACK)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * hull.fraction(), rect.size.y)), FILL)
