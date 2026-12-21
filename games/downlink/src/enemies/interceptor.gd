extends CharacterBody3D
## The interceptor (DESIGN §18): fast and fragile. It chases the nearest hostile ship, and once within
## attack range fires a quick burst of fast needles, then breaks away to one side and chases again. It
## chases harder after a damaged or crippled target (`target_stage_bonus`), so a slowed drone cannot
## shake it. At most `max_at_once` interceptors burst together; the others orbit at range until a place
## frees up. It fires through the same Abilities node as every ship (loadout "interceptor" in
## data/abilities.json); its tuning lives in data/enemies.json. Its own damage stages (DESIGN §17)
## scale its speeds and acceleration.

signal phase_changed(phase: int)

enum Phase { CHASE, BURST, BREAK }

const SETTINGS_PATH := "res://data/enemies.json"
const GROUP := "interceptors"
## The ships an interceptor keeps clear of.
const KEEP_CLEAR := ["fighters", "interceptors", "gunships"]
const Hull := preload("res://src/combat/hull.gd")

var settings: Dictionary
var phase: int = Phase.CHASE
## The ship being fought, or null when no hostile ship is left (it then drifts to a stop).
var target: Node3D

var _rng := RandomNumberGenerator.new()
var _phase_left := 0.0
var _heading := Vector3.FORWARD
var _break_sign := 1.0
var _orbit_sign := 1.0
var _windup_left := 0.0
var _shots_left := 0
var _clock := 0.0

@onready var visual: Node3D = $Visual
@onready var hull: Node = $Hull
@onready var abilities: Node = $Abilities


func _ready() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))["interceptor"]
	add_to_group(GROUP)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2  # like fighters: it passes through ships; rocks and walls stop it
	collision_mask = 1
	position.y = settings["hover_height"]
	var shape := CylinderShape3D.new()
	shape.radius = settings["collision_radius"]
	shape.height = 0.4
	$Collision.shape = shape
	_rng.randomize()
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	hull.configure_stages(settings["damage_stages"])


## The damage-stage factor on its own speeds and acceleration (1.0 when intact).
func speed_multiplier() -> float:
	return float(settings["damage_stages"]["speed_multipliers"][hull.stage])


## The chase factor from the target's damage stage (1.0 against an intact target or none).
func pursuit_bonus() -> float:
	var target_hull: Node = Hull.of(target) if target != null else null
	if target_hull == null:
		return 1.0
	return float(settings["chase"]["target_stage_bonus"][target_hull.stage])


## Makes the interceptor's random choices repeatable (tests).
func seed_random(seed_value: int) -> void:
	_rng.seed = seed_value
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0


func is_bursting() -> bool:
	return phase == Phase.BURST


## Jumps to a phase now, ignoring the burst limit.
func start_phase(new_phase: int) -> void:
	phase = new_phase
	match new_phase:
		Phase.CHASE:
			_phase_left = 0.0
		Phase.BURST:
			var burst: Dictionary = settings["burst"]
			_phase_left = float(burst["seconds"])
			_windup_left = float(burst["windup_seconds"])
			_shots_left = int(burst["shots"])
			var to_target := _to_target()
			_heading = to_target.normalized() if to_target.length() > 0.01 else -global_basis.z
		Phase.BREAK:
			_phase_left = float(settings["break"]["seconds"])
			_break_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	phase_changed.emit(new_phase)


func _physics_process(delta: float) -> void:
	_clock += delta
	target = _nearest_target()
	_phase_left -= delta
	match phase:
		Phase.CHASE:
			if target != null and _to_target().length() <= float(settings["chase"]["attack_range"]) \
					and _bursting() < int(settings["burst"]["max_at_once"]):
				start_phase(Phase.BURST)
		Phase.BURST:
			_update_burst(delta)
			if _phase_left <= 0.0:
				start_phase(Phase.BREAK)
		Phase.BREAK:
			if _phase_left <= 0.0:
				start_phase(Phase.CHASE)

	var boost := pursuit_bonus() if phase == Phase.CHASE else 1.0
	var wanted := _wanted_velocity() * speed_multiplier() * boost + _separation()
	velocity = velocity.move_toward(wanted, float(settings["acceleration"]) * speed_multiplier() * boost * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = settings["hover_height"]
	_turn(delta)
	_update_visual(delta)


func _to_target() -> Vector3:
	if target == null:
		return Vector3.ZERO
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset


func _nearest_target() -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for hostile: Node in Hull.hostiles_of(get_tree(), hull.team):
		var distance := global_position.distance_to(hostile.body.global_position)
		if distance < best_distance:
			best = hostile.body
			best_distance = distance
	return best


func _bursting() -> int:
	var count := 0
	for other: Node in get_tree().get_nodes_in_group(GROUP):
		if other != self and other.is_bursting():
			count += 1
	return count


func _wanted_velocity() -> Vector3:
	if target == null:
		return Vector3.ZERO
	var to_target := _to_target()
	var inward := to_target.normalized() if to_target.length() > 0.01 else Vector3.ZERO
	match phase:
		Phase.CHASE:
			var chase: Dictionary = settings["chase"]
			if to_target.length() > float(chase["attack_range"]):
				return inward * float(chase["speed"])
			# In range but no place to burst: orbit at range until one frees up.
			var tangent := Vector3(-inward.z, 0.0, inward.x) * _orbit_sign
			return tangent * float(chase["orbit_speed"])
		Phase.BURST:
			return _heading * float(settings["burst"]["speed"])
		Phase.BREAK:
			var away := -inward if inward != Vector3.ZERO else -global_basis.z
			var angle := deg_to_rad(float(settings["break"]["angle_degrees"])) * _break_sign
			return away.rotated(Vector3.UP, angle) * float(settings["break"]["speed"])
	return Vector3.ZERO


## Pushes away from nearby fighters, interceptors and gunships, so they never stack.
func _separation() -> Vector3:
	var separation: Dictionary = settings["separation"]
	var reach := float(separation["radius"])
	var push := Vector3.ZERO
	for group: String in KEEP_CLEAR:
		for other: Node in get_tree().get_nodes_in_group(group):
			if other == self:
				continue
			var offset: Vector3 = global_position - other.global_position
			offset.y = 0.0
			var distance := offset.length()
			if distance >= reach:
				continue
			if distance < 0.01:
				offset = Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
				distance = 0.01
			push += offset.normalized() * (1.0 - distance / reach)
	return push * float(separation["strength"]) * float(settings["chase"]["orbit_speed"])


## The burst: the nose swings toward the target fast, and after a short windup the needles fire at
## where the target is at each shot.
func _update_burst(delta: float) -> void:
	var to_target := _to_target()
	if to_target.length() > 0.01:
		var step := deg_to_rad(float(settings["burst"]["turn_degrees"])) * delta
		var angle := _heading.signed_angle_to(to_target.normalized(), Vector3.UP)
		_heading = _heading.rotated(Vector3.UP, clampf(angle, -step, step)).normalized()
	_windup_left -= delta
	if _windup_left > 0.0 or _shots_left <= 0 or target == null:
		return
	# Only ask once the needle's cooldown is over: a refused press would be buffered and fire anyway.
	var needle: RefCounted = abilities.ability("primary")
	if needle != null and needle.is_ready() and abilities.request("primary", target.global_position):
		_shots_left -= 1


func _turn(delta: float) -> void:
	var look := Vector3.ZERO
	if phase == Phase.BURST:
		look = _heading
	elif velocity.length() > 0.5:
		look = velocity
	elif target != null:
		look = _to_target()
	look.y = 0.0
	if look.length() < 0.05:
		return
	var target_yaw := atan2(-look.x, -look.z)
	var step := deg_to_rad(float(settings["turn_rate_degrees"])) * delta
	var difference := wrapf(target_yaw - rotation.y, -PI, PI)
	rotation.y += clampf(difference, -step, step)


func _update_visual(delta: float) -> void:
	var side := velocity.dot(global_basis.x) / 9.0
	var blend := 1.0 - exp(-float(settings["bank_response"]) * delta)
	visual.rotation.z = lerpf(visual.rotation.z, -clampf(side, -1.0, 1.0) * deg_to_rad(float(settings["bank_degrees"])), blend)
	visual.position.y = sin(_clock * TAU * 1.3) * 0.04
