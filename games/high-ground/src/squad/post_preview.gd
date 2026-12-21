class_name PostPreview
extends Node3D
## Draws the firing cones in world space: a yellow one that follows the cursor while a perch order is
## being previewed, and a cyan one with a post marker for each assigned post (a ground post, a settled
## perch, or a perch the robot is still climbing to). Everything is rebuilt from the squad each frame by
## `refresh()`, which tests can call directly.

const LIFT := 0.05  ## keeps flat shapes just above the surface they sit on
const ARC_SEGMENTS := 14
const PREVIEW_FILL := Color(1.0, 0.92, 0.35, 0.30)
const PREVIEW_EDGE := Color(1.0, 0.95, 0.5, 1.0)
const POST_FILL := Color(0.45, 0.85, 1.0, 0.22)
const POST_EDGE := Color(0.62, 0.92, 1.0, 1.0)

@export var squad_path: NodePath

var preview_cone: Node3D
var post_cones: Array[Node3D] = []

var _squad: Squad
var _wedge := _build_wedge()
var _outline := _build_outline()


func _ready() -> void:
	_squad = get_node_or_null(squad_path) as Squad
	preview_cone = _make_cone(PREVIEW_FILL, PREVIEW_EDGE)
	for _slot in Squad.SLOT_COUNT:
		post_cones.append(_make_cone(POST_FILL, POST_EDGE))


func _process(_delta: float) -> void:
	refresh()


## Update every cone from the squad's current orders.
func refresh() -> void:
	if _squad == null:
		return
	var showing_preview := _squad.pending_robot != null
	preview_cone.visible = showing_preview
	if showing_preview:
		_place(preview_cone, _squad.pending_perch.slot_position(), _squad.pending_aim(),
				_squad.pending_robot.weapon_range)
	for slot in post_cones.size():
		var robot := _squad.get_robot(slot)
		var shown := robot != null and robot.post_direction != Vector3.ZERO
		if shown:
			var origin := robot.perch.slot_position() if robot.perch != null \
					else Vector3(robot.global_position.x, 0.0, robot.global_position.z)
			_place(post_cones[slot], origin, robot.post_direction, robot.weapon_range)
		post_cones[slot].visible = shown


func _place(cone: Node3D, origin: Vector3, direction: Vector3, radius: float) -> void:
	cone.global_position = origin + Vector3(0.0, LIFT, 0.0)
	cone.rotation = Vector3(0.0, atan2(-direction.x, -direction.z), 0.0)
	cone.get_node("Shape").scale = Vector3(radius, 1.0, radius)


# A cone is a node with a unit-radius 90-degree wedge ("Shape", pointing along -Z, scaled to the weapon
# range) and a post marker disk at its origin that keeps its own size.
func _make_cone(fill: Color, edge: Color) -> Node3D:
	var cone := Node3D.new()
	cone.top_level = true
	cone.visible = false
	var fill_material := StandardMaterial3D.new()
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	fill_material.albedo_color = fill
	var shape := Node3D.new()
	shape.name = "Shape"
	cone.add_child(shape)
	var fill_mesh := MeshInstance3D.new()
	fill_mesh.mesh = _wedge
	fill_mesh.material_override = fill_material
	shape.add_child(fill_mesh)
	var edge_material := StandardMaterial3D.new()
	edge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge_material.albedo_color = edge
	var edge_mesh := MeshInstance3D.new()
	edge_mesh.mesh = _outline
	edge_mesh.material_override = edge_material
	shape.add_child(edge_mesh)
	var marker := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.72
	disk.bottom_radius = 0.72
	disk.height = 0.03
	disk.radial_segments = 24
	disk.rings = 1
	marker.mesh = disk
	marker.material_override = edge_material
	cone.add_child(marker)
	add_child(cone)
	return cone


func _arc_points() -> PackedVector3Array:
	var points := PackedVector3Array()
	for index in ARC_SEGMENTS + 1:
		var angle := -Robot.POST_HALF_ANGLE + 2.0 * Robot.POST_HALF_ANGLE * float(index) / float(ARC_SEGMENTS)
		points.append(Vector3(sin(angle), 0.0, -cos(angle)))
	return points


func _build_wedge() -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.ZERO])
	vertices.append_array(_arc_points())
	var indices := PackedInt32Array()
	for index in ARC_SEGMENTS:
		indices.append_array([0, index + 1, index + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_outline() -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3.ZERO])
	vertices.append_array(_arc_points())
	vertices.append(Vector3.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINE_STRIP, arrays)
	return mesh
