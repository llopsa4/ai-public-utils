extends CharacterBody3D
## The heavy gunship (DESIGN §18): slow, with a big hull, it anchors the finale. It holds a standoff
## ring around the nearest hostile ship, drifting sideways and now and then switching direction. Every
## volley_seconds it fires a wide fan of bolts (the "spread" effect, src/enemies/gunship_spread.gd)
## after a telegraph: it BRAKEs to a stop (brake_seconds), then LOCKs its aim (windup_seconds) while
## five thin amber lines (src/enemies/gunship_warning.gd) show the exact lanes, clipped at the first
## rock or wall or at the bolts' range. The volley then flies along those same locked lanes, and the
## gunship resumes drifting. Every other volley turns the fan by half a gap, so a drone that stands
## still in one gap is caught by the next. Losing its target (or its own death) cancels the telegraph.
## All timers run on physics delta, so a paused tree keeps every state and time exactly.
## It fires through the same Abilities node as every ship (loadout "gunship" in data/abilities.json);
## its tuning lives in data/enemies.json. Its damage stages (DESIGN §17) scale speed and acceleration.

signal volley_fired(index: int)
signal telegraph_started
signal telegraph_cancelled

enum Phase { DRIFT, BRAKE, LOCK }

const SETTINGS_PATH := "res://data/enemies.json"
const GROUP := "gunships"
const Hull := preload("res://src/combat/hull.gd")
const Warning := preload("res://src/enemies/gunship_warning.gd")
const Fx := preload("res://src/fx/fx.gd")

var settings: Dictionary
## The ship being fought, or null when no hostile ship is left (it then drifts to a stop).
var target: Node3D
## Volleys fired so far; odd ones are turned by half a gap.
var volleys := 0
var phase: int = Phase.DRIFT
## The point the locked volley aims at (valid while LOCK).
var locked_aim := Vector3.ZERO
var warning: MeshInstance3D

var _rng := RandomNumberGenerator.new()
var _orbit_sign := 1.0
var _drift_left := 0.0
## Seconds of drifting before the telegraph starts.
var _wait := 0.0
## Seconds left in the current BRAKE or LOCK.
var _phase_left := 0.0
var _clock := 0.0
var _dead := false
var _glows: Array[MeshInstance3D] = []

@onready var visual: Node3D = $Visual
@onready var hull: Node = $Hull
@onready var abilities: Node = $Abilities


func _ready() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))["gunship"]
	add_to_group(GROUP)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2  # like fighters: it passes through ships; rocks and walls stop it
	collision_mask = 1
	position.y = settings["hover_height"]
	var shape := CylinderShape3D.new()
	shape.radius = settings["collision_radius"]
	shape.height = 0.5
	$Collision.shape = shape
	_rng.randomize()
	_new_drift()
	var first := _rng.randf_range(float(settings["first_volley_min_seconds"]), float(settings["first_volley_max_seconds"]))
	_wait = maxf(first - telegraph_seconds(), 0.0)
	hull.configure_stages(settings["damage_stages"])
	hull.destroyed.connect(_on_destroyed)
	warning = Warning.new()
	warning.name = "Warning"
	add_child(warning)
	_add_glows()


func _exit_tree() -> void:
	if warning != null and is_instance_valid(warning):
		warning.clear()


## The damage-stage factor on its speed and acceleration (1.0 when intact).
func speed_multiplier() -> float:
	return float(settings["damage_stages"]["speed_multipliers"][hull.stage])


## Makes the gunship's random choices repeatable (tests).
func seed_random(seed_value: int) -> void:
	_rng.seed = seed_value
	_new_drift()


## Brake plus lock: the seconds of telegraph before a volley.
func telegraph_seconds() -> float:
	return float(settings["brake_seconds"]) + float(settings["windup_seconds"])


## Seconds until the next volley fires.
func volley_left() -> float:
	match phase:
		Phase.BRAKE:
			return _phase_left + float(settings["windup_seconds"])
		Phase.LOCK:
			return _phase_left
	return _wait + telegraph_seconds()


## Sets the seconds until the next volley while drifting (tests); the telegraph is included, so
## anything under telegraph_seconds() starts it on the next frame.
func set_volley_left(seconds: float) -> void:
	_wait = maxf(seconds - telegraph_seconds(), 0.0)


## True during the brake and the lock.
func is_winding_up() -> bool:
	return phase != Phase.DRIFT


## True while the aim is locked and the lanes are shown.
func is_locked() -> bool:
	return phase == Phase.LOCK


## The turn, in radians, of the volley numbered `index`: half a gap on odd volleys.
func volley_offset(index: int) -> float:
	var params: Dictionary = abilities.ability("primary").params
	var count := int(params["count"])
	if count < 2 or index % 2 == 0:
		return 0.0
	return deg_to_rad(float(params["arc_degrees"])) / float(count - 1) * 0.5


## Drops a brake or lock without firing and goes back to drifting (target lost, death, end of room).
## The next telegraph starts from the beginning, so a volley never skips its warning.
func cancel_volley() -> void:
	if phase == Phase.DRIFT:
		return
	phase = Phase.DRIFT
	_wait = 0.0
	warning.clear()
	_set_glows(0.0)
	telegraph_cancelled.emit()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_clock += delta
	target = _nearest_target()
	_drift_left -= delta
	if _drift_left <= 0.0:
		_orbit_sign = -_orbit_sign
		_new_drift()
	if target == null and phase != Phase.DRIFT:
		cancel_volley()
	_step_volley(delta)

	var wanted := _wanted_velocity() * speed_multiplier()
	var rate := float(settings["acceleration"]) * speed_multiplier()
	if phase == Phase.BRAKE:
		rate = float(settings["brake_deceleration"])
	if phase == Phase.LOCK:
		velocity = Vector3.ZERO
	else:
		velocity = velocity.move_toward(wanted, rate * delta)
	velocity.y = 0.0
	if phase != Phase.LOCK:
		move_and_slide()
	position.y = settings["hover_height"]
	if phase != Phase.LOCK:
		_turn(delta)  # the nose, like the aim, holds still while locked
	_update_visual(delta)


## DRIFT counts down to the telegraph (only with a target); BRAKE and LOCK count their own seconds.
## At most one change of phase a frame.
func _step_volley(delta: float) -> void:
	match phase:
		Phase.DRIFT:
			if target == null:
				return
			_wait -= delta
			if _wait <= 0.0:
				_start_brake()
		Phase.BRAKE:
			_phase_left -= delta
			if _phase_left <= 0.0:
				_start_lock()
		Phase.LOCK:
			_phase_left -= delta
			if _phase_left <= 0.0:
				_fire()


func _start_brake() -> void:
	phase = Phase.BRAKE
	_phase_left = float(settings["brake_seconds"])
	_set_glows(float(settings["warning"]["brake_glow"]))
	telegraph_started.emit()


## Stops dead, fixes the aim (with this volley's half-gap turn) and shows the five lanes it implies.
func _start_lock() -> void:
	phase = Phase.LOCK
	_phase_left = float(settings["windup_seconds"])
	velocity = Vector3.ZERO
	locked_aim = global_position + _to_target().rotated(Vector3.UP, volley_offset(volleys))
	var params: Dictionary = abilities.ability("primary").params
	warning.show_lanes(Warning.plan(self, params, locked_aim), settings["warning"])
	_set_glows(float(settings["warning"]["lock_glow"]))


## Fires along the locked lanes. If the ability is somehow not ready, the lock simply holds.
func _fire() -> void:
	var spread: RefCounted = abilities.ability("primary")
	if spread == null or not spread.is_ready():
		return
	if not abilities.request("primary", locked_aim):
		return
	phase = Phase.DRIFT
	_wait = maxf(float(settings["volley_seconds"]) - telegraph_seconds(), 0.0)
	warning.clear()
	_set_glows(0.0)
	var fired := volleys
	volleys += 1
	volley_fired.emit(fired)


func _new_drift() -> void:
	var standoff: Dictionary = settings["standoff"]
	_drift_left = _rng.randf_range(float(standoff["drift_min_seconds"]), float(standoff["drift_max_seconds"]))


func _on_destroyed(_damage: RefCounted) -> void:
	_dead = true
	phase = Phase.DRIFT
	warning.clear()
	_set_glows(0.0)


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


## Slides around the standoff ring, steering back toward it when too close or too far. It brakes to
## nothing while telegraphing.
func _wanted_velocity() -> Vector3:
	if target == null or phase != Phase.DRIFT:
		return Vector3.ZERO
	var standoff: Dictionary = settings["standoff"]
	var to_target := _to_target()
	var inward := to_target.normalized() if to_target.length() > 0.01 else Vector3.ZERO
	var tangent := Vector3(-inward.z, 0.0, inward.x) * _orbit_sign
	var error := clampf((to_target.length() - float(standoff["radius"])) / float(standoff["radius_tolerance"]), -1.0, 1.0)
	return (tangent + inward * error * 1.5).normalized() * float(standoff["speed"])


## The nose follows the target slowly, so the fan always opens toward it.
func _turn(delta: float) -> void:
	var look := _to_target()
	if look.length() < 0.05:
		return
	var target_yaw := atan2(-look.x, -look.z)
	var step := deg_to_rad(float(settings["turn_rate_degrees"])) * delta
	var difference := wrapf(target_yaw - rotation.y, -PI, PI)
	rotation.y += clampf(difference, -step, step)


func _update_visual(delta: float) -> void:
	var side := velocity.dot(global_basis.x) / 3.0
	var blend := 1.0 - exp(-float(settings["bank_response"]) * delta)
	visual.rotation.z = lerpf(visual.rotation.z, -clampf(side, -1.0, 1.0) * deg_to_rad(float(settings["bank_degrees"])), blend)
	visual.position.y = sin(_clock * TAU * 0.5) * 0.05
	# The telegraph on the sponson guns: a slow swell while braking, a quick pulse while locked.
	var pulse := 1.0
	if phase == Phase.BRAKE:
		pulse = 1.0 + 0.15 * (1.0 - _phase_left / maxf(float(settings["brake_seconds"]), 0.001))
	elif phase == Phase.LOCK:
		pulse = 1.0 + 0.35 * absf(sin(_clock * TAU * 6.0))
	for path: String in ["Visual/SponsonLeft/GunsLeft", "Visual/SponsonRight/GunsRight"]:
		var sponson := get_node_or_null(path) as Node3D
		if sponson != null:
			sponson.scale = Vector3(pulse, pulse, 1.0)


## An amber glow at each sponson, hidden until a telegraph; built once.
func _add_glows() -> void:
	var look: Dictionary = settings["warning"]
	for path: String in ["Visual/SponsonLeft/GunsLeft", "Visual/SponsonRight/GunsRight"]:
		var sponson := get_node_or_null(path) as Node3D
		if sponson == null:
			continue
		var glow := Fx.glow(look["glow_color"], float(look["glow_size"]))
		glow.name = "Telegraph"
		glow.position.y = 0.28
		glow.visible = false
		sponson.add_child(glow)
		_glows.append(glow)


## `strength` 0 hides the glows; otherwise it scales them.
func _set_glows(strength: float) -> void:
	for glow: MeshInstance3D in _glows:
		glow.visible = strength > 0.0
		glow.scale = Vector3.ONE * maxf(strength, 0.001)
