class_name Outskirts
extends TestRoom
## The first slice (DESIGN §11, §12): the ruined village on the layout of the old castle outskirts, with
## collision from the test room builder and a separate kit for visible stonework (the old castle kit
## until P50; boxes marked "plain" are not in it and show as stone blocks). The world is one continuous space split into named rooms; the
## camera keeps to the room the hero is in (RoomCamera). Lighting per DESIGN §10: a dark, muted
## night with depth fog, a cool moon, layered castle silhouettes behind the play plane and a warm
## glow at the shrine.

const LEVEL_PATH := "res://data/levels/outskirts.json"
const ART_KIT := "res://art/models/level/outskirts_kit.glb"
const ART_WITHOUT_SHRINE_LIGHT := 1 << 2
## Texture repeats per metre on the "plain" boxes.
const PLAIN_TEXTURE_SCALE := 0.4

## Camera rooms: name and rectangle on the play plane.
var rooms: Array[Dictionary] = []
## The file the castle art came from (Standard or High).
var model_path := ""

var _lighting: Dictionary


func _init() -> void:
	data_path = LEVEL_PATH
	var data := load_data()
	_lighting = data["lighting"]
	box_color = _color(_lighting["box"])
	for r: Dictionary in data["rooms"]:
		rooms.append({"name": r["name"], "rect": Rect2(r["x"], r["y"], r["w"], r["h"])})


func _ready() -> void:
	super()
	var data := load_data()
	_build_environment()
	_build_backdrop(data.get("backdrop", []))
	_build_art(data["art"], data["boxes"])
	add_to_group(ModelDetail.GROUP)
	for s: Shrine in shrines:
		var glow := OmniLight3D.new()
		glow.light_color = _color(_lighting["shrine_light"])
		glow.omni_range = _lighting["shrine_light_range"]
		glow.light_energy = 1.4
		glow.light_cull_mask &= ~ART_WITHOUT_SHRINE_LIGHT
		glow.position = Vector3(s.position.x, s.position.y + 1.0, 1.2)
		add_child(glow)


func _build_art(art: Dictionary, boxes: Array) -> void:
	model_path = ModelDetail.path(ART_KIT)
	var kit := (load(model_path) as PackedScene).instantiate()
	var visuals := Node3D.new()
	visuals.name = "CastleArt"
	add_child(visuals)
	var tints: Dictionary = art["tints"]
	var finishes := {}
	var backdrop_finishes := {}
	for mesh_name: String in art["fixed"]:
		var vertex_lit := mesh_name != "ShrineSurfaces"
		var materials := backdrop_finishes if vertex_lit else finishes
		visuals.add_child(_art_mesh(kit, mesh_name, tints, materials, vertex_lit))
	for placement: Dictionary in art["pieces"]:
		var piece := _art_mesh(kit, placement["mesh"], tints, backdrop_finishes, true)
		piece.position = _vector(placement["position"])
		piece.scale = _vector(placement.get("scale", [1.0, 1.0, 1.0]))
		visuals.add_child(piece, true)
	kit.free()
	var stone := (backdrop_finishes["Masonry"] as StandardMaterial3D).duplicate() as StandardMaterial3D
	stone.uv1_triplanar = true
	stone.uv1_world_triplanar = true
	stone.uv1_scale = Vector3.ONE * PLAIN_TEXTURE_SCALE
	for box: Dictionary in boxes:
		var body := get_node(str(box["name"])) as StaticBody3D
		for child in body.get_children():
			if child is MeshInstance3D:
				if box.get("plain", false):
					child.material_override = stone
				else:
					child.hide()


## Rebuilds the castle art from the other model set; collision and placements stay as they are.
func reload_model() -> void:
	if ModelDetail.path(ART_KIT) == model_path:
		return
	var old := get_node("CastleArt")
	remove_child(old)
	old.queue_free()
	var data := load_data()
	_build_art(data["art"], data["boxes"])


func _art_mesh(
	kit: Node, mesh_name: String, tints: Dictionary, finishes: Dictionary, vertex_lit: bool
) -> MeshInstance3D:
	var source := kit.find_child(mesh_name, true, false) as MeshInstance3D
	var piece := MeshInstance3D.new()
	piece.name = mesh_name
	piece.mesh = source.mesh
	piece.transform = source.transform
	if vertex_lit:
		piece.layers = ART_WITHOUT_SHRINE_LIGHT
	for index in piece.mesh.get_surface_count():
		var finish := piece.mesh.surface_get_material(index) as StandardMaterial3D
		var finish_name := finish.resource_name
		if not finishes.has(finish_name):
			var tinted := finish.duplicate() as StandardMaterial3D
			if tints.has(finish_name):
				tinted.albedo_color = _color(tints[finish_name])
			if vertex_lit:
				tinted.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			finishes[finish_name] = tinted
		piece.set_surface_override_material(index, finishes[finish_name])
	return piece


## The room containing `point`, or {} when none does.
func room_at(point: Vector2) -> Dictionary:
	for r: Dictionary in rooms:
		if (r["rect"] as Rect2).has_point(point):
			return r
	return {}


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _color(_lighting["background"])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _color(_lighting["ambient"])
	env.ambient_light_energy = _lighting["ambient_energy"]
	env.fog_enabled = true
	env.fog_light_color = _color(_lighting["fog"])
	env.fog_density = _lighting["fog_density"]
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = _color(_lighting["moon"])
	moon.light_energy = _lighting["moon_energy"]
	moon.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	add_child(moon)


## Flat silhouettes of ramparts and towers behind the play plane; the fog fades the far layer.
func _build_backdrop(layers: Array) -> void:
	for layer: Dictionary in layers:
		var material := StandardMaterial3D.new()
		material.albedo_color = _color(layer["color"])
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for p: Array in layer["pieces"]:
			var mesh := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(float(p[1]) - float(p[0]), float(p[3]) - float(p[2]), 1.0)
			b.material = material
			mesh.mesh = b
			mesh.position = Vector3((float(p[0]) + float(p[1])) * 0.5, (float(p[2]) + float(p[3])) * 0.5, layer["z"])
			add_child(mesh)


static func _color(c: Array) -> Color:
	return Color(c[0], c[1], c[2])


static func _vector(v: Array) -> Vector3:
	return Vector3(v[0], v[1], v[2])
