extends Label3D
## The "?" or "!" over a guard's head (DESIGN §9). It pops in, stays for a moment and hides.
## It draws over walls so it reads from the elevated camera.

const Config := preload("res://src/stealth/stealth_config.gd")

var _settings: Dictionary = {}
var _age: float = 0.0


func _ready() -> void:
	_settings = Config.section("marker")
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	font_size = int(_settings["font_size"])
	pixel_size = float(_settings["pixel_size"])
	outline_size = 14
	outline_modulate = Color(0.05, 0.05, 0.05)
	render_priority = 2
	position.y = float(_settings["height"])
	visible = false


func show_mark(mark: String, mark_color: Color) -> void:
	text = mark
	modulate = mark_color
	_age = 0.0
	visible = true
	scale = Vector3.ONE * 1.8


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	var pop := clampf(_age / float(_settings["pop_time"]), 0.0, 1.0)
	scale = Vector3.ONE * lerpf(1.8, 1.0, pop)
	if _age >= float(_settings["duration"]):
		visible = false
