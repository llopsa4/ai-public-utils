extends MeshInstance3D
## A ground scorch left by a missile hit. It holds for hold_seconds, fades over fade_seconds, then
## is freed. Built by fx.gd.

var _hold := 6.0
var _fade := 4.0
var _opacity := 1.0
var _age := 0.0
var _material: StandardMaterial3D


func setup(config: Dictionary, texture: Texture2D) -> void:
	_hold = float(config["hold_seconds"])
	_fade = float(config["fade_seconds"])
	_opacity = float(config["opacity"])
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * float(config["size"])
	mesh = plane
	_material = StandardMaterial3D.new()
	_material.albedo_texture = texture
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.roughness = 1.0
	_material.albedo_color = Color(1, 1, 1, _opacity)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Seconds from spawning until the scorch is gone.
func lifetime() -> float:
	return _hold + _fade


func _process(delta: float) -> void:
	_age += delta
	if _age >= _hold + _fade:
		queue_free()
		return
	if _age > _hold:
		_material.albedo_color.a = _opacity * (1.0 - (_age - _hold) / _fade)
