extends Camera3D
## Elevated third-person camera behind Khai, and his first-person view (DESIGN §7).
## Each zone in data/camera_zones.json sets the tilt, distance and field of view, and the
## camera blends between zones. Add it as a child of the player scene.

signal zone_changed(zone_name: String, fog_preset: String)

const ZONES_PATH := "res://data/camera_zones.json"

var zone_name: String = ""
## The blended values in use: tilt_degrees, distance, look_ahead and fov.
var blended: Dictionary = {}

var _config: Dictionary = {}
var _player: Node3D
## The fog preset (data/fog.json) that belongs to the active zone.
var fog_preset: String = ""


func _ready() -> void:
	top_level = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ZONES_PATH))
	if data is not Dictionary:
		push_error("Cannot read camera zones from " + ZONES_PATH)
		return
	_config = data
	_player = get_parent() as Node3D
	if _player == null:
		push_error("The follow camera must be a child of the player.")
		return
	if _player.has_signal("first_person_changed"):
		_player.connect("first_person_changed", _on_first_person_changed)
	snap()


func _process(delta: float) -> void:
	if not _config.is_empty() and _player != null:
		update_camera(delta)


## The zone settings that apply at a world position. Falls back to the default zone.
func zone_at(position: Vector3) -> Dictionary:
	for zone: Dictionary in _config.get("zones", []):
		if zone.has("level_group") and not _player.get_parent().is_in_group(zone["level_group"]):
			continue
		var low := _vector(zone["min"])
		var box := AABB(low, _vector(zone["max"]) - low)
		if box.has_point(position):
			return zone
	return _config["default"]


func snap() -> void:
	var zone := zone_at(_player.global_position + Vector3.UP * 0.5)
	_enter_zone(zone)
	blended = _zone_values(zone)
	update_camera(0.0, true)


func update_camera(delta: float, instant: bool = false) -> void:
	var zone := zone_at(_player.global_position + Vector3.UP * 0.5)
	_enter_zone(zone)
	var follow: Dictionary = _config["follow"]
	var blend := 1.0 if instant else 1.0 - exp(-float(follow["zone_blend_speed"]) * delta)
	var goal := _zone_values(zone)
	for key: String in goal:
		blended[key] = lerpf(float(blended[key]), float(goal[key]), blend)

	if bool(_player.get("first_person")):
		_place_first_person(float(follow["first_person_fov"]))
	else:
		_place_third_person(follow, delta, instant)


func _place_third_person(follow: Dictionary, delta: float, instant: bool) -> void:
	var yaw := float(_player.get("view_yaw"))
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var pivot := _player.global_position + Vector3.UP * float(blended["pivot_height"])
	var tilt := deg_to_rad(float(blended["tilt_degrees"]))
	var offset := (-forward * cos(tilt) + Vector3.UP * sin(tilt)) * float(blended["distance"])
	var wanted := _pull_in_from_walls(pivot, pivot + offset, follow)
	var smoothing := 1.0 if instant else 1.0 - exp(-float(follow["position_smoothing"]) * delta)
	global_position = wanted if instant else global_position.lerp(wanted, smoothing)
	fov = float(blended["fov"])
	look_at(pivot + forward * float(blended["look_ahead"]))


func _place_first_person(first_person_fov: float) -> void:
	var yaw := float(_player.get("facing_yaw"))
	var pitch := float(_player.get("pitch"))
	var eye := _player.global_position + Vector3.UP * float(_player.call("eye_height"))
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), eye)
	fov = first_person_fov


## Moves the camera toward the pivot when a wall sits between them.
func _pull_in_from_walls(pivot: Vector3, wanted: Vector3, follow: Dictionary) -> Vector3:
	if not is_inside_tree():
		return wanted
	# Level geometry only (layer 1): guards walking past must not pull the camera in.
	var query := PhysicsRayQueryParameters3D.create(pivot, wanted, 1)
	if _player is CollisionObject3D:
		query.exclude = [(_player as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var hit_position: Vector3 = hit["position"]
	var toward_pivot := (pivot - wanted).normalized()
	var pulled := hit_position + toward_pivot * float(follow["collision_margin"])
	var minimum := pivot + (wanted - pivot).normalized() * float(follow["min_distance"])
	return minimum if pivot.distance_to(pulled) < float(follow["min_distance"]) else pulled


func _enter_zone(zone: Dictionary) -> void:
	var zone_label := str(zone["name"])
	if zone_label == zone_name:
		return
	zone_name = zone_label
	fog_preset = str(zone.get("fog", ""))
	zone_changed.emit(zone_name, fog_preset)


func _zone_values(zone: Dictionary) -> Dictionary:
	return {
		"tilt_degrees": float(zone["tilt_degrees"]),
		"distance": float(zone["distance"]),
		"look_ahead": float(zone["look_ahead"]),
		"fov": float(zone["fov"]),
		"pivot_height": float(zone.get("pivot_height", _config["follow"]["pivot_height"])),
	}


func _vector(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


func _on_first_person_changed(_enabled: bool) -> void:
	snap()
