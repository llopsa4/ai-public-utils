extends Control
## Hostile hull telemetry projected through the room camera and snapped to the cockpit grid.

const FULL_AMBER := Color("#b68b60")

const SETTINGS_PATH := "res://data/enemies.json"
const Hull := preload("res://src/combat/hull.gd")
const Console := preload("res://art/ui/console.gd")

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
func bar_rect(hull: Node, area: Vector2 = Console.GRID) -> Rect2:
	if viewport == null or viewport.get_camera_3d() == null or not is_instance_valid(hull.body):
		return Rect2()
	var camera := viewport.get_camera_3d()
	var anchor: Vector3 = hull.body.global_position + Vector3(0, float(settings["lift"]), 0)
	var at_viewport := camera.unproject_position(anchor)
	var view_size := Vector2(viewport.size)
	var at_console := at_viewport * Console.GRID / view_size
	var bar_size := (Vector2(float(settings["width"]), float(settings["height"])) / 3.0).round()
	var bar := Rect2((at_console - Vector2(bar_size.x * 0.5, bar_size.y)).floor(), bar_size)
	return Console.window_rect(bar, area)


## The hulls that get a bar: living hostile ships.
func bar_hulls() -> Array:
	return Hull.hostiles_of(get_tree(), "squad")


func _draw() -> void:
	var frame := maxf(1, roundf(float(settings["frame_width"]) / 3.0))
	for hull: Node in bar_hulls():
		var rect := bar_rect(hull)
		if rect.size == Vector2.ZERO:
			continue
		draw_rect(rect.grow(frame), Console.GLASS)
		var fraction: float = hull.fraction()
		var color := FULL_AMBER if fraction >= 1.0 else Console.AMBER
		draw_rect(Rect2(rect.position, Vector2(maxf(1, floorf(rect.size.x * fraction)), rect.size.y)), color)
		Console.brackets(self, rect.grow(frame), Console.RULE, 3)
