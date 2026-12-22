class_name Mine
extends Node3D
## A buried mine (DESIGN §12): a plate on the floor. Stepping on it costs health and puts the hero back
## on the last safe ledge; the mine goes off and stays gone until the next rest or fall (`reset`). A
## shot or a blow defuses it from a distance, harmlessly; a dodge passes over without setting it off.
## Placed from room data; position is the middle of the plate's base. Numbers: data/hazards.json
## "mine"; looks: "pop" and "blast" in data/fx.json.

var contact_damage := 2
var returns_to_safe := true
var pogo_able := false
var size := Vector2(0.7, 0.25)
## Blows that defused it; tests read it.
var hits := 0
## Gone off or defused, until `reset`.
var spent := false

var _plate: MeshInstance3D


func _init(base: Vector2 = Vector2.ZERO) -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/hazards.json"))["mine"]
	position = Vector3(base.x, base.y, 0.0)
	size = Vector2(spec["size"][0], spec["size"][1])
	contact_damage = int(spec["damage"])


func _ready() -> void:
	var rust := StandardMaterial3D.new()
	rust.albedo_color = Color(0.36, 0.27, 0.18)
	rust.roughness = 0.8
	var disc := CylinderMesh.new()
	disc.top_radius = size.x * 0.5
	disc.bottom_radius = size.x * 0.5
	disc.height = size.y
	disc.radial_segments = 12
	disc.material = rust
	_plate = MeshInstance3D.new()
	_plate.mesh = disc
	_plate.position.y = size.y * 0.5
	add_child(_plate)
	var nub := MeshInstance3D.new()
	var spike := CylinderMesh.new()
	spike.top_radius = 0.02
	spike.bottom_radius = 0.05
	spike.height = 0.12
	spike.material = rust
	nub.mesh = spike
	nub.position.y = size.y + 0.04
	add_child(nub)
	_arm()


func center() -> Vector2:
	return Vector2(position.x, position.y + size.y * 0.5)


func combat_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y, size.x, size.y)


func hazard_rect() -> Rect2:
	return combat_rect()


## A shot or a blow defuses it.
func take_strike(_direction: Vector2, _damage: int, _origin: Vector2) -> bool:
	if spent:
		return false
	hits += 1
	if is_inside_tree():
		var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
		if fx != null:
			fx.pop(center())
	_disarm()
	return true


## The hero stepped on it (Player calls this once the damage has landed).
func spend() -> void:
	if spent:
		return
	var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
	if fx != null:
		fx.blast(center())
	Sfx.emit(self, "blast", center())
	_disarm()


## Armed again (a rest at an aid station, or the hero falling).
func reset() -> void:
	spent = false
	hits = 0
	_arm()


func _arm() -> void:
	visible = true
	add_to_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)


func _disarm() -> void:
	spent = true
	visible = false
	remove_from_group(Combat.TARGETS)
	remove_from_group(Combat.HAZARDS)
