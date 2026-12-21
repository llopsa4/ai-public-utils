extends Node3D
## One debris chunk from a destroyed fighter: thrown up and out, tumbling, it bounces once on the
## floor, rests, then sinks away. Visual only, no collision. Built by fx.gd.

const FLOOR := 0.06

var velocity := Vector3.ZERO
var _spin_axis := Vector3.UP
var _spin_rate := 0.0
var _gravity := 14.0
var _bounce := 0.3
var _rest := 8.0
var _sink := 0.6
var _resting := false
var _rest_age := 0.0


func setup(config: Dictionary) -> void:
	var heading := randf() * TAU
	var up: Array = config["up_speed"]
	var out: Array = config["out_speed"]
	var spin: Array = config["spin_degrees"]
	velocity = Vector3(cos(heading), 0.0, sin(heading)) * randf_range(float(out[0]), float(out[1]))
	velocity.y = randf_range(float(up[0]), float(up[1]))
	_spin_axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
	if _spin_axis == Vector3.ZERO:
		_spin_axis = Vector3.UP
	_spin_rate = deg_to_rad(randf_range(float(spin[0]), float(spin[1])))
	_gravity = float(config["gravity"])
	_bounce = float(config["bounce"])
	_rest = float(config["rest_seconds"])
	_sink = float(config["sink_seconds"])
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func is_resting() -> bool:
	return _resting


func _physics_process(delta: float) -> void:
	if _resting:
		_rest_age += delta
		if _rest_age > _rest:
			var sunk := (_rest_age - _rest) / _sink
			if sunk >= 1.0:
				queue_free()
				return
			scale = Vector3.ONE * (1.0 - sunk)
		return
	velocity.y -= _gravity * delta
	global_position += velocity * delta
	rotate(_spin_axis, _spin_rate * delta)
	if global_position.y <= FLOOR and velocity.y < 0.0:
		global_position.y = FLOOR
		if -velocity.y > 2.0:
			velocity = Vector3(velocity.x * 0.5, -velocity.y * _bounce, velocity.z * 0.5)
			_spin_rate *= 0.5
		else:
			_resting = true
