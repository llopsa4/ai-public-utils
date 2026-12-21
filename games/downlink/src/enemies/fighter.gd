extends CharacterBody3D
## An enemy fighter (DESIGN §11). It circles the nearest hostile ship at range, then makes a strafing
## run, firing a short burst of slow bolts at it, then pulls away to recover and circles again.
## Fighters keep apart from each other, and at most `max_at_once` strafe together so the player
## always has room to dodge. It fires through the same Abilities node as every ship (loadout
## "fighter" in data/abilities.json: hull, team and the bolt); its movement tuning lives in
## data/enemies.json. Tests drive it through start_phase() and `seed_random()`.
## Hull damage stages (DESIGN §17) scale its flight speeds and acceleration, so a damaged fighter
## is easier to catch.

signal phase_changed(phase: int)

enum Phase { CIRCLE, STRAFE, RECOVER }

const SETTINGS_PATH := "res://data/enemies.json"
const GROUP := "fighters"
const Hull := preload("res://src/combat/hull.gd")

var settings: Dictionary
var phase: int = Phase.CIRCLE
## The ship being fought, or null when no hostile ship is left (the fighter then drifts to a stop).
var target: Node3D

var _rng := RandomNumberGenerator.new()
var _phase_left := 0.0
var _orbit_sign := 1.0
var _heading := Vector3.FORWARD
var _windup_left := 0.0
var _shots_left := 0
var _flash_left := 0.0
var _clock := 0.0

@onready var visual: Node3D = $Visual
@onready var hull: Node = $Hull
@onready var abilities: Node = $Abilities


func _ready() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))["fighter"]
	add_to_group(GROUP)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2  # fighters pass through the leader and each other; rocks and walls stop them
	collision_mask = 1
	position.y = settings["hover_height"]
	var shape := CylinderShape3D.new()
	shape.radius = settings["collision_radius"]
	shape.height = 0.4
	$Collision.shape = shape
	_rng.randomize()
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	var circle: Dictionary = settings["circle"]
	_phase_left = _rng.randf_range(float(circle["first_min_seconds"]), float(circle["first_max_seconds"]))
	hull.damaged.connect(func(_damage: RefCounted, _left: float) -> void: _flash_left = settings["flash_seconds"])
	hull.configure_stages(settings["damage_stages"])


## The damage-stage factor on flight speeds and acceleration (1.0 when intact).
func speed_multiplier() -> float:
	return float(settings["damage_stages"]["speed_multipliers"][hull.stage])


## Makes the fighter's random choices repeatable (tests).
func seed_random(seed_value: int) -> void:
	_rng.seed = seed_value
	_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0


func orbit_direction() -> float:
	return _orbit_sign


func is_strafing() -> bool:
	return phase == Phase.STRAFE


## Seconds left in the current phase.
func phase_left() -> float:
	return _phase_left


## Jumps to a phase now, ignoring the strafe limit.
func start_phase(new_phase: int) -> void:
	phase = new_phase
	match new_phase:
		Phase.CIRCLE:
			var circle: Dictionary = settings["circle"]
			_phase_left = _rng.randf_range(float(circle["min_seconds"]), float(circle["max_seconds"]))
			_orbit_sign = 1.0 if _rng.randf() < 0.5 else -1.0
		Phase.STRAFE:
			var strafe: Dictionary = settings["strafe"]
			_phase_left = float(strafe["seconds"])
			_windup_left = float(strafe["windup_seconds"])
			_shots_left = int(strafe["shots"])
			var to_target := _to_target()
			_heading = to_target.normalized() if to_target.length() > 0.01 else -global_basis.z
		Phase.RECOVER:
			_phase_left = float(settings["recover"]["seconds"])
	phase_changed.emit(new_phase)


func _physics_process(delta: float) -> void:
	_clock += delta
	_flash_left = maxf(_flash_left - delta, 0.0)
	target = _nearest_target()
	_phase_left -= delta
	match phase:
		Phase.CIRCLE:
			if _phase_left <= 0.0:
				if target != null and _strafers() < int(settings["strafe"]["max_at_once"]):
					start_phase(Phase.STRAFE)
				else:
					_phase_left = 0.4  # a run is not free yet: keep circling and ask again
		Phase.STRAFE:
			_update_strafe(delta)
			if _phase_left <= 0.0:
				start_phase(Phase.RECOVER)
		Phase.RECOVER:
			if _phase_left <= 0.0:
				start_phase(Phase.CIRCLE)

	var wanted := _wanted_velocity() * speed_multiplier() + _separation()
	velocity = velocity.move_toward(wanted, float(settings["acceleration"]) * speed_multiplier() * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = settings["hover_height"]
	_turn(delta)
	_update_visual(delta)


## Ground vector from the fighter to its target (zero without one).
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


func _strafers() -> int:
	var count := 0
	for other: Node in get_tree().get_nodes_in_group(GROUP):
		if other != self and other.is_strafing():
			count += 1
	return count


func _wanted_velocity() -> Vector3:
	if target == null:
		return Vector3.ZERO
	var to_target := _to_target()
	var away := -to_target.normalized() if to_target.length() > 0.01 else Vector3.ZERO
	match phase:
		Phase.CIRCLE:
			var circle: Dictionary = settings["circle"]
			var inward := to_target.normalized() if to_target.length() > 0.01 else Vector3.ZERO
			var tangent := Vector3(-inward.z, 0.0, inward.x) * _orbit_sign
			var error := clampf((to_target.length() - float(circle["radius"])) / float(circle["radius_tolerance"]), -1.0, 1.0)
			return (tangent + inward * error).normalized() * float(circle["speed"])
		Phase.STRAFE:
			return _heading * float(settings["strafe"]["speed"])
		Phase.RECOVER:
			return away * float(settings["recover"]["speed"])
	return Vector3.ZERO


## Pushes away from other fighters that are too close, so they never stack.
func _separation() -> Vector3:
	var separation: Dictionary = settings["separation"]
	var reach := float(separation["radius"])
	var push := Vector3.ZERO
	for other: Node in get_tree().get_nodes_in_group(GROUP):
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
	var top_speed := maxf(float(settings["circle"]["speed"]), 0.01)
	return push * float(separation["strength"]) * top_speed


## The run: the nose swings toward the target at a limited rate, so a side step beats it; after a
## short windup the fighter fires its burst, aimed at where the target is at that moment.
func _update_strafe(delta: float) -> void:
	var to_target := _to_target()
	if to_target.length() > 0.01:
		var step := deg_to_rad(float(settings["strafe"]["turn_degrees"])) * delta
		var angle := _heading.signed_angle_to(to_target.normalized(), Vector3.UP)
		_heading = _heading.rotated(Vector3.UP, clampf(angle, -step, step)).normalized()
	_windup_left -= delta
	if _windup_left > 0.0 or _shots_left <= 0 or target == null:
		return
	# Only ask once the bolt's cooldown is over: a refused press would be buffered and fire anyway.
	var bolt: RefCounted = abilities.ability("primary")
	if bolt != null and bolt.is_ready() and abilities.request("primary", target.global_position):
		_shots_left -= 1


func _turn(delta: float) -> void:
	var look := Vector3.ZERO
	if phase == Phase.STRAFE:
		look = _heading
	elif target != null:
		look = _to_target()
	if look.length() < 0.05:
		return
	var target_yaw := atan2(-look.x, -look.z)
	var step := deg_to_rad(float(settings["turn_rate_degrees"])) * delta
	var difference := wrapf(target_yaw - rotation.y, -PI, PI)
	rotation.y += clampf(difference, -step, step)


func _update_visual(delta: float) -> void:
	var side := velocity.dot(global_basis.x) / 8.0
	var blend := 1.0 - exp(-float(settings["bank_response"]) * delta)
	visual.rotation.z = lerpf(visual.rotation.z, -clampf(side, -1.0, 1.0) * deg_to_rad(float(settings["bank_degrees"])), blend)
	visual.position.y = sin(_clock * TAU * 0.9) * 0.05
	visual.scale = Vector3.ONE * (1.18 if _flash_left > 0.0 else 1.0)
