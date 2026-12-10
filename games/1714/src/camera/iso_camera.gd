class_name IsoCamera
extends Camera3D
## Fixed-angle orthographic camera over the front (DESIGN §4). The focus is a ground point (x, z),
## kept inside the map minus a margin; size (visible height in metres) is the zoom. Numbers and the
## candidate angles come from data/camera.json; Tab cycles the angles until the user picks one.

signal preset_changed(label: String)

const DATA_PATH := "res://data/camera.json"

@export var map_path: NodePath
@export var sun_path: NodePath

var cfg: Dictionary = {}
var bounds := Rect2()
var focus := Vector2.ZERO
var pitch_deg := 35.264
var yaw_deg := 45.0
var preset_index := 0
var _dragging := false


func _ready() -> void:
	if not cfg.is_empty():
		return
	var ground := Rect2(-500, -500, 1000, 1000)
	var map := get_node_or_null(map_path)
	if map != null and map.has_method("ground_rect"):
		ground = map.ground_rect()
	setup(load_cfg(), ground)


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("IsoCamera: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func setup(c: Dictionary, ground: Rect2) -> void:
	cfg = c
	projection = PROJECTION_ORTHOGONAL
	near = 1.0
	bounds = ground.grow(-float(c.edge_margin))
	size = float(c.start_size)
	focus = clamp_focus(Vector2(c.start_focus[0], c.start_focus[1]))
	apply_preset(0)


func apply_preset(i: int) -> void:
	var presets: Array = cfg.presets
	preset_index = posmod(i, presets.size())
	var p: Dictionary = presets[preset_index]
	pitch_deg = float(p.pitch)
	yaw_deg = float(p.yaw)
	_refresh()
	preset_changed.emit("%s    %s" % [p.name, cfg.get("hint", "")])


## Ground direction the camera looks along, as (x, z). Yaw 0 looks straight out at the Besòs (+z).
func heading() -> Vector2:
	var y := deg_to_rad(yaw_deg)
	return Vector2(sin(y), cos(y))


## Ground direction of screen-right, as (x, z).
func right_dir() -> Vector2:
	var h := heading()
	return Vector2(-h.y, h.x)


func clamp_focus(f: Vector2) -> Vector2:
	return Vector2(clampf(f.x, bounds.position.x, bounds.end.x), clampf(f.y, bounds.position.y, bounds.end.y))


func pan_ground(d: Vector2) -> void:
	focus = clamp_focus(focus + d)
	_refresh()


## Positive steps zoom out, negative zoom in.
func zoom_steps(steps: float) -> void:
	set_size_clamped(size * pow(float(cfg.zoom_step), steps))


func set_size_clamped(s: float) -> void:
	size = clampf(s, float(cfg.min_size), float(cfg.max_size))
	_refresh()


## Pans so the ground under the cursor follows a drag of `rel` pixels.
func drag_pixels(rel: Vector2, viewport_height: float) -> void:
	var m_per_px := size / maxf(viewport_height, 1.0)
	var fwd_scale := 1.0 / sin(deg_to_rad(pitch_deg))
	pan_ground(-right_dir() * rel.x * m_per_px + heading() * rel.y * m_per_px * fwd_scale)


func _refresh() -> void:
	var p := deg_to_rad(pitch_deg)
	var h := heading()
	var back := Vector3(-h.x * cos(p), sin(p), -h.y * cos(p))
	var dist := size * 2.0 + 200.0
	var target := Vector3(focus.x, 0.0, focus.y)
	transform = Transform3D(Basis.looking_at(-back, Vector3.UP), target + back * dist)
	far = dist * 2.0 + size * 2.0
	var sun := get_node_or_null(sun_path) as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = dist + size * 1.5


func _process(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if bool(cfg.get("edge_scroll", false)) and DisplayServer.window_is_focused() and not _dragging:
		var vp := get_viewport()
		var r := vp.get_visible_rect().size
		var m := vp.get_mouse_position()
		var e := float(cfg.edge_scroll_px)
		if Rect2(Vector2.ZERO, r).has_point(m):
			if m.x <= e:
				v.x -= 1.0
			elif m.x >= r.x - e:
				v.x += 1.0
			if m.y <= e:
				v.y += 1.0
			elif m.y >= r.y - e:
				v.y -= 1.0
	if v != Vector2.ZERO:
		v = v.limit_length(1.0) * float(cfg.pan_speed) * size * delta
		var fwd_scale := 1.0 / sin(deg_to_rad(pitch_deg))
		pan_ground(right_dir() * v.x + heading() * v.y * fwd_scale)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var f := mb.factor if mb.factor > 0.0 else 1.0
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_steps(-f)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_steps(f)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		drag_pixels((event as InputEventMouseMotion).relative, get_viewport().get_visible_rect().size.y)
	elif event is InputEventMagnifyGesture:
		set_size_clamped(size / (event as InputEventMagnifyGesture).factor)
	elif event is InputEventPanGesture:
		drag_pixels(-(event as InputEventPanGesture).delta * 8.0, get_viewport().get_visible_rect().size.y)
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_TAB:
				apply_preset(preset_index + 1)
			KEY_EQUAL, KEY_KP_ADD:
				zoom_steps(-1.0)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_steps(1.0)
