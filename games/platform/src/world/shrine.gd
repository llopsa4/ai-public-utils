class_name Shrine
extends Node3D
## A resting place: a stone pillar with a glowing orb. Standing within reach and pressing the
## interact button rests (ShrineLoop): full health, this shrine becomes the respawn point and the
## enemies come back. Placed from the room data; `base` is the floor point under it.

const GROUP := "shrine"

## Name in a save: the placement's "id", else "shrine_<n>" by order in the level data.
var id := ""
var base: Vector2
var size := Vector2(1.0, 2.4)
var reach := 1.4

var _orb_material: StandardMaterial3D
var _lit := false


func _init(floor_point: Vector2, config: Dictionary, shrine_id: String = "") -> void:
	id = shrine_id
	base = floor_point
	size = Vector2(config["size"][0], config["size"][1])
	reach = float(config["reach"])
	position = Vector3(base.x, base.y + size.y * 0.5, 0.0)


func _ready() -> void:
	add_to_group(GROUP)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.34, 0.33, 0.36)
	_part(Vector3(size.x * 1.2, size.y * 0.2, 0.9), Vector3(0.0, -size.y * 0.4, 0.0), stone)
	_part(Vector3(size.x * 0.6, size.y * 0.6, 0.6), Vector3(0.0, -size.y * 0.1, 0.0), stone)
	_orb_material = StandardMaterial3D.new()
	_orb_material.emission_enabled = true
	_part(Vector3(size.x * 0.4, size.x * 0.4, size.x * 0.4), Vector3(0.0, size.y * 0.32, 0.0), _orb_material)
	_update_look()


func center() -> Vector2:
	return Vector2(position.x, position.y)


## Where a hero within reach can rest.
func rest_rect() -> Rect2:
	return Rect2(center() - size * 0.5, size).grow(reach)


## Where the hero reappears: standing on the floor in front of the shrine.
func respawn_point() -> Vector3:
	return Vector3(base.x, base.y + 1.0, 0.0)


## The orb burns brighter on the shrine the hero last rested at.
func set_lit(value: bool) -> void:
	_lit = value
	if _orb_material != null:
		_update_look()


func is_lit() -> bool:
	return _lit


func _update_look() -> void:
	var c := Color(1.0, 0.7, 0.25) if _lit else Color(0.4, 0.3, 0.2)
	_orb_material.albedo_color = c
	_orb_material.emission = c
	_orb_material.emission_energy_multiplier = 2.5 if _lit else 0.4


func _part(box: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = box
	b.material = material
	mesh.mesh = b
	mesh.position = at
	add_child(mesh)
