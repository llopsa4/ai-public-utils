class_name AimLine
extends MeshInstance3D
## The orange line showing where a gun is about to fire (rifleman, MG gunner). A child of the shooter;
## it thickens and brightens when the aim is locked. Looks: "aim_line" in data/fx.json.

var _look: Dictionary
var _box := BoxMesh.new()
var _material := StandardMaterial3D.new()


func _init() -> void:
	_look = Fx.load_data()["aim_line"]
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box.material = _material
	mesh = _box
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Draws the line from `from` (relative to the shooter's centre), `length` metres along `direction`.
func show_along(from: Vector2, direction: Vector2, length: float, locked: bool) -> void:
	visible = true
	length = maxf(length, 0.01)
	var width := float(_look["locked_width" if locked else "width"])
	_box.size = Vector3(length, width, width)
	var middle := from + direction * length * 0.5
	position = Vector3(middle.x, middle.y, Fx.BURST_Z)
	rotation.z = direction.angle()
	var c: Array = _look["color"]
	_material.albedo_color = Color(c[0], c[1], c[2], float(_look["locked_alpha" if locked else "alpha"]))
