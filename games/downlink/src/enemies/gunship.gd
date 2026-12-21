extends CharacterBody3D
## The heavy gunship (DESIGN §18): slow, with a big hull, it anchors the finale. It holds a standoff
## ring around the nearest hostile ship, drifting sideways and now and then switching direction, and
## every `volley_seconds` fires a wide fan of bolts (the "spread" effect, src/enemies/gunship_spread.gd)
## after a windup that telegraphs it. Every other volley turns the fan by half a gap, so a drone that
## stands still in one gap is caught by the next. It fires through the same Abilities node as every
## ship (loadout "gunship" in data/abilities.json); its tuning lives in data/enemies.json. Its damage
## stages (DESIGN §17) scale its speed and acceleration.

signal volley_fired(index: int)

const SETTINGS_PATH := "res://data/enemies.json"
const GROUP := "gunships"
const Hull := preload("res://src/combat/hull.gd")

var settings: Dictionary
## The ship being fought, or null when no hostile ship is left (it then drifts to a stop).
var target: Node3D
## Volleys fired so far; odd ones are turned by half a gap.
var volleys := 0

var _rng := RandomNumberGenerator.new()
var _orbit_sign := 1.0
var _drift_left := 0.0
var _volley_left := 0.0
var _clock := 0.0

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
	_volley_left = _rng.randf_range(float(settings["first_volley_min_seconds"]), float(settings["first_volley_max_seconds"]))
	hull.configure_stages(settings["damage_stages"])


## The damage-stage factor on its speed and acceleration (1.0 when intact).
func speed_multiplier() -> float:
	return float(settings["damage_stages"]["speed_multipliers"][hull.stage])


## Makes the gunship's random choices repeatable (tests).
func seed_random(seed_value: int) -> void:
	_rng.seed = seed_value
	_new_drift()


## Seconds until the next volley fires.
func volley_left() -> float:
	return _volley_left


## Sets the seconds until the next volley (tests).
func set_volley_left(seconds: float) -> void:
	_volley_left = seconds


## True while it winds up to fire.
func is_winding_up() -> bool:
	return target != null and _volley_left <= float(settings["windup_seconds"])


## The turn, in radians, of the volley numbered `index`: half a gap on odd volleys.
func volley_offset(index: int) -> float:
	var params: Dictionary = abilities.ability("primary").params
	var count := int(params["count"])
	if count < 2 or index % 2 == 0:
		return 0.0
	return deg_to_rad(float(params["arc_degrees"])) / float(count - 1) * 0.5


func _physics_process(delta: float) -> void:
	_clock += delta
	target = _nearest_target()
	_drift_left -= delta
	if _drift_left <= 0.0:
		_orbit_sign = -_orbit_sign
		_new_drift()
	if target != null:
		_volley_left -= delta
		if _volley_left <= 0.0:
			_fire()

	var wanted := _wanted_velocity() * speed_multiplier()
	velocity = velocity.move_toward(wanted, float(settings["acceleration"]) * speed_multiplier() * delta)
	velocity.y = 0.0
	move_and_slide()
	position.y = settings["hover_height"]
	_turn(delta)
	_update_visual(delta)


func _new_drift() -> void:
	var standoff: Dictionary = settings["standoff"]
	_drift_left = _rng.randf_range(float(standoff["drift_min_seconds"]), float(standoff["drift_max_seconds"]))


func _fire() -> void:
	var spread: RefCounted = abilities.ability("primary")
	if spread == null or not spread.is_ready():
		return
	var aim := _to_target().rotated(Vector3.UP, volley_offset(volleys))
	if abilities.request("primary", global_position + aim):
		volley_fired.emit(volleys)
		volleys += 1
		_volley_left = float(settings["volley_seconds"])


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


## Slides around the standoff ring, steering back toward it when too close or too far.
func _wanted_velocity() -> Vector3:
	if target == null:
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
	# The windup telegraph: the sponson guns pulse before a volley.
	var pulse := 1.0
	if is_winding_up():
		pulse = 1.0 + 0.35 * absf(sin(_clock * TAU * 6.0))
	for sponson: Node3D in [$Visual/SponsonLeft/GunsLeft, $Visual/SponsonRight/GunsRight]:
		sponson.scale = Vector3(pulse, pulse, 1.0)
