extends MeshInstance3D
## A thrown stone (DESIGN §12): it flies in an arc and makes a noise where it lands, which
## draws guards to check the spot.

var _from: Vector3
var _to: Vector3
var _time: float = 0.0
var _flight: float = 0.6
var _noise: float = 0.0
var _director: Node
var landed: bool = false


func launch(from: Vector3, to: Vector3, flight_time: float, noise: float, director: Node) -> void:
	_from = from
	_to = to
	_flight = maxf(0.05, flight_time)
	_noise = noise
	_director = director
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.1, 0.12)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.albedo_color = Color(0.45, 0.42, 0.38)
	box.material = material
	mesh = box
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	global_position = from


func _physics_process(delta: float) -> void:
	if landed:
		return
	_time += delta
	var t := clampf(_time / _flight, 0.0, 1.0)
	var height := sin(t * PI) * _from.distance_to(_to) * 0.25
	global_position = _from.lerp(_to, t) + Vector3.UP * height
	if t >= 1.0:
		landed = true
		if _director != null and is_instance_valid(_director):
			_director.call("make_noise", _to, _noise)
		get_tree().create_timer(3.0).timeout.connect(queue_free)
