extends MeshInstance3D
## A noise drawn on the ground (DESIGN §9): a ring that grows to the noise's reach and fades.
## Guards inside the ring heard it.

const Config := preload("res://src/stealth/stealth_config.gd")
const SEGMENTS := 40

var radius: float = 1.0

var _immediate := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _settings: Dictionary = {}
var _age: float = 0.0


## Call after adding the ring to the tree.
func start(at: Vector3, reach: float) -> void:
	_settings = Config.section("noise_ring")
	radius = reach
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.05)
	mesh = _immediate
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.render_priority = 1
	material_override = _material
	_draw(0.0)


func _process(delta: float) -> void:
	_age += delta
	var duration := float(_settings["duration"])
	if _age >= duration:
		queue_free()
		return
	_draw(_age / duration)


func _draw(progress: float) -> void:
	var grown := 1.0 - pow(1.0 - progress, 2.0)
	var start_fraction := float(_settings["start_fraction"])
	var current := radius * lerpf(start_fraction, 1.0, grown)
	var half_width := float(_settings["width"]) * 0.5
	var ring_color := Config.color(_settings["color"])
	ring_color.a *= 1.0 - progress
	_material.albedo_color = ring_color
	_immediate.clear_surfaces()
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in SEGMENTS:
		var a := TAU * float(index) / SEGMENTS
		var b := TAU * float(index + 1) / SEGMENTS
		var inner_a := Vector3(cos(a), 0.0, sin(a)) * (current - half_width)
		var outer_a := Vector3(cos(a), 0.0, sin(a)) * (current + half_width)
		var inner_b := Vector3(cos(b), 0.0, sin(b)) * (current - half_width)
		var outer_b := Vector3(cos(b), 0.0, sin(b)) * (current + half_width)
		_immediate.surface_add_vertex(inner_a)
		_immediate.surface_add_vertex(outer_a)
		_immediate.surface_add_vertex(outer_b)
		_immediate.surface_add_vertex(inner_a)
		_immediate.surface_add_vertex(outer_b)
		_immediate.surface_add_vertex(inner_b)
	_immediate.surface_end()
