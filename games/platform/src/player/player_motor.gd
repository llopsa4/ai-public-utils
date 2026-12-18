class_name PlayerMotor
extends RefCounted
## Movement rules for the hero, free of the scene tree so tests can step them frame by frame.
## Units: metres and seconds on the play plane (x right, y up). Numbers: data/player.json.

const DATA_PATH := "res://data/player.json"

## Things that happened this step, for sound: a jump (`from_wall` for a wall jump), the start of a
## dodge, the moment a wall cling begins.
signal jumped(from_wall: bool)
signal dodged
signal clung

var velocity := Vector2.ZERO
## -1 faces left, 1 faces right.
var facing := 1

var run_speed: float
var ground_accel: float
var ground_decel: float
var air_accel: float
var air_decel: float
var gravity: float
var jump_velocity: float
var fall_gravity_multiplier: float
var jump_cut: float
var max_fall_speed: float
var coyote_time: float
var jump_buffer: float
var dodge_speed: float
var dodge_duration: float
var dodge_iframes: float
var dodge_cooldown: float
var air_dodges: int
var hurt_iframes: float
var hurt_stun: float
var hurt_knockback_x: float
var hurt_knockback_y: float
## Wall cling and wall jump (DESIGN §7, unlock 1): off until the Gate Warden falls (Abilities).
var wall_jump_enabled := false
var wall_slide_speed: float
var wall_jump_x: float
var wall_jump_velocity: float
var wall_jump_lock: float
var wall_coyote: float

var _coyote := 0.0
var _buffer := 0.0
var _rising_from_jump := false
var _dodge_time := 0.0
var _dodge_dir := 1
var _dodge_cooldown := 0.0
var _iframes := 0.0
var _air_dodges_left := 0
var _stun := 0.0
## Rising from a pogo bounce: keeps normal gravity without holding jump, so the bounce height is fixed.
var _bouncing := false
var _clinging := false
var _cling_reported := false
## Side of the wall last touched in the air (-1 left, 1 right) and how long a wall jump stays allowed.
var _wall_side := 0
var _wall_coyote := 0.0
## After a wall jump, sideways input is ignored briefly so the push carries the hero off the wall.
var _lock := 0.0


static func load_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))


func _init(data: Dictionary = {}) -> void:
	configure(data if not data.is_empty() else load_data())


func configure(d: Dictionary) -> void:
	run_speed = d["run_speed"]
	ground_accel = d["ground_accel"]
	ground_decel = d["ground_decel"]
	air_accel = d["air_accel"]
	air_decel = d["air_decel"]
	var h: float = d["jump_height"]
	var t: float = d["time_to_apex"]
	gravity = 2.0 * h / (t * t)
	jump_velocity = 2.0 * h / t
	fall_gravity_multiplier = d["fall_gravity_multiplier"]
	jump_cut = d["jump_cut"]
	max_fall_speed = d["max_fall_speed"]
	coyote_time = d["coyote_time"]
	jump_buffer = d["jump_buffer"]
	dodge_speed = d["dodge_speed"]
	dodge_duration = d["dodge_duration"]
	dodge_iframes = d["dodge_iframes"]
	dodge_cooldown = d["dodge_cooldown"]
	air_dodges = int(d["air_dodges"])
	hurt_iframes = d["hurt_iframes"]
	hurt_stun = d["hurt_stun"]
	hurt_knockback_x = d["hurt_knockback_x"]
	hurt_knockback_y = d["hurt_knockback_y"]
	wall_slide_speed = d["wall_slide_speed"]
	wall_jump_x = d["wall_jump_x"]
	wall_jump_velocity = sqrt(2.0 * gravity * float(d["wall_jump_height"]))
	wall_jump_lock = d["wall_jump_lock"]
	wall_coyote = d["wall_coyote"]
	_air_dodges_left = air_dodges


func is_dodging() -> bool:
	return _dodge_time > 0.0


func is_invulnerable() -> bool:
	return _iframes > 0.0


## Knocked back and out of control after a hit.
func is_stunned() -> bool:
	return _stun > 0.0


## Holding against a wall in the air: the fall is slowed to wall_slide_speed.
func is_clinging() -> bool:
	return _clinging


## Taking a hit: knockback toward `away` (-1 or 1), a short loss of control and i-frames.
func hurt(away: int) -> void:
	_dodge_time = 0.0
	_stun = hurt_stun
	_iframes = hurt_iframes
	_rising_from_jump = false
	_bouncing = false
	_clinging = false
	_lock = 0.0
	velocity = Vector2(away * hurt_knockback_x, hurt_knockback_y)


## A down strike met something pogo-able: bounce to `height` metres and get the air dodge back.
func pogo(height: float) -> void:
	velocity.y = sqrt(2.0 * gravity * height)
	_rising_from_jump = false
	_bouncing = true
	_coyote = 0.0
	_buffer = 0.0
	_air_dodges_left = air_dodges


## A side strike connected: the hero is pushed back by `speed_x`.
func recoil(speed_x: float) -> void:
	if not is_dodging():
		velocity.x = speed_x


## Back to rest (respawn).
func reset() -> void:
	velocity = Vector2.ZERO
	_coyote = 0.0
	_buffer = 0.0
	_rising_from_jump = false
	_bouncing = false
	_dodge_time = 0.0
	_dodge_cooldown = 0.0
	_iframes = 0.0
	_stun = 0.0
	_air_dodges_left = air_dodges
	_clinging = false
	_wall_side = 0
	_wall_coyote = 0.0
	_lock = 0.0


## One fixed step. `move` is -1..1; `jump_pressed` / `dodge_pressed` are true only on the press frame.
## `wall` is the side a wall touches the hero on (-1 left, 1 right, 0 none).
func step(move: float, jump_pressed: bool, jump_held: bool, dodge_pressed: bool, on_floor: bool, dt: float, wall := 0) -> Vector2:
	_iframes = maxf(_iframes - dt, 0.0)
	_lock = maxf(_lock - dt, 0.0)
	_clinging = false
	_dodge_cooldown = maxf(_dodge_cooldown - dt, 0.0)
	if on_floor:
		_coyote = coyote_time
		_air_dodges_left = air_dodges
		if velocity.y <= 0.0:
			_rising_from_jump = false
	else:
		_coyote = maxf(_coyote - dt, 0.0)
	_buffer = jump_buffer if jump_pressed else maxf(_buffer - dt, 0.0)
	if velocity.y <= 0.0:
		_bouncing = false

	_track_wall(move, on_floor, wall, dt)
	if _clinging and not _cling_reported:
		clung.emit()
	_cling_reported = _clinging

	if is_stunned():
		_stun -= dt
		velocity.x = move_toward(velocity.x, 0.0, air_decel * dt)
		var fall := gravity if velocity.y > 0.0 else gravity * fall_gravity_multiplier
		velocity.y = maxf(velocity.y - fall * dt, -max_fall_speed)
		return velocity

	if dodge_pressed and _can_dodge(on_floor):
		_start_dodge(move, on_floor)
	if is_dodging():
		_dodge_time -= dt
		velocity = Vector2(_dodge_dir * dodge_speed, 0.0)
		if not is_dodging():
			_dodge_cooldown = dodge_cooldown
			velocity.x = _dodge_dir * run_speed
		return velocity

	if _lock <= 0.0:
		_run(move, on_floor, dt)
	if _clinging:
		facing = -_wall_side
	if _buffer > 0.0 and _coyote <= 0.0 and _wall_coyote > 0.0:
		_wall_jump()
	_jump(jump_held, dt)
	if _clinging:
		velocity.y = maxf(velocity.y, -wall_slide_speed)
	return velocity


## Wall contact in the air: remembers the side for a short wall-jump window; touching a wall while
## falling is a cling (no input needed; holding away lets go), which also gives the air dodge back.
func _track_wall(move: float, on_floor: bool, wall: int, dt: float) -> void:
	if on_floor or not wall_jump_enabled:
		_wall_coyote = 0.0
		return
	if wall == 0:
		_wall_coyote = maxf(_wall_coyote - dt, 0.0)
		return
	_wall_side = wall
	_wall_coyote = wall_coyote
	if move * wall >= 0.0 and velocity.y <= 0.0 and not is_stunned() and not is_dodging():
		_clinging = true
		_air_dodges_left = air_dodges


func _wall_jump() -> void:
	velocity = Vector2(-_wall_side * wall_jump_x, wall_jump_velocity)
	facing = -_wall_side
	_buffer = 0.0
	_wall_coyote = 0.0
	_clinging = false
	_rising_from_jump = true
	_bouncing = false
	_lock = wall_jump_lock
	jumped.emit(true)


func _can_dodge(on_floor: bool) -> bool:
	return not is_dodging() and not is_stunned() and _dodge_cooldown <= 0.0 and (on_floor or _air_dodges_left > 0)


func _start_dodge(move: float, on_floor: bool) -> void:
	_dodge_dir = facing if move == 0.0 else (1 if move > 0.0 else -1)
	facing = _dodge_dir
	_dodge_time = dodge_duration
	_iframes = dodge_iframes
	_rising_from_jump = false
	if not on_floor:
		_air_dodges_left -= 1
	dodged.emit()


func _run(move: float, on_floor: bool, dt: float) -> void:
	if move != 0.0:
		facing = 1 if move > 0.0 else -1
	var target := move * run_speed
	var turning := move != 0.0 and signf(move) != signf(velocity.x) and velocity.x != 0.0
	var rate: float
	if on_floor:
		rate = ground_accel if move != 0.0 and not turning else ground_decel
	else:
		rate = air_accel if move != 0.0 and not turning else air_decel
	velocity.x = move_toward(velocity.x, target, rate * dt)


func _jump(jump_held: bool, dt: float) -> void:
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_buffer = 0.0
		_coyote = 0.0
		_rising_from_jump = true
		jumped.emit(false)
	elif _rising_from_jump and not jump_held and velocity.y > 0.0:
		velocity.y *= jump_cut
		_rising_from_jump = false
	var g := gravity if (velocity.y > 0.0 and (jump_held or _bouncing)) else gravity * fall_gravity_multiplier
	velocity.y = maxf(velocity.y - g * dt, -max_fall_speed)
