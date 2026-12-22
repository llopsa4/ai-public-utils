class_name BarbedWire
extends Node3D
## Barbed wire (DESIGN §12): a low coil across the lane. Touching it costs health and puts the hero back
## on the last safe ledge, like spikes; it is not a strike target, so shots fly over it and a down strike
## does not bounce (wire cutters, a later unlock, will open it). Placed from room data; position is the
## middle of the coil's base. Numbers: data/hazards.json "wire".

const POST_SPACING := 1.2

var contact_damage := 1
var returns_to_safe := true
var size := Vector2(3.0, 0.8)


func _init(base: Vector2 = Vector2.ZERO, coil_size := Vector2.ZERO, damage := 0) -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hazards.json"))["wire"]
	position = Vector3(base.x, base.y, 0.0)
	size = coil_size if coil_size != Vector2.ZERO else Vector2(spec["size"][0], spec["size"][1])
	contact_damage = damage if damage > 0 else int(spec["damage"])


func _ready() -> void:
	add_to_group(Combat.HAZARDS)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.19, 0.18)
	iron.metallic = 0.5
	iron.roughness = 0.6
	var post := BoxMesh.new()
	post.size = Vector3(0.1, size.y, 0.1)
	post.material = iron
	var posts := maxi(int(size.x / POST_SPACING) + 1, 2)
	for i in posts:
		var m := MeshInstance3D.new()
		m.mesh = post
		m.position = Vector3(-size.x * 0.5 + size.x * i / (posts - 1), size.y * 0.5, 0.0)
		add_child(m)
	var strand := BoxMesh.new()
	strand.size = Vector3(size.x, 0.04, 0.04)
	strand.material = iron
	for k in 3:
		for z: float in [-0.25, 0.25]:
			var s := MeshInstance3D.new()
			s.mesh = strand
			s.position = Vector3(0.0, size.y * (0.2 + 0.3 * k), z)
			s.rotation.z = 0.04 * (1 if k % 2 == 0 else -1)
			add_child(s)
	var barb := BoxMesh.new()
	barb.size = Vector3(0.08, 0.08, 0.08)
	barb.material = iron
	var barbs := int(size.x / 0.35)
	for i in barbs:
		var b := MeshInstance3D.new()
		b.mesh = barb
		b.position = Vector3(-size.x * 0.5 + 0.2 + 0.35 * i, size.y * (0.2 + 0.3 * (i % 3)), 0.0)
		b.rotation = Vector3(0.0, 0.0, 0.785)
		add_child(b)


func hazard_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y, size.x, size.y)
