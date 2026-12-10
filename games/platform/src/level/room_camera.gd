class_name RoomCamera
extends Node
## Keeps the side camera inside the room the hero is in (Outskirts.rooms). Walking into the next
## room pans the bounds over (smoothing); a jump of more than SNAP_DISTANCE in one frame (respawn)
## snaps both the bounds and the camera.

## The hero is in a room: at the start, after a respawn and on walking into the next one.
signal entered(room_name: String)

const SMOOTHING := 6.0
const SNAP_DISTANCE := 4.0

var current := ""

var _level: Outskirts
var _hero: Player
var _cam: SideCamera
var _target := Rect2()
var _last := Vector2.INF


func setup(level: Outskirts, hero: Player, cam: SideCamera) -> void:
	_level = level
	_hero = hero
	_cam = cam
	process_physics_priority = -1
	snap()


func snap() -> void:
	_last = _hero.center()
	var r := _level.room_at(_last)
	if r.is_empty():
		return
	current = r["name"]
	_target = r["rect"]
	_cam.bounds = _target
	_cam.snap()
	entered.emit(current)


func _physics_process(delta: float) -> void:
	var at := _hero.center()
	if _last != Vector2.INF and at.distance_to(_last) > SNAP_DISTANCE:
		snap()
		return
	_last = at
	var r := _level.room_at(at)
	if not r.is_empty() and r["name"] != current:
		current = r["name"]
		_target = r["rect"]
		entered.emit(current)
	var blend := 1.0 - exp(-SMOOTHING * delta)
	var b := _cam.bounds
	var pos := b.position.lerp(_target.position, blend)
	var end := b.end.lerp(_target.end, blend)
	_cam.bounds = Rect2(pos, end - pos)
