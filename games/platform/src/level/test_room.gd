class_name TestRoom
extends Node3D
## Greybox test room built from data/test_room.json: grey boxes, a training dummy, a spike
## strip, one of each enemy and a shrine; to the right, the Gate Warden's yard and a wall-jump shaft
## up to a high rampart.
## The play plane is z = 0.

const DATA_PATH := "res://data/test_room.json"

## The level data this builds from; a level built on this one sets its own before _ready.
var data_path := DATA_PATH
## Colour of the grey boxes.
var box_color := Color(0.55, 0.55, 0.57)
var bounds := Rect2()
## The area's name (level data "name"), shown on the save slot.
var area_name := "Test room"
var spawn := Vector2.ZERO
## Built from the data; ShrineLoop resets the enemies and lights the shrines.
var enemies: Array[Enemy] = []
var shrines: Array[Shrine] = []
## Mines built from the data; ShrineLoop arms them again with the enemies.
var traps: Array[Mine] = []


func _ready() -> void:
	var data := load_data()
	var b: Dictionary = data["bounds"]
	bounds = Rect2(b["x"], b["y"], b["width"], b["height"])
	spawn = Vector2(data["spawn"][0], data["spawn"][1])
	area_name = str(data.get("name", area_name))
	var depth: float = data["depth"]
	var material := StandardMaterial3D.new()
	material.albedo_color = box_color
	for box: Dictionary in data["boxes"]:
		_add_box(box, depth, material)
	for d: Dictionary in data.get("dummies", []):
		add_child(TrainingDummy.new(Vector2(d["x"], d["y"]), Vector2(d["w"], d["h"])))
	for sp: Dictionary in data.get("spikes", []):
		add_child(Spikes.new(Vector2(sp["x"], sp["y"]), Vector2(sp["w"], sp["h"]), int(sp["damage"])))
	for w: Dictionary in data.get("wire", []):
		add_child(BarbedWire.new(Vector2(w["x"], w["y"]), Vector2(w.get("w", 0.0), w.get("h", 0.0)), int(w.get("damage", 0))))
	for m: Dictionary in data.get("mines", []):
		var mine := Mine.new(Vector2(m["x"], m["y"]))
		traps.append(mine)
		add_child(mine)
	for e: Dictionary in data.get("enemies", []):
		var enemy := EnemySpawner.create(e)
		if enemy != null:
			enemies.append(enemy)
			add_child(enemy)
	var shrine_config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))["shrine"]
	for s: Dictionary in data.get("shrines", []):
		var shrine := Shrine.new(Vector2(s["x"], s["y"]), shrine_config, str(s.get("id", "shrine_%d" % shrines.size())))
		shrines.append(shrine)
		add_child(shrine)


func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(data_path))


func _add_box(box: Dictionary, depth: float, material: Material) -> void:
	var size := Vector3(box["w"], box["h"], depth)
	var body := StaticBody3D.new()
	body.name = box["name"]
	body.position = Vector3(box["x"], box["y"], 0.0)
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	box_mesh.material = material
	mesh.mesh = box_mesh
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(mesh)
	body.add_child(shape)
	add_child(body)
