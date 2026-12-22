extends Node3D
## The tilted battle camera. It looks at a point on the ground, turns in 90-degree steps and
## zooms between two distances. The goal values change at once; the shown values follow.

const BattleMap := preload("res://src/map/battle_map.gd")
const DATA_PATH := "res://data/camera.json"

## Where the camera is heading.
var target := Vector3.ZERO
var turns := 0
## 0 is closest, 1 is farthest.
var zoom := 0.5
## The ground area, in world x and z, that the camera may look at.
var limits := Rect2()
var tuning := {}

var _shown_target := Vector3.ZERO
var _shown_turns := 0.0
var _shown_zoom := 0.5

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	tuning = BattleMap.read_json(DATA_PATH)
	camera.fov = tuning.fov
	zoom = tuning.start_zoom
	snap()


func _process(delta: float) -> void:
	var move := Vector2(
			_held(KEY_D, KEY_RIGHT) - _held(KEY_A, KEY_LEFT),
			_held(KEY_S, KEY_DOWN) - _held(KEY_W, KEY_UP))
	if move != Vector2.ZERO:
		pan(move.normalized() * float(tuning.pan_speed) * distance() * delta)
	advance(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q: turn(-1)
			KEY_E: turn(1)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom_by(-tuning.zoom_step)
			MOUSE_BUTTON_WHEEL_DOWN: zoom_by(tuning.zoom_step)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		drag(event.position - event.relative, event.position)


## Moves over the ground in screen terms: x is right, y is towards the viewer.
func pan(amount: Vector2) -> void:
	look_at_point(target + Basis(Vector3.UP, rotation.y) * Vector3(amount.x, 0.0, amount.y))


## Keeps the ground that was under screen point `from` under `to`.
func drag(from: Vector2, to: Vector2) -> void:
	look_at_point(_shown_target + _ground_at(from) - _ground_at(to))
	_shown_target = target
	_place()


func look_at_point(point: Vector3) -> void:
	target = Vector3(clampf(point.x, limits.position.x, limits.end.x), 0.0,
			clampf(point.z, limits.position.y, limits.end.y))


func turn(steps: int) -> void:
	turns += steps


func zoom_by(amount: float) -> void:
	zoom = clampf(zoom + amount, 0.0, 1.0)


func distance() -> float:
	return lerpf(tuning.distance_near, tuning.distance_far, _shown_zoom)


## Degrees below the horizon; steeper when farther away.
func pitch() -> float:
	return lerpf(tuning.pitch_near, tuning.pitch_far, _shown_zoom)


## Eases the shown view towards the goal, at the same pace on any frame rate.
func advance(delta: float) -> void:
	var weight := 1.0 - exp(-float(tuning.smoothing) * delta)
	_shown_target = _shown_target.lerp(target, weight)
	_shown_turns = lerpf(_shown_turns, turns, weight)
	_shown_zoom = lerpf(_shown_zoom, zoom, weight)
	_place()


## Jumps straight to the goal.
func snap() -> void:
	_shown_target = target
	_shown_turns = turns
	_shown_zoom = zoom
	_place()


func _place() -> void:
	position = _shown_target
	rotation = Vector3(0.0, deg_to_rad(tuning.start_yaw + _shown_turns * 90.0), 0.0)
	var tilt := deg_to_rad(pitch())
	camera.position = Vector3(0.0, sin(tilt), cos(tilt)) * distance()
	camera.rotation = Vector3(-tilt, 0.0, 0.0)


func _held(key: Key, other: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(key) or Input.is_physical_key_pressed(other) else 0.0


## The camera always looks well below the horizon, so every screen point meets the ground.
func _ground_at(screen: Vector2) -> Vector3:
	return Plane(Vector3.UP, 0.0).intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen))
