extends MeshInstance3D
## The gunship's lane warning (DESIGN §18): one thin amber line per bolt of the coming volley, drawn
## along the exact flat heading each bolt will fly, from where the bolt spawns to where it will stop:
## at the first rock or wall in its way, or at the end of its range. The lines are built once, when
## the aim locks, into a single mesh that is only shown or hidden afterwards: nothing is rebuilt per
## frame. The node is top level, so the gunship's own turning never moves it.

const Fx := preload("res://src/fx/fx.gd")
const Spread := preload("res://src/enemies/gunship_spread.gd")

## What the bolts collide with that the lines stop at: rocks and walls (physics layer 1).
const BLOCKER_MASK := 1

## One entry per lane: {"heading": Vector3, "start": Vector3, "end": Vector3}. The mesh is built from
## exactly these, so tests (and the bolts) can be compared with what is drawn.
var lanes: Array[Dictionary] = []

var _material: StandardMaterial3D


func _ready() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = _material


## The lanes a volley from `user` toward `aim_point` takes, clipped by the physics world of `user`.
## `params` are the spread ability's params (count, arc, range, spawn_offset). Pure: draws nothing.
static func plan(user: Node3D, params: Dictionary, aim_point: Variant) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var origin := user.global_position
	var space := user.get_world_3d().direct_space_state
	var spawn_offset := float(params["spawn_offset"])
	# A bolt starts with `spawn_offset` of its range already used (bolt.gd launch).
	var travel := maxf(float(params["range"]) - spawn_offset, 0.0)
	for heading: Vector3 in Spread.headings(user, params, aim_point):
		var start := origin + heading * spawn_offset
		var end := start + heading * travel
		# The bolt's first ray starts at the ship itself, so a rock inside the spawn offset stops it too.
		var query := PhysicsRayQueryParameters3D.create(origin, end, BLOCKER_MASK)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var stop: Vector3 = hit["position"]
			stop.y = origin.y
			end = start if origin.distance_to(stop) <= spawn_offset else stop
		found.append({"heading": heading, "start": start, "end": end})
	return found


## Shows `planned` lanes (from plan()) as thin amber lines. Called once per volley.
func show_lanes(planned: Array[Dictionary], look: Dictionary) -> void:
	lanes = planned
	_material.albedo_color = Fx.color(look["color"])
	var half := Fx.world_per_pixel(self) * float(look["width_pixels"]) * 0.5
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for lane: Dictionary in lanes:
		var start: Vector3 = lane["start"]
		var end: Vector3 = lane["end"]
		if start.is_equal_approx(end):
			continue
		var side := Vector3.UP.cross(lane["heading"]).normalized() * half
		var base := vertices.size()
		vertices.push_back(start - side)
		vertices.push_back(start + side)
		vertices.push_back(end + side)
		vertices.push_back(end - side)
		for corner: int in [0, 1, 2, 0, 2, 3]:
			indices.push_back(base + corner)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var built := ArrayMesh.new()
	if not vertices.is_empty():
		built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = built
	global_transform = Transform3D.IDENTITY
	visible = true


func clear() -> void:
	lanes = []
	mesh = null
	visible = false


func is_showing() -> bool:
	return visible and not lanes.is_empty()
