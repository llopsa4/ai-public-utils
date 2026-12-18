extends Node3D
## Khai's first-half equipment (DESIGN §8, §12): the suppressed pistol, the dart pistol, the
## knife, stones and explosive charges, cycled in turn, plus the flashlight toggle. Hold aim to
## raise a weapon and face the cursor's spot on the ground; fire uses it. The interaction key
## takes a guard down (knockout), drags a body and drops it, in a hiding spot if there is one.
## Put one under Khai. Tests drive it with use_at() and interact() instead of input.

signal selection_changed(item: String)
signal used(item: String, at: Vector3)

const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const StealthConfig := preload("res://src/stealth/stealth_config.gd")
const Takedown := preload("res://src/player/takedown.gd")
const Drag := preload("res://src/player/drag.gd")
const Stone := preload("res://src/weapons/stone.gd")
const Charge := preload("res://src/weapons/charge.gd")
const AIM_PROBE := 200.0
const PAD_AIM_DISTANCE := 8.0

var order: Array[String] = []
var selected: int = 0
## Rounds left per item; -1 means no limit.
var ammo: Dictionary = {}
var aiming: bool = false
## Where the weapon points: the ground or the guard under the cursor.
var aim_point: Vector3 = Vector3.ZERO
var flashlight_on: bool = false
## The flashlight is available in the first half (DESIGN §12).
var flashlight_available: bool = true
var drag := Drag.new()

var _khai: CharacterBody3D
var _view: Node
var _cooldown: float = 0.0
var _lock_left: float = 0.0
var _was_down: Dictionary = {}
var _marker: MeshInstance3D
var _light: SpotLight3D


func _ready() -> void:
	add_to_group("equipment")
	_khai = get_parent() as CharacterBody3D
	_view = _khai.get_node_or_null("Model/Visual")
	for item: String in WeaponsConfig.data()["order"]:
		order.append(item)
		ammo[item] = int(WeaponsConfig.item(item)["ammo"])
	_build_marker()
	_build_flashlight()
	remember_held_actions()


func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED:
		remember_held_actions()


func remember_held_actions() -> void:
	for action: StringName in [&"fire", &"interact", &"equip_next", &"equip_previous", &"flashlight"]:
		_was_down[action] = InputMap.has_action(action) and Input.is_action_pressed(action)


func item() -> String:
	return order[selected]


func item_data() -> Dictionary:
	return WeaponsConfig.item(item())


func cycle(step: int) -> void:
	selected = posmod(selected + step, order.size())
	selection_changed.emit(item())


func select(item_name: String) -> void:
	var index := order.find(item_name)
	if index >= 0 and index != selected:
		selected = index
		selection_changed.emit(item())


func has_ammo(item_name: String) -> bool:
	return int(ammo.get(item_name, 0)) != 0


func set_flashlight(enabled: bool) -> void:
	flashlight_on = enabled and flashlight_available
	_light.visible = flashlight_on


func _physics_process(delta: float) -> void:
	if _khai == null:
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if _lock_left > 0.0:
		_lock_left -= delta
		if _lock_left <= 0.0:
			_khai.set("locked", false)
			_set_action_clip(&"")
	drag.update()
	_update_aim()
	if _khai.can_process():
		_read_input()
	_update_flashlight()


func _read_input() -> void:
	if _pressed("equip_next"):
		cycle(1)
	if _pressed("equip_previous"):
		cycle(-1)
	if _pressed("flashlight"):
		set_flashlight(not flashlight_on)
	if _pressed("interact"):
		interact()
	if _pressed("fire"):
		var needs_aim := bool(item_data().get("needs_aim", true))
		if aiming or not needs_aim:
			use_at(aim_point)


## A level interaction used the button press before the equipment input poll.
func ignore_held_interact() -> void:
	_was_down["interact"] = true


## The prompted interaction: drop a dragged body, take down a guard from behind (knockout),
## or start dragging a body. Returns what it did: "drop", "hide", "takedown", "drag" or "".
func interact() -> String:
	if _lock_left > 0.0:
		return ""
	if drag.is_dragging():
		return "hide" if drag.drop() != null else "drop"
	var guards := get_tree().get_nodes_in_group("guards")
	var guard := Takedown.target(_khai, guards)
	if guard != null:
		_take_down(guard, false)
		return "takedown"
	var body := Drag.nearest(_khai, guards)
	if body != null and drag.start(_khai, body):
		return "drag"
	return ""


## What the interaction would do now, for the prompt: "drop", "hide", "takedown", "drag" or "".
func interaction() -> String:
	if not is_inside_tree():
		return ""
	if drag.is_dragging():
		var spot := preload("res://src/stealth/bodies_hiding_spot.gd").spot_at(get_tree(), _khai.global_position)
		return "hide" if spot != null else "drop"
	var guards := get_tree().get_nodes_in_group("guards")
	if Takedown.target(_khai, guards) != null:
		return "takedown"
	if Drag.nearest(_khai, guards) != null:
		return "drag"
	return ""


## Uses the selected item toward point. Returns false when it cannot be used now.
func use_at(point: Vector3) -> bool:
	if _cooldown > 0.0 or _lock_left > 0.0 or drag.is_dragging():
		return false
	var current := item()
	var data := item_data()
	if not has_ammo(current):
		return false
	var done := false
	match str(data["kind"]):
		"gun":
			done = _shoot(point, data)
		"knife":
			done = _stab()
		"throw":
			done = _throw(point, data)
		"charge":
			done = _plant(data)
	if not done:
		return false
	if int(ammo[current]) > 0:
		ammo[current] = int(ammo[current]) - 1
	_cooldown = float(data["interval"])
	used.emit(current, point)
	return true


func _shoot(point: Vector3, data: Dictionary) -> bool:
	var origin := _muzzle()
	var target := point
	if not _is_on_guard(point):
		target = point + Vector3.UP * float(WeaponsConfig.section("aim")["muzzle_height"]) * 0.8
	var direction := target - origin
	if direction.length() < 0.01:
		direction = _forward()
	var end := origin + direction.normalized() * float(data["range"])
	var mask := int(StealthConfig.data()["world_mask"]) | int(StealthConfig.data()["guard_layer"])
	var query := PhysicsRayQueryParameters3D.create(origin, end, mask, [_khai.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_noise(_khai.global_position, float(data["noise"]))
	if hit.is_empty():
		return true
	var collider: Object = hit["collider"]
	if collider != null and collider.has_method("knock_out"):
		if bool(data["lethal"]):
			collider.call("kill")
		else:
			collider.call("hit_by_dart")
	else:
		_noise(hit["position"], float(data["impact_noise"]))
	return true


## A lethal knife strike: from behind on a guard who is not alerted, or on a downed body.
func _stab() -> bool:
	var guards := get_tree().get_nodes_in_group("guards")
	var guard := Takedown.target(_khai, guards)
	if guard != null:
		_take_down(guard, true)
		return true
	var body := Drag.nearest(_khai, guards)
	if body != null and str(body.get("condition")) == "knocked_out":
		body.call("kill")
		_lock(float(WeaponsConfig.section("takedown")["lock_time"]))
		return true
	return false


func _throw(point: Vector3, data: Dictionary) -> bool:
	var landing := stone_landing(point)
	var stone := Stone.new()
	_scene_root().add_child(stone)
	stone.launch(_muzzle(), landing, float(data["flight_time"]), float(data["noise"]), _director())
	return true


## Where a stone thrown at point lands: no farther than the item's maximum distance.
func stone_landing(point: Vector3) -> Vector3:
	var offset := point - _khai.global_position
	offset.y = 0.0
	var limit := float(WeaponsConfig.item("stones")["max_distance"])
	var landing := _khai.global_position + offset.limit_length(limit)
	landing.y = point.y if offset.length() <= limit else _khai.global_position.y
	return landing


func _plant(data: Dictionary) -> bool:
	var charge := Charge.new()
	var at := _khai.global_position + _forward() * float(data["place_distance"])
	_scene_root().add_child(charge)
	charge.global_position = at
	charge.arm(float(data["fuse"]), float(data["blast_radius"]), float(data["noise"]), _director())
	return true


func _take_down(guard: Node, lethal: bool) -> void:
	Takedown.perform(guard, lethal, _director())
	_lock(float(WeaponsConfig.section("takedown")["lock_time"]))
	_set_action_clip(&"takedown")


func _lock(seconds: float) -> void:
	_lock_left = seconds
	_khai.set("locked", true)


func _update_aim() -> void:
	var pad_direction: Vector3 = _khai.call("pad_aim_direction")
	var mouse_aim := Input.is_action_pressed("aim") and _khai.can_process()
	aiming = (mouse_aim or not pad_direction.is_zero_approx()) and not drag.is_dragging()
	if aiming:
		if not pad_direction.is_zero_approx() and not bool(_khai.get("first_person")):
			aim_point = _khai.global_position + Vector3(pad_direction.x, 0.0, pad_direction.z).normalized() * PAD_AIM_DISTANCE
		else:
			aim_point = _probe_aim()
	var face := mouse_aim and aiming and not bool(_khai.get("first_person")) and pad_direction.is_zero_approx()
	_khai.set("aim_override", face)
	if face:
		var to := aim_point - _khai.global_position
		to.y = 0.0
		if to.length() > 0.05:
			_khai.set("aim_override_yaw", atan2(-to.x, -to.z))
	var shown := aiming and not bool(_khai.get("first_person"))
	_marker.visible = shown
	if shown:
		var at := stone_landing(aim_point) if str(item_data()["kind"]) == "throw" else aim_point
		_marker.global_position = at + Vector3.UP * 0.04
	if _lock_left <= 0.0:
		var gun := aiming and str(item_data()["kind"]) == "gun"
		var still := Vector3(_khai.velocity.x, 0.0, _khai.velocity.z).length() < 0.1
		_set_action_clip(&"aim" if gun and still else &"")


## The world point under the cursor (third person) or straight ahead (first person).
func _probe_aim() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return _khai.global_position + _forward() * PAD_AIM_DISTANCE
	var origin: Vector3
	var direction: Vector3
	if bool(_khai.get("first_person")):
		origin = camera.global_position
		direction = -camera.global_basis.z
	else:
		var mouse := get_viewport().get_mouse_position()
		origin = camera.project_ray_origin(mouse)
		direction = camera.project_ray_normal(mouse)
	var mask := int(StealthConfig.data()["world_mask"]) | int(StealthConfig.data()["guard_layer"])
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * AIM_PROBE, mask, [_khai.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return hit["position"]
	var ground: Variant = Plane(Vector3.UP, _khai.global_position.y).intersects_ray(origin, direction)
	return ground if ground != null else origin + direction * 20.0


func _is_on_guard(point: Vector3) -> bool:
	for guard: Node in get_tree().get_nodes_in_group("guards"):
		var offset := point - (guard as Node3D).global_position
		if Vector2(offset.x, offset.z).length() <= 0.45 and offset.y > 0.05 and offset.y < 1.9:
			return true
	return false


func _muzzle() -> Vector3:
	if bool(_khai.get("first_person")):
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			return camera.global_position
	return _khai.global_position + Vector3.UP * float(WeaponsConfig.section("aim")["muzzle_height"])


func _forward() -> Vector3:
	var yaw := float(_khai.get("facing_yaw"))
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func _noise(at: Vector3, radius: float) -> void:
	var director := _director()
	if director != null:
		director.call("make_noise", at, radius)


func _director() -> Node:
	return get_tree().get_first_node_in_group("stealth_director")


func _scene_root() -> Node:
	var director := _director()
	return director if director != null else _khai.get_parent()


func _set_action_clip(clip: StringName) -> void:
	if _view != null and _view.get("action_clip") != clip:
		_view.set("action_clip", clip)


func _pressed(action: StringName) -> bool:
	var down := InputMap.has_action(action) and Input.is_action_pressed(action)
	var was := bool(_was_down.get(action, false))
	_was_down[action] = down
	return down and not was


func _update_flashlight() -> void:
	if not flashlight_on:
		return
	var settings := WeaponsConfig.section("flashlight")
	_light.global_position = _khai.global_position + Vector3.UP * float(settings["height"])
	var pitch := float(_khai.get("pitch")) if bool(_khai.get("first_person")) else -0.12
	_light.global_basis = Basis.from_euler(Vector3(pitch, float(_khai.get("facing_yaw")), 0.0))


func _build_marker() -> void:
	var aim := WeaponsConfig.section("aim")
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = WeaponsConfig.color(aim["marker_color"])
	material.no_depth_test = true
	material.render_priority = 2
	var ring := TorusMesh.new()
	ring.outer_radius = float(aim["marker_radius"])
	ring.inner_radius = float(aim["marker_radius"]) * 0.7
	ring.rings = 16
	ring.ring_segments = 4
	ring.material = material
	_marker = MeshInstance3D.new()
	_marker.name = "AimMarker"
	_marker.mesh = ring
	_marker.top_level = true
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.visible = false
	add_child(_marker)


func _build_flashlight() -> void:
	var settings := WeaponsConfig.section("flashlight")
	_light = SpotLight3D.new()
	_light.name = "Flashlight"
	_light.top_level = true
	_light.spot_range = float(settings["range"])
	_light.spot_angle = float(settings["angle_degrees"])
	_light.light_energy = float(settings["energy"])
	_light.light_color = WeaponsConfig.color(settings["color"])
	_light.visible = false
	add_child(_light)
