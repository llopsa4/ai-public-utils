extends RefCounted
## The seismic sensor's logic (DESIGN §11): it reports guards that moved within range as blips,
## and never which way they face. Still guards and guards out of range give no blip. Every
## sweep interval it measures how far each guard has moved since the last sweep. A blip keeps its
## spot for the fade time, so a guard who stops fades away instead of vanishing.

const HudConfig := preload("res://src/hud/hud_config.gd")

## Each blip is {guard: Node, position: Vector3, age: float}. Position is where the guard was
## when the sensor last caught him moving.
var blips: Array[Dictionary] = []

var _settings: Dictionary = {}
var _clock: float = 0.0
var _last_positions: Dictionary = {}


func _init() -> void:
	_settings = HudConfig.section("sensor")


func range_metres() -> float:
	return float(_settings["range"])


func fade_time() -> float:
	return float(_settings["fade_time"])


## Advance by delta seconds. origin is where Khai stands. guards are Node3Ds in the tree.
func update(delta: float, origin: Vector3, guards: Array) -> void:
	for blip in blips:
		blip["age"] = float(blip["age"]) + delta
	_clock += delta
	var interval := float(_settings["interval"])
	if _clock >= interval:
		var elapsed := _clock
		_clock = 0.0
		_sweep(elapsed, origin, guards)
	_expire(origin)


## Where a blip sits relative to Khai on the scope, in metres: x to the right, y ahead. A view
## yaw of 0 faces -Z and a positive yaw turns to the left, as for Khai and the camera.
func scope_offset(blip: Dictionary, origin: Vector3, view_yaw: float) -> Vector2:
	var offset: Vector3 = (blip["position"] as Vector3) - origin
	var turn := view_yaw if bool(_settings["rotate_with_view"]) else 0.0
	var forward := Vector3(-sin(turn), 0.0, -cos(turn))
	var right := Vector3(cos(turn), 0.0, -sin(turn))
	return Vector2(offset.dot(right), offset.dot(forward))


func _sweep(elapsed: float, origin: Vector3, guards: Array) -> void:
	var min_speed := float(_settings["min_speed"])
	var seen: Dictionary = {}
	for guard: Node in guards:
		if not is_instance_valid(guard):
			continue
		var at := (guard as Node3D).global_position
		seen[guard] = at
		if not _last_positions.has(guard):
			continue
		var moved: Vector3 = at - (_last_positions[guard] as Vector3)
		moved.y = 0.0
		if moved.length() / elapsed < min_speed or _distance(at, origin) > range_metres():
			continue
		_set_blip(guard, at)
	_last_positions = seen


func _set_blip(guard: Node, at: Vector3) -> void:
	for blip in blips:
		if blip["guard"] == guard:
			blip["position"] = at
			blip["age"] = 0.0
			return
	blips.append({"guard": guard, "position": at, "age": 0.0})


func _expire(origin: Vector3) -> void:
	var kept: Array[Dictionary] = []
	for blip in blips:
		var alive := float(blip["age"]) < fade_time() and is_instance_valid(blip["guard"])
		if alive and _distance(blip["position"], origin) <= range_metres():
			kept.append(blip)
	blips = kept


static func _distance(a: Vector3, b: Vector3) -> float:
	var flat := a - b
	flat.y = 0.0
	return flat.length()
