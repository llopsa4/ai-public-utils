extends Node
## Shakes its parent Camera3D through h_offset and v_offset, in whole pixels of the room image so
## the pixel grid stays intact. The strongest shake wins; it decays to nothing over its time. Keeps
## running while the game is paused so the camera always settles. Built by fx.gd.

var _pixels := 0.0
var _seconds := 0.0
var _left := 0.0
var _pixel := 0.05


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func add(pixels: float, seconds: float, pixel: float) -> void:
	if seconds <= 0.0 or pixels < strength():
		return
	_pixels = pixels
	_seconds = seconds
	_left = seconds
	_pixel = pixel


## The current amplitude in pixels.
func strength() -> float:
	return _pixels * (_left / _seconds) if _left > 0.0 else 0.0


func _process(delta: float) -> void:
	var camera := get_parent() as Camera3D
	if camera == null:
		return
	if _left <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	var amplitude := strength()
	_left = maxf(_left - delta, 0.0)
	camera.h_offset = roundf(randf_range(-amplitude, amplitude)) * _pixel
	camera.v_offset = roundf(randf_range(-amplitude, amplitude)) * _pixel
