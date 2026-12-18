extends Node3D
## S10 geometry and placements. The named locations are integration points for S8/S11/S14.

signal exit_reached

const Sentry := preload("res://src/guards/tunnel_sentry.gd")
const SliceData := "res://data/levels/slice.json"
const SHAFT_REACH := 1.3
const Controls := preload("res://src/player/controls.gd")


class HidingVolume extends Area3D:
	var bounds: AABB
	var kind: String

	func _enter_tree() -> void:
		add_to_group("hiding_spots")

	func contains(point: Vector3) -> bool:
		return bounds.has_point(point)


class SlicePatrol extends "res://src/guards/guerrilla.gd":
	var level: Node3D

	func sight_of(target: Node3D) -> int:
		if target == level.player and level.surface_conceals(target, global_position):
			return Brain.SIGHT_NONE
		return super.sight_of(target)

var layout: Dictionary
var mission: Node
var _shaft_hint := Label.new()
var _exited := false
var _surface_lights: Array[OmniLight3D] = []
var _tunnel_lights: Array[OmniLight3D] = []

@onready var player = $Khai
@onready var _equipment = $Khai/Equipment
@onready var _camera: Camera3D = $Khai/FollowCamera
@onready var _fog: WorldEnvironment = $Fog
@onready var _sun: DirectionalLight3D = $Sun
@onready var _geometry: Node3D = $Geometry
@onready var _locations: Node3D = $Locations


func _ready() -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(SliceData))
	player.position = _vector(layout["start"])
	_camera.snap()
	for id: String in layout["patrols"]:
		var guard := SlicePatrol.new()
		guard.level = self
		guard.route_id = "slice_" + id.to_lower()
		guard.position = SlicePatrol.route_points(guard.route_id)[0]
		guard.name = id
		$Stealth.add_child(guard)
	for id: String in layout["sentries"]:
		var sentry := Sentry.new()
		sentry.position = _vector(layout["sentries"][id])
		sentry.post_yaw_degrees = 90.0
		sentry.name = id
		$Stealth.add_child(sentry)

	for id: String in layout["checkpoints"]:
		var checkpoint: Dictionary = layout["checkpoints"][id]
		if checkpoint.has("min"):
			_volume(id, checkpoint, Area3D.new())
		else:
			_marker(id, checkpoint["position"])
	for id: String in layout["body_hiding"]:
		var spot := HidingVolume.new()
		spot.kind = "grass" if id.begins_with("G") else "hut" if id.begins_with("H") else "alcove"
		if id == "Ditch":
			spot.kind = "ditch"
		_volume(id, layout["body_hiding"][id], spot)
	for id: String in layout["rations"]:
		var ration := _marker(id, layout["rations"][id])
		_ration_model(ration)
	_marker("PlantPoint", layout["objective"]["position"])
	$RiceStoreCall.position = _vector(layout["objective"]["position"])
	$RiceStoreCall.radius = float(layout["objective"]["radio_radius"])
	_marker("End", layout["end"])
	for id: String in layout["shafts"]:
		var shaft: Dictionary = layout["shafts"][id]
		_marker(id.capitalize() + "Shaft", shaft["from"])
		_marker(id.capitalize() + "Landing", shaft["to"])

	_lamp(Vector3(12, 0.55, -24), 4.0, 1.35)
	for at: Vector3 in [Vector3(21.5, -2.94, -47), Vector3(6.5, -2.94, -62.1),
			Vector3(32.6, -2.94, -78.2), Vector3(41.7, -2.94, -83.7)]:
		_lamp(at, 4.7, 2.15)
	_lamp(Vector3(20.8, -2.95, -60.7), 3.1, 0.82)
	_lamp(Vector3(31.1, -2.85, -81.1), 4.0, 1.08)
	_camera.zone_changed.connect(_on_zone_changed)
	_on_zone_changed(_camera.zone_name, _camera.fog_preset)
	_add_hint()


func _process(_delta: float) -> void:
	if _exited:
		_shaft_hint.text = "Far shaft reached"
		return
	var available := _nearby_shaft()
	if available.is_empty():
		_shaft_hint.text = mission.hint() if mission != null else ""
	elif available == "exit" and mission != null and not mission.planted:
		_shaft_hint.text = "The charge first."
	elif player.stance == "crawl":
		_shaft_hint.text = "Crouch or stand to use the shaft"
	elif _equipment.drag.is_dragging():
		_shaft_hint.text = "Put the body down to use the shaft"
	else:
		var climb := "Climb down" if available == "entrance" else "Climb up"
		_shaft_hint.text = "%s   %s" % [Controls.interact_label(), climb]


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or player.stance == "crawl" or player.locked or _equipment.drag.is_dragging():
		return
	var id := _nearby_shaft()
	if not id.is_empty() or (mission != null and mission.interact()):
		_equipment.ignore_held_interact()
		if not id.is_empty():
			traverse_shaft(id)
		get_viewport().set_input_as_handled()


## Physical travel between the shaft mouths.
func traverse_shaft(id: String) -> void:
	if id == "exit" and (_exited or (mission != null and not mission.planted)):
		return
	place_player(_vector(layout["shafts"][id]["to"]))
	if id == "exit":
		_exited = true
		exit_reached.emit()


func place_player(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	_camera.snap()


func _nearby_shaft() -> String:
	var at: Vector3 = player.global_position
	for id: String in layout["shafts"]:
		var origin := _vector(layout["shafts"][id]["from"])
		if absf(at.y - origin.y) < 0.55 and at.distance_to(origin) <= SHAFT_REACH:
			return id
	return ""


func surface_conceals(target: Node3D, observer: Vector3) -> bool:
	var at := target.global_position
	var distance := observer.distance_to(at)
	if target.stance == "stand" or distance <= 1.3:
		return false
	if distance > 3.0 and $Locations/Ditch.contains(at + Vector3.UP * 0.1) and at.y < -0.75:
		return true
	if target.stance == "crawl":
		for id in ["G1", "G2", "G3"]:
			if _locations.get_node(id).contains(at + Vector3.UP * 0.1):
				return true
	return false


func _on_zone_changed(_zone_name: String, fog_preset: String) -> void:
	var underground := fog_preset == "tunnel"
	_fog.apply_preset("slice_" + fog_preset)
	_sun.visible = not underground
	# The shafts separate these views. Keep both sets of collision bodies active.
	for section: Node3D in _geometry.get_children():
		section.visible = str(section.name).begins_with("Tunnel") == underground
	for light: OmniLight3D in _surface_lights:
		light.visible = not underground
	for light: OmniLight3D in _tunnel_lights:
		light.visible = underground
	_fog.environment.ambient_light_color = Color("#C7A18A") if underground else Color("#B4C7AF")
	_fog.environment.ambient_light_energy = 0.64 if underground else 0.72


func _marker(id: String, at: Array) -> Marker3D:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = _vector(at)
	_locations.add_child(marker)
	return marker


func _volume(id: String, bounds: Dictionary, area: Area3D) -> void:
	var low := _vector(bounds["min"])
	var high := _vector(bounds["max"])
	area.name = id
	area.position = (low + high) / 2.0
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	var volume := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = high - low
	if area is HidingVolume:
		area.bounds = AABB(low, box.size)
	volume.shape = box
	area.add_child(volume)
	_locations.add_child(area)


func _ration_model(marker: Marker3D) -> void:
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.36, 0.18, 0.26)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#C6A971")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mesh.material = material
	piece.mesh = mesh
	piece.position.y = 0.09
	piece.rotation.y = 0.28
	marker.add_child(piece)


func _lamp(at: Vector3, reach: float, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#F4D58A")
	light.light_energy = energy
	light.omni_range = reach
	if at.y < -1.0:
		_tunnel_lights.append(light)
	else:
		_surface_lights.append(light)
	add_child(light)


func _add_hint() -> void:
	# Attach to the same viewport as Khai so it scales with the pixel render.
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var hint_row := CenterContainer.new()
	hint_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_row.offset_top = -53
	hint_row.offset_bottom = -18
	hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(hint_row)
	_shaft_hint.add_theme_font_size_override("font_size", 19)
	_shaft_hint.add_theme_constant_override("outline_size", 7)
	hint_row.add_child(_shaft_hint)


func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])
