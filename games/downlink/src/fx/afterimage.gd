extends Node3D
## A see-through teal copy of a ship that fades out where the ship was (one step of the dash
## streak). Its child is a duplicate of the ship's Visual. Built by fx.gd.

var _seconds := 0.2
var _age := 0.0
var _alpha := 0.5
var _material: StandardMaterial3D


func setup(color: Color, seconds: float) -> void:
	_seconds = seconds
	_alpha = color.a
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Depth first, so only the nearest surface shows: a clean silhouette, not a cloud of panels.
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_material.albedo_color = color
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_age += delta
	if _age >= _seconds:
		queue_free()
		return
	_material.albedo_color.a = _alpha * (1.0 - _age / _seconds)
