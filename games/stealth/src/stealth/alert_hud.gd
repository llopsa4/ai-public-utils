extends Control
## The alert phase and its timer, the red screen flash and the camera shake on alert
## (DESIGN §9). It sits over the pixel view at native resolution and follows the level's
## stealth director. The panel uses the shared HUD plate (S7).

const Config := preload("res://src/stealth/stealth_config.gd")
const HudStyle := preload("res://src/hud/hud_style.gd")

var director: Node
var phase_label: Label
var phase_panel: PanelContainer
var flash: ColorRect

var _feedback: Dictionary = {}
var _hud: Dictionary = {}
var _flash_left: float = 0.0
var _shake_left: float = 0.0
var _panel_style: StyleBoxFlat
var _shaken_camera: Camera3D


func _ready() -> void:
	_feedback = Config.section("feedback")
	_hud = Config.section("hud")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var flash_color := Config.color(_feedback["flash_color"])
	flash_color.a = 0.0
	flash.color = flash_color
	add_child(flash)

	phase_panel = PanelContainer.new()
	phase_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	phase_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	phase_panel.position = Vector2(-32.0, 24.0)
	phase_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_style = HudStyle.panel(Color(0.5, 0.5, 0.5, 1.0))
	phase_panel.add_theme_stylebox_override("panel", _panel_style)
	phase_label = Label.new()
	HudStyle.style_label(phase_label)
	phase_label.add_theme_font_size_override("font_size", int(_hud["font_size"]))
	phase_panel.add_child(phase_label)
	phase_panel.visible = false
	add_child(phase_panel)


func _process(delta: float) -> void:
	if director == null or not is_instance_valid(director):
		_connect_director()
	_update_panel()
	_update_flash(delta)
	_update_shake(delta)


func trigger_alert_feedback() -> void:
	_flash_left = float(_feedback["flash_time"])
	_shake_left = float(_feedback["shake_time"])


func _connect_director() -> void:
	director = get_tree().get_first_node_in_group("stealth_director")
	if director != null:
		director.connect("alert_raised", _on_alert_raised)


func _update_panel() -> void:
	var phase := str(director.get("phase")) if director != null else ""
	phase_panel.visible = not phase.is_empty()
	if phase.is_empty():
		return
	var colors: Dictionary = _hud["colors"]
	_panel_style.bg_color = Config.color(colors[phase])
	phase_label.text = "%s  %04.1f" % [phase.to_upper(), float(director.get("phase_time_left"))]
	phase_panel.position = Vector2(size.x - phase_panel.size.x - 32.0, 24.0)


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0:
		flash.color.a = 0.0
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	flash.color.a = float(_feedback["flash_alpha"]) * _flash_left / float(_feedback["flash_time"])


func _update_shake(delta: float) -> void:
	var camera := _camera()
	if camera != _shaken_camera and _shaken_camera != null and is_instance_valid(_shaken_camera):
		_shaken_camera.h_offset = 0.0
		_shaken_camera.v_offset = 0.0
	_shaken_camera = camera
	if camera == null:
		return
	if _shake_left <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	_shake_left = maxf(0.0, _shake_left - delta)
	var strength := float(_feedback["shake_strength"]) * _shake_left / float(_feedback["shake_time"])
	camera.h_offset = randf_range(-strength, strength)
	camera.v_offset = randf_range(-strength, strength)


func _camera() -> Camera3D:
	if director == null or not (director as Node).is_inside_tree():
		return null
	return (director as Node).get_viewport().get_camera_3d()


func _on_alert_raised(_guard: Node) -> void:
	trigger_alert_feedback()
