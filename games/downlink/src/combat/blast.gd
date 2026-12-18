extends MeshInstance3D
## A brief expanding flash where a missile or a ship explodes. Visual only.

const DURATION := 0.3

var radius := 1.0
var _age := 0.0
var _material: StandardMaterial3D


static func spawn(parent: Node, at: Vector3, blast_radius: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var blast: MeshInstance3D = load("res://src/combat/blast.gd").new()
	blast.radius = blast_radius
	parent.add_child(blast)
	blast.global_position = at


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(1.0, 0.68, 0.3, 0.85)
	sphere.material = _material
	mesh = sphere
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scale = Vector3.ONE * radius * 0.3


func _process(delta: float) -> void:
	_age += delta
	var t := clampf(_age / DURATION, 0.0, 1.0)
	scale = Vector3.ONE * radius * lerpf(0.3, 1.0, sqrt(t))
	_material.albedo_color.a = 0.85 * (1.0 - t)
	if t >= 1.0:
		queue_free()
