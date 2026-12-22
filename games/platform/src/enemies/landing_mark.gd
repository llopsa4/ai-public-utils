class_name LandingMark
extends Node3D
## Shows where a grenade will land and how far its blast reaches: a faint column the size of the blast
## standing on a brighter strip on the floor. It brightens when the throw is locked. `top_level`, so
## it keeps its place in the world whatever it is a child of. Looks: "landing_mark" in data/fx.json.

var _look: Dictionary
var _column: MeshInstance3D
var _strip: MeshInstance3D
var _column_material: StandardMaterial3D
var _strip_material: StandardMaterial3D


func _init(width := 3.0, height := 2.0) -> void:
	top_level = true
	visible = false
	_look = Fx.load_data()["landing_mark"]
	_column_material = _material()
	_strip_material = _material()
	_column = _box(Vector3(width, height, 0.05), _column_material)
	_strip = _box(Vector3(width, float(_look["strip_height"]), float(_look["strip_depth"])), _strip_material)
	add_child(_column)
	add_child(_strip)
	_column.position.y = height * 0.5
	_strip.position.y = float(_look["strip_height"]) * 0.5


## Stand on the floor point `floor_point`; `locked` is the throw that can no longer be steered.
func show_at(floor_point: Vector2, locked: bool) -> void:
	position = Vector3(floor_point.x, floor_point.y, Fx.BURST_Z)
	visible = true
	var c: Array = _look["color"]
	_column_material.albedo_color = Color(c[0], c[1], c[2], float(_look["locked_column_alpha" if locked else "column_alpha"]))
	_strip_material.albedo_color = Color(c[0], c[1], c[2], float(_look["locked_strip_alpha" if locked else "strip_alpha"]))


func hide_mark() -> void:
	visible = false


func _material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _box(size: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
