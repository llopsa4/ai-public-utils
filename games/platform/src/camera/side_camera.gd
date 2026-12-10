class_name SideCamera
extends Camera3D
## Side-view follow camera. Looks straight down -z at the play plane, leads ahead of the target in
## its facing direction and never shows outside the room bounds. Numbers: data/camera.json.

const DATA_PATH := "res://data/camera.json"

var target: Node3D
var bounds := Rect2()
## Turn off to step the camera by hand (tests).
var auto_step := true

var _distance := 12.0
var _height_offset := 1.5
var _lead_distance := 3.0
var _lead_smoothing := 3.0
var _follow_smoothing := 8.0
var _lead := 0.0


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	fov = data["fov"]
	_distance = data["distance"]
	_height_offset = data["height_offset"]
	_lead_distance = data["lead_distance"]
	_lead_smoothing = data["lead_smoothing"]
	_follow_smoothing = data["follow_smoothing"]
	position.z = _distance


func _physics_process(delta: float) -> void:
	if auto_step:
		step(delta)


## Half the visible width and height at the play plane.
func view_half_extents() -> Vector2:
	var half_h := _distance * tan(deg_to_rad(fov) * 0.5)
	var size := get_viewport().get_visible_rect().size
	return Vector2(half_h * size.x / size.y, half_h)


## The rectangle of the play plane the camera shows.
func view_rect() -> Rect2:
	var half := view_half_extents()
	return Rect2(position.x - half.x, position.y - half.y, half.x * 2.0, half.y * 2.0)


## Jump straight to the framed position with the lead fully applied.
func snap() -> void:
	_lead = _lead_distance * _facing()
	var goal := _goal()
	position.x = goal.x
	position.y = goal.y


func step(delta: float) -> void:
	if target == null:
		return
	_lead = lerpf(_lead, _lead_distance * _facing(), 1.0 - exp(-_lead_smoothing * delta))
	var goal := _goal()
	var blend := 1.0 - exp(-_follow_smoothing * delta)
	position.x = lerpf(position.x, goal.x, blend)
	position.y = lerpf(position.y, goal.y, blend)
	var clamped := _clamp_to_bounds(Vector2(position.x, position.y))
	position.x = clamped.x
	position.y = clamped.y


func _facing() -> int:
	var f = target.get("facing")
	return f if f != null else 1


func _goal() -> Vector2:
	var p := target.global_position
	return _clamp_to_bounds(Vector2(p.x + _lead, p.y + _height_offset))


func _clamp_to_bounds(center: Vector2) -> Vector2:
	var half := view_half_extents()
	return Vector2(
		_clamp_axis(center.x, bounds.position.x, bounds.end.x, half.x),
		_clamp_axis(center.y, bounds.position.y, bounds.end.y, half.y)
	)


## Keep the view inside [lo, hi]; if the view is larger than the room, centre on it.
func _clamp_axis(value: float, lo: float, hi: float, half: float) -> float:
	if hi - lo <= half * 2.0:
		return (lo + hi) * 0.5
	return clampf(value, lo + half, hi - half)
