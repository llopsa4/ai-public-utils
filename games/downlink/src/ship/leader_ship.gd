extends CharacterBody3D
## The leader ship the player flies (DESIGN §5). It hovers at a fixed height, moves in screen
## directions with inertia, turns its nose toward the direction it is flying (at turn_rate_degrees, so
## a half turn takes 180 / rate seconds) and dashes with brief invulnerability. Input arrives
## through `move_input` and `request_dash()`, so the player pilot and tests drive it the same way.
## Weapons aim at the cursor separately, through the abilities. Tuning lives in data/leader.json.
## Hull damage stages (DESIGN §17) scale top speed and acceleration; the dash keeps full strength.

signal dashed(direction: Vector3)

const SETTINGS_PATH := "res://data/leader.json"

## Screen-space stick: x is right, y is down (as Input.get_vector returns it), length up to 1.
var move_input := Vector2.ZERO
var settings: Dictionary

var _dash_settings: Dictionary
var _dash_time_left := 0.0
var _invulnerable_left := 0.0
var _cooldown_left := 0.0
var _dash_buffer_left := 0.0
var _dash_direction := Vector3.ZERO
var _clock := 0.0

@onready var visual: Node3D = $Visual
@onready var hull: Node = get_node_or_null("Hull")


func _ready() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	_dash_settings = settings["dash"]
	if hull != null:
		hull.configure_stages(settings["damage_stages"])
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	position.y = settings["hover_height"]
	var shape := CylinderShape3D.new()
	shape.radius = settings["collision_radius"]
	shape.height = 0.4
	$Collision.shape = shape


func request_dash() -> void:
	_dash_buffer_left = _dash_settings["input_buffer"]


func is_dashing() -> bool:
	return _dash_time_left > 0.0


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func dash_ready() -> bool:
	return _cooldown_left <= 0.0


## The damage-stage factor on top speed and acceleration (1.0 when intact).
func speed_multiplier() -> float:
	var stage: int = hull.stage if hull != null else 0
	return float(settings["damage_stages"]["speed_multipliers"][stage])


## Top speed after the damage stage.
func top_speed() -> float:
	return float(settings["max_speed"]) * speed_multiplier()


## The ground direction of the nose (-Z).
func facing() -> Vector3:
	return -global_basis.z


## Screen stick -> ground direction, using the active camera so "up" is always up the screen.
func ground_direction(stick: Vector2) -> Vector3:
	var right := Vector3.RIGHT
	var up := Vector3.FORWARD
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		right = Vector3(camera.global_basis.x.x, 0.0, camera.global_basis.x.z).normalized()
		up = Vector3(-camera.global_basis.z.x, 0.0, -camera.global_basis.z.z).normalized()
	return right * stick.x - up * stick.y


func _physics_process(delta: float) -> void:
	_clock += delta
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_dash_buffer_left = maxf(_dash_buffer_left - delta, 0.0)

	var stick := move_input.limit_length(1.0)
	var wanted := ground_direction(stick)

	if _dash_buffer_left > 0.0 and dash_ready():
		_start_dash(wanted)

	if is_dashing():
		_dash_time_left = maxf(_dash_time_left - delta, 0.0)
		velocity = _dash_direction * float(_dash_settings["speed"])
		if not is_dashing():
			velocity = velocity.limit_length(top_speed())
	else:
		var target := wanted * top_speed()
		var rate: float = float(settings["acceleration"]) * speed_multiplier() if stick != Vector2.ZERO \
			else float(settings["deceleration"])
		velocity = velocity.move_toward(target, rate * delta)

	velocity.y = 0.0
	move_and_slide()
	position.y = settings["hover_height"]
	_turn_toward_heading(wanted, delta)
	_update_visual(delta)


func _start_dash(stick_direction: Vector3) -> void:
	_dash_direction = stick_direction.normalized() if stick_direction != Vector3.ZERO else facing()
	_dash_time_left = _dash_settings["duration"]
	_invulnerable_left = _dash_settings["invulnerable"]
	_cooldown_left = _dash_settings["cooldown"]
	_dash_buffer_left = 0.0
	dashed.emit(_dash_direction)


## Turns the nose toward the pressed direction at a constant rate; with no key held it keeps its
## heading.
func _turn_toward_heading(direction: Vector3, delta: float) -> void:
	if direction.length() < 0.05:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	var step := deg_to_rad(settings["turn_rate_degrees"]) * delta
	var difference := wrapf(target_yaw - rotation.y, -PI, PI)
	rotation.y += clampf(difference, -step, step)


func _update_visual(delta: float) -> void:
	# Bank into sideways motion relative to the nose, bob gently, blink while invulnerable.
	var side := velocity.dot(global_basis.x) / maxf(float(settings["max_speed"]), 0.01)
	var target_roll := -clampf(side, -1.0, 1.0) * deg_to_rad(settings["bank_degrees"])
	var blend := 1.0 - exp(-float(settings["bank_response"]) * delta)
	visual.rotation.z = lerpf(visual.rotation.z, target_roll, blend)
	visual.position.y = sin(_clock * TAU * float(settings["bob_hz"])) * float(settings["bob_height"])
	if is_invulnerable():
		visual.visible = fmod(_clock * float(_dash_settings["blink_hz"]), 1.0) < 0.5
	else:
		visual.visible = true
