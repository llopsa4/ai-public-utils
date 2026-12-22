extends Node3D
## An exit beacon (DESIGN §18): it lights up at its room's fixed spot once a room is clear, and
## flying the leader into it takes that route. From room 4 each beacon carries a route reward, shown
## by a floating icon and its name.

signal entered

const LABEL_FONT := preload("res://art/fonts/Barlow-SemiBold.ttf")
const ICON_COLORS := {
	"chevron": Color(0.49, 0.91, 1.0),
	"cross": Color(0.63, 1.0, 0.74),
	"diamond": Color(0.87, 0.74, 1.0),
	"stack": Color(1.0, 0.86, 0.52),
}
const ICON_HEIGHT := 3.25
const BAR := Vector2(0.44, 0.13)

## Ground distance from the beacon's centre that counts as flying into it.
@export var radius := 1.2
## The ship that can take the beacon (the leader).
var ship: Node3D
## The route reward id from data/rewards.json; "" for a plain beacon.
var reward := ""
## The reward's display name, shown under its icon.
var reward_name := ""
## The icon shape from data/rewards.json: "chevron", "cross", "diamond" or "stack".
var icon_shape := ""

var _taken := false
var _armed := true
var _clock := 0.0
var _icon: Node3D

@onready var _ring: Node3D = $Ring
@onready var _cap: MeshInstance3D = $Cap


func _ready() -> void:
	if is_instance_valid(ship):
		_armed = not _ship_in_range()
	if reward != "":
		_build_icon()


func _physics_process(delta: float) -> void:
	_clock += delta
	var pulse := 0.5 + 0.5 * sin(_clock * TAU * 0.8)
	_ring.scale = Vector3.ONE * (0.9 + 0.2 * pulse)
	_cap.transparency = 0.35 * (1.0 - pulse)
	if _icon != null:
		_icon.position.y = ICON_HEIGHT + 0.08 * sin(_clock * TAU * 0.5)
	if _taken or ship == null or not is_instance_valid(ship):
		return
	if not _ship_in_range():
		_armed = true
	elif _armed:
		_taken = true
		entered.emit()


func _ship_in_range() -> bool:
	var offset := ship.global_position - global_position
	return Vector2(offset.x, offset.z).length_squared() <= radius * radius


func is_taken() -> bool:
	return _taken


func icon() -> Node3D:
	return _icon


## A flat icon that faces the isometric camera, with the reward's name beneath it.
func _build_icon() -> void:
	_icon = Node3D.new()
	_icon.name = "RewardIcon"
	_icon.position.y = ICON_HEIGHT
	add_child(_icon)
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_icon.global_basis = camera.global_basis
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var color: Color = ICON_COLORS.get(icon_shape, Color.WHITE)
	material.albedo_color = color
	var backing := StandardMaterial3D.new()
	backing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	backing.albedo_color = Color(0.035, 0.09, 0.105)
	_bar(backing, Vector2.ZERO, 45.0, 0.65, 0.65, -0.07)
	match icon_shape:
		"cross":
			_bar(material, Vector2.ZERO, 0.0, BAR.x * 1.2)
			_bar(material, Vector2.ZERO, 90.0, BAR.x * 1.2)
		"chevron":
			for rise in [0.13, -0.11]:
				_bar(material, Vector2(-0.12, rise), 45.0, BAR.x * 0.8)
				_bar(material, Vector2(0.12, rise), -45.0, BAR.x * 0.8)
		"diamond":
			_bar(material, Vector2.ZERO, 45.0, BAR.x * 0.85, BAR.x * 0.85)
		"stack":
			# Three plates of scrap, slightly offset, for Salvage.
			for plate: Vector3 in [Vector3(-0.04, 0.16, 0.0), Vector3(0.05, 0.0, 0.0), Vector3(-0.02, -0.16, 0.0)]:
				_bar(material, Vector2(plate.x, plate.y), 0.0, BAR.x * 1.5, BAR.y * 0.85)
		_:
			push_error("Unknown reward icon: " + icon_shape)

	var label := Label3D.new()
	label.name = "RewardName"
	label.text = reward_name.to_upper()
	label.font = LABEL_FONT
	label.font_size = 18
	label.pixel_size = 0.025
	label.outline_size = 4
	label.outline_modulate = Color(0.04, 0.06, 0.07, 0.9)
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.position = Vector3(0.0, -0.48, 0.0)
	_icon.add_child(label)


## One flat bar of the icon, in the icon's camera-facing plane.
func _bar(material: Material, at: Vector2, degrees: float, length: float, height := BAR.y, depth := 0.0) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(length, height, 0.06)
	mesh.material = material
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = Vector3(at.x, at.y, depth)
	bar.rotation_degrees.z = degrees
	_icon.add_child(bar)
