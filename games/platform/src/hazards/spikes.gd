class_name Spikes
extends Node3D
## Iron spikes (DESIGN §12): contact costs health and returns the hero to the last safe ledge;
## a down strike pogoes off them. Placed from room data; position is the middle of the strip's base.

const SPACING := 0.4

var pogo_able := true
var contact_damage := 1
var returns_to_safe := true
## Strikes taken; tests read it.
var hits := 0
var size := Vector2(2.0, 0.6)


func _init(base: Vector2 = Vector2.ZERO, strip_size: Vector2 = Vector2(2.0, 0.6), damage := 1) -> void:
	position = Vector3(base.x, base.y, 0.0)
	size = strip_size
	contact_damage = damage


func _ready() -> void:
	add_to_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.3, 0.34)
	material.metallic = 0.6
	material.roughness = 0.4
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = SPACING * 0.45
	cone.height = size.y
	cone.radial_segments = 6
	cone.material = material
	var count := maxi(int(size.x / SPACING), 1)
	for i in count:
		for z: float in [-0.3, 0.3]:
			var m := MeshInstance3D.new()
			m.mesh = cone
			m.position = Vector3(-size.x * 0.5 + SPACING * (i + 0.5), size.y * 0.5, z)
			add_child(m)


func combat_rect() -> Rect2:
	return hazard_rect()


func hazard_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y, size.x, size.y)


func take_strike(_direction: Vector2, _damage: int, _origin: Vector2) -> bool:
	hits += 1
	return true
