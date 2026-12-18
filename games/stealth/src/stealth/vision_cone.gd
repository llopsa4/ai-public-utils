extends MeshInstance3D
## A guard's vision cone drawn as a fan on the ground, cut short by walls and cover and
## coloured by the guard's state (DESIGN §9). It shows the standing reach; a crouching or
## crawling Khai is seen only nearer the guard.

const Config := preload("res://src/stealth/stealth_config.gd")

var _guard: Node3D
var _immediate := ImmediateMesh.new()
var _settings: Dictionary = {}
var _clock: float = 0.0


func setup(guard: Node3D) -> void:
	_guard = guard
	_settings = Config.section("cone")
	top_level = true
	mesh = _immediate
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 1
	material_override = material


func _process(delta: float) -> void:
	if _guard == null:
		return
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = 1.0 / float(_settings["refresh_hz"])
	rebuild()


func rebuild() -> void:
	_immediate.clear_surfaces()
	global_transform = Transform3D.IDENTITY
	if not bool(_guard.get("show_cone")) or not is_inside_tree():
		return
	var profile: Dictionary = _guard.get("profile")
	var brain: RefCounted = _guard.get("brain")
	var reach := float(profile["range"]) * float(brain.call("range_factor"))
	var half_angle := deg_to_rad(float(profile["half_angle_degrees"]))
	var facing := float(_guard.get("facing_yaw"))
	var rays := int(_settings["rays"])
	var origin := _guard.global_position + Vector3.UP * float(_settings["clip_height"])
	var floor_y := _guard.global_position.y + float(_settings["floor_offset"])
	var space := get_world_3d().direct_space_state
	var mask := int(Config.data()["world_mask"])
	var exclude: Array[RID] = [(_guard as CollisionObject3D).get_rid()]
	var points: Array[Vector3] = []
	for index in rays + 1:
		var yaw := facing - half_angle + 2.0 * half_angle * float(index) / float(rays)
		var end := origin + Vector3(-sin(yaw), 0.0, -cos(yaw)) * reach
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, mask, exclude))
		if not hit.is_empty():
			end = hit["position"]
		points.append(Vector3(end.x, floor_y, end.z))

	var colors: Dictionary = _settings["colors"]
	var inner := Config.color(colors.get(str(brain.get("state")), colors["patrol"]))
	var outer := inner
	outer.a *= float(_settings["edge_alpha_factor"])
	var center := Vector3(origin.x, floor_y, origin.z)
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in rays:
		_immediate.surface_set_color(inner)
		_immediate.surface_add_vertex(center)
		_immediate.surface_set_color(outer)
		_immediate.surface_add_vertex(points[index])
		_immediate.surface_add_vertex(points[index + 1])
	_immediate.surface_end()
