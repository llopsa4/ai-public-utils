class_name ScreenShake
extends Node
## Camera shake (P18, DESIGN §13/§14). `kick(amount)` adds trauma (0..1); the picture is shifted by
## `max_offset * trauma²` metres with the camera's own `h_offset` / `v_offset`, so SideCamera's follow
## and room logic never see it. Trauma drains at `decay` per second. Nothing happens while the
## "screen shake" setting is off, and a paused game shows a still picture.

var trauma := 0.0
## The shift applied to the camera right now, in metres (x right, y up); tests read it.
var offset := Vector2.ZERO
var max_offset := 0.6
var decay := 2.2

var _camera: Camera3D
var _time := 0.0


func _init() -> void:
	# Runs while paused so it can put the picture back instead of freezing it off-centre.
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(config: Dictionary) -> void:
	max_offset = float(config["max_offset"])
	decay = float(config["decay"])


## Adds trauma; ignored when the player switched shake off.
func kick(amount: float) -> void:
	if not Settings.screen_shake_enabled():
		return
	trauma = minf(trauma + amount, 1.0)


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if get_tree().paused or not Settings.screen_shake_enabled():
		trauma = 0.0
	if trauma <= 0.0:
		if offset != Vector2.ZERO:
			_apply(Vector2.ZERO)
		return
	_time += delta
	var strength := max_offset * trauma * trauma
	_apply(Vector2(sin(_time * 53.0), sin(_time * 67.0 + 1.7)) * strength)
	trauma = maxf(trauma - decay * delta, 0.0)
	if trauma == 0.0:
		_apply(Vector2.ZERO)


func _apply(shift: Vector2) -> void:
	offset = shift
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
	if _camera != null:
		_camera.h_offset = shift.x
		_camera.v_offset = shift.y
