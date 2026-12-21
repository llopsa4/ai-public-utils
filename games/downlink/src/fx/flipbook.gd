extends Sprite3D
## One D15 flipbook played once on a camera-facing billboard, then freed. Cells are read in
## row-major order from an atlas with a fixed number of columns. Built by fx.gd, which passes the
## loaded atlas.

var _frames := 1
var _frame_seconds := 0.05
var _delay := 0.0
var _age := 0.0


func setup(config: Dictionary, atlas: Texture2D, pixel: float, delay: float) -> void:
	texture = atlas
	hframes = int(config["columns"])
	_frames = int(config["frames"])
	vframes = ceili(float(_frames) / float(hframes))
	_frame_seconds = float(config["frame_seconds"])
	_delay = delay
	frame = 0
	pixel_size = pixel
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shaded = false
	no_depth_test = not bool(config.get("depth_test", false))
	render_priority = 10
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = delay <= 0.0


## Seconds from spawning to the last frame.
func duration() -> float:
	return _delay + _frames * _frame_seconds


func _process(delta: float) -> void:
	_age += delta
	var played := _age - _delay
	if played < 0.0:
		return
	var index := int(played / _frame_seconds)
	if index >= _frames:
		queue_free()
		return
	visible = true
	frame = index
