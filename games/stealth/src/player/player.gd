extends CharacterBody3D
## Khai: walking, quiet walk, stances, wall pressing and the first-person view
## (DESIGN §7, §8). Yaw 0 faces -Z, and a positive yaw turns to the left.

signal stance_changed(stance: String)
signal wall_press_changed(pressed: bool)
signal first_person_changed(enabled: bool)

const Controls := preload("res://src/player/controls.gd")
const CONFIG_PATH := "res://data/player.json"
const GRAVITY := 24.0
const MOVE_EPSILON := 0.1

@export var start_yaw_degrees: float = 0.0

var config: Dictionary = {}
var stance: String = "stand"
var quiet: bool = false
var wall_pressed: bool = false
var wall_normal: Vector3 = Vector3.ZERO
var facing_yaw: float = 0.0
## The yaw the third-person camera looks along. Only the camera buttons change it.
var view_yaw: float = 0.0
var first_person: bool = false
var pitch: float = 0.0
## Equipment and body handling (S8) set these: a speed multiplier while dragging, whether the
## stance cycle may reach crawl, a mouse-aim facing, and a lock during a takedown.
var speed_factor: float = 1.0
var crawl_allowed: bool = true
var aim_override: bool = false
var aim_override_yaw: float = 0.0
var locked: bool = false
var _pad_aiming := false
var _pad_aim_yaw := 0.0
var _wait_for_aim_release := false

var _shape: CapsuleShape3D
var _cycle_was_down: bool = false
var _first_person_was_down: bool = false

@onready var _collision: CollisionShape3D = $Collision
@onready var _model: Node3D = $Model


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if data is not Dictionary:
		push_error("Cannot read player settings from " + CONFIG_PATH)
		return
	config = data
	Controls.register_defaults()
	Controls.load_saved()
	_shape = _collision.shape.duplicate()
	_collision.shape = _shape
	facing_yaw = deg_to_rad(start_yaw_degrees)
	view_yaw = facing_yaw
	_apply_stance_shape()
	_model.rotation.y = facing_yaw
	get_tree().root.window_input.connect(_on_window_input)


func _exit_tree() -> void:
	if first_person:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := get_tree().root if is_inside_tree() else null
	if root != null and root.window_input.is_connected(_on_window_input):
		root.window_input.disconnect(_on_window_input)


func _physics_process(delta: float) -> void:
	if config.is_empty():
		return
	var cycle_down := Input.is_action_pressed("cycle_stance")
	if cycle_down and not _cycle_was_down:
		cycle_stance()
	_cycle_was_down = cycle_down
	var first_person_down := Input.is_action_pressed("toggle_first_person")
	if first_person_down and not _first_person_was_down:
		set_first_person(not first_person)
	_first_person_was_down = first_person_down

	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if first_person:
		_turn_first_person(look * float(config["first_person"]["stick_radians_per_second"]) * delta)
	_update_pad_aim(look)

	quiet = Input.is_action_pressed("quiet_walk")
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if locked:
		input = Vector2.ZERO
	var want := _world_direction(input, facing_yaw if first_person else view_yaw)
	var has_input := want.length() > MOVE_EPSILON

	_release_wall_press_if_needed(want, has_input)

	var target := want * _stance_float(&"quiet_speed" if quiet else &"speed") * speed_factor
	if wall_pressed:
		var press: Dictionary = config["wall_press"]
		target -= wall_normal * target.dot(wall_normal)
		target *= float(press["speed_factor"])
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(target, float(config["acceleration"]) * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()

	if aim_override and wall_pressed:
		_set_wall_pressed(false, Vector3.ZERO)
	if has_input and not first_person and not _pad_aiming and not aim_override and not wall_pressed:
		_press_against_wall_if_walked_into(want.normalized())
	_update_facing(want, has_input, delta)
	_update_view_yaw(input, delta)


## Turns the view with the mouse in first person. relative is the mouse motion in pixels.
func apply_mouse_look(relative: Vector2) -> void:
	if not first_person:
		return
	_turn_first_person(relative * float(config["first_person"]["mouse_sensitivity"]))


func _turn_first_person(rotation: Vector2) -> void:
	var limit := deg_to_rad(float(config["first_person"]["pitch_limit_degrees"]))
	facing_yaw = wrapf(facing_yaw - rotation.x, -PI, PI)
	view_yaw = facing_yaw
	pitch = clampf(pitch - rotation.y, -limit, limit)
	_model.rotation.y = facing_yaw


## World-space direction for equipment when L2 is held. Zero means the pad is not aiming.
func pad_aim_direction() -> Vector3:
	if not _pad_aiming:
		return Vector3.ZERO
	if first_person:
		return -Basis.from_euler(Vector3(pitch, facing_yaw, 0.0)).z
	return _world_direction(Vector2(0.0, 1.0), _pad_aim_yaw)


func _update_pad_aim(look: Vector2) -> void:
	var held := Input.is_action_pressed(Controls.PAD_AIM)
	if not held:
		_wait_for_aim_release = false
	var aiming := held and not _wait_for_aim_release
	if aiming and not _pad_aiming:
		_pad_aim_yaw = facing_yaw
		if not first_person:
			_set_wall_pressed(false, Vector3.ZERO)
	_pad_aiming = aiming
	if aiming and not first_person and not look.is_zero_approx():
		var camera := get_viewport().get_camera_3d()
		var screen_yaw := _yaw_of(-camera.global_basis.z) if camera != null else view_yaw
		_pad_aim_yaw = _yaw_of(_world_direction(Vector2(look.x, -look.y), screen_yaw))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_pad_aiming = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_UNPAUSED:
		_cycle_was_down = Input.is_action_pressed("cycle_stance")
		_first_person_was_down = Input.is_action_pressed("toggle_first_person")
		_pad_aiming = false
		_wait_for_aim_release = Input.is_action_pressed(Controls.PAD_AIM)
		if first_person:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_first_person(enabled: bool) -> void:
	if enabled == first_person:
		return
	first_person = enabled
	_pad_aim_yaw = facing_yaw
	pitch = 0.0
	view_yaw = facing_yaw
	if enabled:
		_set_wall_pressed(false, Vector3.ZERO)
	_model.visible = not enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE
	first_person_changed.emit(enabled)


## Steps stand, crouch, crawl and back to stand. Standing up stops at the tallest stance
## that has room, so a low ceiling leaves Khai crouched or crawling.
func cycle_stance() -> void:
	var order: Array = config["stance_order"].duplicate()
	if not crawl_allowed and stance != "crawl":
		order.erase("crawl")
	var index := order.find(stance)
	var next := str(order[(index + 1) % order.size()])
	if _height_of(next) <= _height_of(stance):
		_set_stance(next)
		return
	for candidate: String in _stances_up_to(next, order):
		if _set_stance(candidate):
			return


func eye_height() -> float:
	return _stance_float(&"eye")


## How far Khai's footsteps carry right now, in metres. Zero while he stands still.
func noise_radius() -> float:
	if Vector3(velocity.x, 0.0, velocity.z).length() < MOVE_EPSILON:
		return 0.0
	return _stance_float(&"quiet_noise" if quiet else &"noise")


func _on_window_input(event: InputEvent) -> void:
	if can_process() and first_person and event is InputEventMouseMotion:
		apply_mouse_look((event as InputEventMouseMotion).relative)


func _world_direction(input: Vector2, yaw: float) -> Vector3:
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return (right * input.x + forward * input.y).limit_length(1.0)


func _yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


func _stance_float(key: StringName) -> float:
	var stances: Dictionary = config["stances"]
	var entry: Dictionary = stances[stance]
	return float(entry[key])


func _height_of(stance_name: String) -> float:
	var stances: Dictionary = config["stances"]
	var entry: Dictionary = stances[stance_name]
	return float(entry["height"])


func _stances_up_to(tallest: String, order: Array) -> Array[String]:
	var found: Array[String] = []
	for candidate: String in order:
		var height := _height_of(candidate)
		if height <= _height_of(tallest) and height >= _height_of(stance):
			found.append(candidate)
	found.sort_custom(func(a: String, b: String) -> bool: return _height_of(a) > _height_of(b))
	return found


func _set_stance(next: String) -> bool:
	if next == stance:
		return true
	var rise := _height_of(next) - _height_of(stance)
	if rise > 0.0 and test_move(global_transform, Vector3.UP * rise):
		return false
	stance = next
	_apply_stance_shape()
	stance_changed.emit(stance)
	return true


func _apply_stance_shape() -> void:
	var height := _height_of(stance)
	var radius := float(config["radius"])
	_shape.radius = radius
	_shape.height = height
	_collision.position.y = height * 0.5


func _release_wall_press_if_needed(want: Vector3, has_input: bool) -> void:
	if not wall_pressed:
		return
	var press: Dictionary = config["wall_press"]
	var walks_away := has_input and want.normalized().dot(-wall_normal) < float(press["release_dot"])
	if walks_away or not test_move(global_transform, -wall_normal * 0.15):
		_set_wall_pressed(false, Vector3.ZERO)


func _press_against_wall_if_walked_into(direction: Vector3) -> void:
	var press: Dictionary = config["wall_press"]
	for index in get_slide_collision_count():
		var normal := get_slide_collision(index).get_normal()
		if absf(normal.y) > 0.2:
			continue
		var flat := Vector3(normal.x, 0.0, normal.z).normalized()
		if direction.dot(-flat) >= float(press["enter_dot"]):
			_set_wall_pressed(true, flat)
			return


func _set_wall_pressed(pressed: bool, normal: Vector3) -> void:
	wall_normal = normal
	if pressed == wall_pressed:
		return
	wall_pressed = pressed
	wall_press_changed.emit(pressed)


func _update_facing(want: Vector3, has_input: bool, delta: float) -> void:
	if first_person:
		return
	var target_yaw := facing_yaw
	if aim_override:
		target_yaw = aim_override_yaw
	elif _pad_aiming:
		target_yaw = _pad_aim_yaw
	elif wall_pressed:
		target_yaw = _yaw_of(wall_normal)
	elif has_input:
		target_yaw = _yaw_of(want)
	var blend := 1.0 - exp(-float(config["turn_speed"]) * delta)
	facing_yaw = lerp_angle(facing_yaw, target_yaw, blend)
	_model.rotation.y = facing_yaw


func _update_view_yaw(input: Vector2, delta: float) -> void:
	if first_person:
		view_yaw = facing_yaw
		return
	# The camera follows Khai's position but never turns by itself: only the camera buttons turn it.
	if _pad_aiming:
		return
	var turn := Input.get_axis("camera_left", "camera_right")
	if is_zero_approx(turn):
		return
	var speed := deg_to_rad(float(config["view"]["turn_degrees_per_second"]))
	view_yaw = wrapf(view_yaw - turn * speed * delta, -PI, PI)
