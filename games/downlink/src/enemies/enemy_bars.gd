extends Control
## Hostile hull telemetry projected through the room camera and snapped to the cockpit grid.

const FULL_AMBER := Color("#b68b60")
const WAYPOINT_FONT := preload("res://art/fonts/Barlow-SemiBold.ttf")

const SETTINGS_PATH := "res://data/enemies.json"
const Hull := preload("res://src/combat/hull.gd")
const Console := preload("res://art/ui/console.gd")

@export var viewport_path: NodePath

var viewport: SubViewport
var settings: Dictionary
var follow_ship: Node3D
var _waypoints: Dictionary = {}


func add_waypoint(target: Node3D, label: String) -> void:
	_waypoints[target] = label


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
	if viewport == null or viewport.get_camera_3d() == null:
		return
	var camera := viewport.get_camera_3d()
	var view := Rect2(Vector2.ZERO, Vector2(viewport.size))
	var area := Console.fit_rect(size, view.size)
	var frame := maxf(1, roundf(float(settings["frame_width"]) / 3.0))
	var nearest: Node3D
	var nearest_distance := INF
	var enemy_visible := false
	for hull: Node in bar_hulls():
		var rect := bar_rect(hull)
		if rect.size == Vector2.ZERO:
			continue
		if not view.has_point(camera.unproject_position(hull.body.global_position)):
			if is_instance_valid(follow_ship):
				var distance: float = follow_ship.global_position.distance_squared_to(hull.body.global_position)
				if distance < nearest_distance:
					nearest = hull.body
					nearest_distance = distance
			continue
		enemy_visible = true
		if not area.encloses(Console.window_rect(rect.grow(frame), size)):
			continue
		draw_rect(rect.grow(frame), Console.GLASS)
		var fraction: float = hull.fraction()
		var color := FULL_AMBER if fraction >= 1.0 else Console.AMBER
		draw_rect(Rect2(rect.position, Vector2(maxf(1, floorf(rect.size.x * fraction)), rect.size.y)), color)
		Console.brackets(self, rect.grow(frame), Console.RULE, 3)
	if not enemy_visible and is_instance_valid(nearest):
		_draw_waypoint(camera, view, area, nearest, "Enemy", Console.AMBER)
	for target in _waypoints:
		if is_instance_valid(target):
			_draw_waypoint(camera, view, area, target, _waypoints[target], Console.TEAL)


func _draw_waypoint(camera: Camera3D, view: Rect2, area: Rect2, target: Node3D, label: String,
		accent: Color) -> void:
	var pixel := camera.unproject_position(target.global_position)
	if view.has_point(pixel):
		return
	var fit := area.size / view.size
	var direction := (pixel - view.get_center()) * fit
	# Reserve space above the lower flight instruments and below the Salvage counter.
	var safe := Console.window_rect(Rect2(76, 72, 488, 178), size)
	var margin := safe.size * 0.5
	var reach := maxf(absf(direction.x) / margin.x, absf(direction.y) / margin.y)
	var anchor := safe.get_center() + direction / reach
	var scale_factor := area.size.x / Console.GRID.x
	var font_size := maxi(9, roundi(14.0 * scale_factor))
	var text_size := WAYPOINT_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var padding := Vector2(9, 3) * scale_factor
	var box := Rect2(anchor - text_size * 0.5 - padding, text_size + 2.0 * padding)
	draw_rect(box, Console.GLASS)
	draw_rect(box, accent, false, scale_factor)
	draw_string(WAYPOINT_FONT, anchor - text_size * 0.5 + Vector2(0, WAYPOINT_FONT.get_ascent(font_size)),
		label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, accent)
	var forward := direction.normalized()
	var wing := forward.orthogonal() * 4.0 * scale_factor
	var edge := box.size * 0.5
	var tip_base := anchor + forward / maxf(absf(forward.x) / edge.x, absf(forward.y) / edge.y)
	draw_colored_polygon(PackedVector2Array([tip_base + wing, tip_base - wing,
		tip_base + forward * 7.0 * scale_factor]), accent)
