class_name TrainingDummy
extends Node3D
## A straw-and-post training dummy: never breaks, flashes and rocks when struck, and can be
## pogoed off. Placed from data/test_room.json; position is the base on the floor.

const FLASH_TIME := 0.1
const TILT_PER_HIT := 0.35
const SPRING := 120.0
const DAMPING := 9.0

var pogo_able := true
## Strikes taken; tests read it.
var hits := 0
var size := Vector2(0.8, 2.0)

var _material: StandardMaterial3D
var _flash := 0.0
var _tilt := 0.0
var _tilt_speed := 0.0
var _squash := 0.0
var _pivot: Node3D


func _init(base: Vector2 = Vector2.ZERO, box_size: Vector2 = Vector2(0.8, 2.0)) -> void:
	position = Vector3(base.x, base.y, 0.0)
	size = box_size


func _ready() -> void:
	add_to_group(Combat.TARGETS)
	_material = StandardMaterial3D.new()
	_pivot = Node3D.new()
	add_child(_pivot)
	_part(Vector3(0.15, size.y * 0.5, 0.15), Vector3(0.0, size.y * 0.25, 0.0))
	_part(Vector3(size.x, size.y * 0.4, size.x * 0.7), Vector3(0.0, size.y * 0.62, 0.0))
	_part(Vector3(size.x * 0.55, size.y * 0.18, size.x * 0.55), Vector3(0.0, size.y * 0.91, 0.0))
	_part(Vector3(size.x * 1.4, 0.12, 0.12), Vector3(0.0, size.y * 0.72, 0.0))
	_update_look()


func combat_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y, size.x, size.y)


func take_strike(direction: Vector2, _damage: int, _origin: Vector2) -> bool:
	hits += 1
	_flash = FLASH_TIME
	if direction.x != 0.0:
		_tilt_speed -= signf(direction.x) * TILT_PER_HIT * SPRING * 0.1
	else:
		_squash = 0.15 * signf(direction.y)
	return true


func _process(delta: float) -> void:
	_flash = maxf(_flash - delta, 0.0)
	_tilt_speed += (-SPRING * _tilt - DAMPING * _tilt_speed) * delta
	_tilt += _tilt_speed * delta
	_squash = move_toward(_squash, 0.0, delta)
	_update_look()


func _part(box: Vector3, at: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	mesh.mesh = b
	mesh.material_override = _material
	mesh.position = at
	_pivot.add_child(mesh)


func _update_look() -> void:
	_pivot.rotation.z = _tilt
	_pivot.scale = Vector3(1.0 - _squash * 0.5, 1.0 + _squash, 1.0)
	_material.albedo_color = Color(1.0, 0.95, 0.8) if _flash > 0.0 else Color(0.58, 0.5, 0.4)
