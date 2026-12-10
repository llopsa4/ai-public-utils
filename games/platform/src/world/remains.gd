class_name Remains
extends Node3D
## The currency the hero dropped on dying, lying where they fell (snapped to the floor below).
## Touching it gives the currency back. Only one exists at a time: dying again before recovering
## it loses the old pile. `position` is the centre.

var amount: int
var size := Vector2(0.8, 0.8)

var _orb: MeshInstance3D
var _time := 0.0


func _init(centre: Vector2, value: int, box_size: Vector2) -> void:
	position = Vector3(centre.x, centre.y, 0.0)
	amount = value
	size = box_size


func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.45, 0.85, 1.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x * 0.5, size.x * 0.5, size.x * 0.5)
	mesh.material = m
	_orb = MeshInstance3D.new()
	_orb.mesh = mesh
	add_child(_orb)


func _process(delta: float) -> void:
	_time += delta
	_orb.rotation = Vector3(0.0, _time * 1.6, _time * 0.9)
	_orb.position.y = sin(_time * 2.5) * 0.08


func rect() -> Rect2:
	return Rect2(Vector2(position.x, position.y) - size * 0.5, size)
