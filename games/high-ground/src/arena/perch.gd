class_name Perch
extends Node3D
## One marked perch: a raised structure with a single slot. The `Landing` marker is the slot on top and
## the `Base` marker is the ground point a recalled robot descends to. A robot reserves the slot when its
## order is confirmed and the reservation is released when its recall descent finishes.

const TOP_HEIGHT := 2.0
const HALF_FOOTPRINT := 1.6  ## the structure is 3.2 m square
const FREE_COLOR := Color(0.59, 0.99, 0.92, 1)
const FREE_BASE_COLOR := Color(0.31, 0.73, 0.70, 1)
const RESERVED_COLOR := Color(1.0, 0.72, 0.2, 1)

var reserved_by: Robot = null

@onready var _landing: Marker3D = $Landing
@onready var _base: Marker3D = $Base
@onready var _ring: MeshInstance3D = $Landing/Ring
@onready var _disk: MeshInstance3D = $Base/Disk
var _ring_material := StandardMaterial3D.new()
var _disk_material := StandardMaterial3D.new()


func _ready() -> void:
	for material in [_ring_material, _disk_material]:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _ring_material
	_disk.material_override = _disk_material
	_refresh_markers()


## The world position a robot settles at on top of the structure.
func slot_position() -> Vector3:
	return _landing.global_position


## The world position on the ground a recalled robot descends to.
func ground_landing() -> Vector3:
	return Vector3(_base.global_position.x, 0.0, _base.global_position.z)


func is_free() -> bool:
	return reserved_by == null


## Take the slot for `robot`. Refused while another robot holds it.
func reserve(robot: Robot) -> bool:
	if robot == null or (reserved_by != null and reserved_by != robot):
		return false
	reserved_by = robot
	_refresh_markers()
	return true


## Give the slot back. Only the holder can release it.
func release(robot: Robot) -> void:
	if reserved_by == robot:
		reserved_by = null
		_refresh_markers()


## Whether a world point lies over the structure's top face.
func contains_point(point: Vector3) -> bool:
	var local := point - global_position
	return absf(local.x) <= HALF_FOOTPRINT and absf(local.z) <= HALF_FOOTPRINT


func _refresh_markers() -> void:
	_ring_material.albedo_color = FREE_COLOR if is_free() else RESERVED_COLOR
	_disk_material.albedo_color = FREE_BASE_COLOR if is_free() else RESERVED_COLOR
