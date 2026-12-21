extends Node3D
## One surface-base building at its gameplay footprint. The visual can open while
## its Solid body and apron zone stay fixed. The pad has no shutter and shows
## its launch timer as a ring around the hover zone.

const RoomLayout := preload("res://src/level/room_layout.gd")
const LABEL_FONT := preload("res://art/fonts/Barlow-SemiBold.ttf")
const Fx := preload("res://src/fx/fx.gd")
const MODELS := {
	"pad": preload("res://art/models/base_launch_pad.glb"),
	"fabricator": preload("res://art/models/base_fabricator.glb"),
	"armory": preload("res://art/models/base_armory.glb"),
	"lounge": preload("res://art/models/base_lounge.glb"),
	"garage": preload("res://art/models/base_garage.glb"),
}
const TEAL := Color(0.04, 0.84, 0.98)
const RING_DIM := Color(0.10, 0.20, 0.23)
const SHUTTER_OPEN_SCALE := 0.07

var id := ""
var display_name := ""
## The centre of the footprint and the zone's centre, in [u, v].
var spot := Vector2.ZERO
var zone_centre := Vector2.ZERO
var zone_radius := 0.0
var open := false

## The footprint's half extents on the ground in world x and z, or the radius twice for the disc.
var half_extents := Vector2.ZERO
var _size := Vector3.ONE
var _is_disc := false
var _shutter: MeshInstance3D
var _shutter_tween: Tween
var _lights: Array[MeshInstance3D] = []
var _light_material: StandardMaterial3D
var _dust: CPUParticles3D
var _tag: Label3D
var _ring_dim: MultiMesh
var _ring_lit: MultiMesh
var _lit := 0


## Builds the visual and gameplay nodes from the building's data/base.json entry.
func setup(building_id: String, entry: Dictionary, is_open: bool, ring_segments := 24) -> void:
	id = building_id
	display_name = entry["name"]
	spot = Vector2(float(entry["spot"][0]), float(entry["spot"][1]))
	zone_centre = Vector2(float(entry["zone"][0]), float(entry["zone"][1]))
	zone_radius = float(entry["zone"][2])
	# "size" is [width along the door face, depth from the door, roof height].
	var width := float(entry["size"][0])
	var depth := float(entry["size"][1])
	_is_disc = entry["shape"] == "disc"
	var door_on_x: bool = entry["front"] == "right"
	_size = Vector3(depth if door_on_x else width, float(entry["size"][2]), width if door_on_x else depth)
	half_extents = Vector2(_size.x, _size.z) * 0.5
	name = building_id.capitalize()
	var ground := RoomLayout.to_world([spot.x, spot.y])
	position = Vector3(ground.x, 0.0, ground.z)
	_build_model(door_on_x)
	if _is_disc:
		half_extents = Vector2.ONE * width * 0.5
		_build_ring(ring_segments)
	else:
		_build_solid()
		_build_dust(door_on_x)
	_build_tag()
	_apply_open(is_open, false)


## Opens or seals the building without changing its collision or interaction zone.
func set_open(value: bool) -> void:
	if value != open:
		_apply_open(value, true)


func _apply_open(value: bool, animate: bool) -> void:
	open = value
	_tag.text = display_name.to_upper() if open else "SEALED"
	_tag.modulate = TEAL if open else Color(0.62, 0.70, 0.73)
	for lamp in _lights:
		lamp.material_override = _light_material if open else null
	if _dust != null:
		_dust.emitting = not open
		_dust.visible = not open
	if _shutter == null:
		return
	var height := SHUTTER_OPEN_SCALE if open else 1.0
	if _shutter_tween != null:
		_shutter_tween.kill()
	if animate:
		_shutter_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_shutter_tween.tween_property(_shutter, "scale:y", height, 0.3)
	else:
		_shutter.scale.y = height


## Whether a world position is inside the building's zone, measured on the ground in screen axes.
func zone_contains(world: Vector3) -> bool:
	return distance_to_zone(world) <= zone_radius


## Whether a world position is over the building's footprint, grown by `margin`.
func footprint_contains(world: Vector3, margin := 0.0) -> bool:
	var offset := Vector2(world.x - global_position.x, world.z - global_position.z)
	if _is_disc:
		return offset.length() <= half_extents.x + margin
	return absf(offset.x) <= half_extents.x + margin and absf(offset.y) <= half_extents.y + margin


## Ground distance in world units from `world` to the zone's centre.
func distance_to_zone(world: Vector3) -> float:
	return RoomLayout.to_screen(world).distance_to(zone_centre)


## Ground distance from `world` to the building's own centre.
func distance_to_building(world: Vector3) -> float:
	return RoomLayout.to_screen(world).distance_to(spot)


func show_tag(visible_now: bool) -> void:
	_tag.visible = visible_now


func tag_text() -> String:
	return _tag.text


## How many of the pad ring's segments are lit.
func lit_segments() -> int:
	return _lit


func segment_count() -> int:
	return _ring_dim.instance_count if _ring_dim != null else 0


## Lights the first `fraction` of the pad ring's segments (0 to 1).
func set_ring(fraction: float) -> void:
	var total := segment_count()
	var count := floori(clampf(fraction, 0.0, 1.0) * float(total) + 0.0001)
	if count == _lit:
		return
	_lit = count
	_ring_lit.visible_instance_count = count
	_ring_dim.visible_instance_count = total - count


func _build_model(door_on_x: bool) -> void:
	var model := (MODELS[id] as PackedScene).instantiate() as Node3D
	model.name = "Visual"
	if not _is_disc:
		# The GLB openings face local -Z. Align them with the authored apron zones.
		model.rotation.y = -PI * 0.5 if door_on_x else PI
	add_child(model)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D"):
		if part.name.begins_with("Light"):
			_lights.append(part)
		elif part.name == "Shutter":
			_shutter = part
	_light_material = StandardMaterial3D.new()
	_light_material.albedo_color = Color("#17959e")
	_light_material.emission_enabled = true
	_light_material.emission = Color("#28ded9")
	_light_material.emission_energy_multiplier = 1.2


func _build_solid() -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = _size
	shape.shape = box
	shape.position = Vector3(0.0, _size.y * 0.5, 0.0)
	body.add_child(shape)
	add_child(body)


func _build_dust(door_on_x: bool) -> void:
	_dust = Fx.particles(Fx.settings()["base_dust"])
	_dust.name = "GroundDust"
	_dust.emitting = false
	_dust.preprocess = 1.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.25, 0.03, half_extents.y * 0.8) if door_on_x \
		else Vector3(half_extents.x * 0.8, 0.03, 0.25)
	_dust.position = Vector3(half_extents.x + 0.2, 0.16, 0.0) if door_on_x \
		else Vector3(0.0, 0.16, half_extents.y + 0.2)
	_dust.direction = Vector3(0.8, 0.05, -0.5)
	_dust.spread = 12.0
	add_child(_dust)


func _build_ring(ring_segments: int) -> void:
	# Two batches draw the lit arc clockwise and the remaining dim arc in reverse.
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.5, 0.06, 0.16)
	_ring_dim = _ring_batch("DimRing", mesh, ring_segments, RING_DIM, false)
	_ring_lit = _ring_batch("LitRing", mesh, ring_segments, TEAL, true)
	_ring_lit.visible_instance_count = 0
	for index in range(ring_segments):
		var angle := TAU * float(index) / float(ring_segments)
		var at := Vector3(sin(angle), 0.0, -cos(angle)) * zone_radius
		at.y = _size.y + 0.04
		var placement := Transform3D(Basis(Vector3.UP, -angle), at)
		_ring_lit.set_instance_transform(index, placement)
		_ring_dim.set_instance_transform(ring_segments - 1 - index, placement)


func _ring_batch(node_name: String, mesh: Mesh, count: int, color: Color, lit: bool) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	material.emission_enabled = lit
	material.emission = color
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = batch
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return batch


func _build_tag() -> void:
	_tag = Label3D.new()
	_tag.name = "Tag"
	_tag.font = LABEL_FONT
	_tag.font_size = 18
	_tag.pixel_size = 0.025
	_tag.outline_size = 4
	_tag.outline_modulate = Color(0.04, 0.06, 0.07, 0.9)
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_tag.position = Vector3(0.0, _size.y + 1.1, 0.0)
	_tag.visible = false
	add_child(_tag)
