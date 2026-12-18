extends Control
## The seismic sensor's round scope in the bottom-left corner (DESIGN §11). Khai sits at the
## centre and each moving guard in range is a blip, with no facing. Up on the scope is the way
## the camera looks. It follows the level's stealth director for its guards and Khai.

const HudConfig := preload("res://src/hud/hud_config.gd")
const Sensor := preload("res://src/hud/seismic_sensor.gd")
const Controls := preload("res://src/player/controls.gd")

var sensor: Sensor
var director: Node

var _scope: Dictionary = {}
var _style: Dictionary = {}
var _view_yaw: float = 0.0


func _ready() -> void:
	Controls.register_defaults()
	_scope = HudConfig.section("scope")
	_style = HudConfig.section("style")
	sensor = Sensor.new()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(Controls.SENSOR_TOGGLE) and not event.is_echo():
		visible = not visible
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(director) or not director.is_inside_tree():
		director = get_tree().get_first_node_in_group("stealth_director")
		if director == null:
			return
	var target := director.get("target") as Node3D
	if target == null:
		return
	_view_yaw = _camera_yaw(target)
	sensor.update(delta, target.global_position, director.get("guards"))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var radius := float(_scope["radius"])
	var centre := scope_centre()
	var disc_color := HudConfig.color(_scope["disc_color"])
	var ring_color := HudConfig.color(_scope["ring_color"])
	var cross_color := HudConfig.color(_scope["cross_color"])
	draw_circle(centre, radius + 6.0, HudConfig.color(_style["panel_border"]))
	draw_circle(centre, radius + 3.0, HudConfig.color(_style["panel_bg"]).darkened(0.4))
	draw_circle(centre, radius, disc_color)
	var rings := int(_scope["ring_count"])
	for ring in range(1, rings + 1):
		draw_arc(centre, radius * ring / rings, 0.0, TAU, 48, ring_color, 2.0, true)
	draw_line(centre - Vector2(radius, 0.0), centre + Vector2(radius, 0.0), cross_color, 1.0)
	draw_line(centre - Vector2(0.0, radius), centre + Vector2(0.0, radius), cross_color, 1.0)

	var origin := _origin()
	var blip_color := HudConfig.color(_scope["blip_color"])
	var blip_radius := float(_scope["blip_radius"])
	for blip in sensor.blips:
		var offset := sensor.scope_offset(blip, origin, _view_yaw) / sensor.range_metres()
		var fade := 1.0 - float(blip["age"]) / sensor.fade_time()
		var shown := blip_color
		shown.a = clampf(fade, 0.0, 1.0)
		var at := centre + Vector2(offset.x, -offset.y) * radius
		draw_circle(at, blip_radius * (0.6 + 0.4 * fade), shown)
	var khai := float(_scope["khai_size"])
	var khai_color := HudConfig.color(_scope["khai_color"])
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(0.0, -khai * 1.4),
		centre + Vector2(khai, khai),
		centre + Vector2(-khai, khai),
	]), khai_color)

	var font := get_theme_default_font()
	var text := str(_scope["label"])
	var size := int(_style["font_size"]) - 6
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var text_at := Vector2(centre.x - text_width * 0.5, centre.y - radius - 14.0)
	draw_string_outline(font, text_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, HudConfig.color(_style["text_outline"]))
	draw_string(font, text_at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, HudConfig.color(_style["text"]))


func scope_centre() -> Vector2:
	var margin := float(_style["margin"])
	var radius := float(_scope["radius"])
	return Vector2(margin + radius + 6.0, size.y - margin - radius - 6.0)


func _origin() -> Vector3:
	if not is_instance_valid(director) or not director.is_inside_tree():
		return Vector3.ZERO
	var target := director.get("target") as Node3D
	return target.global_position if target != null else Vector3.ZERO


func _camera_yaw(target: Node3D) -> float:
	var camera := target.get_viewport().get_camera_3d()
	if camera == null:
		return 0.0
	var forward := -camera.global_transform.basis.z
	return atan2(-forward.x, -forward.z)
