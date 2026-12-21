extends StaticBody3D
## The gun turret (DESIGN §18): a stationary emplacement bolted to the canyon floor, the only enemy
## that does not hover. Its head yaws toward the nearest hostile ship and fires short bursts while it
## can see it. Rocks block its sight: it needs `lock_seconds` of unbroken line of sight before a burst,
## so a drone that breaks cover gets a beat to react. It is solid like a rock. It fires through the
## same Abilities node as every ship (loadout "turret" in data/abilities.json); its tuning lives in
## data/enemies.json. Hull damage stages (DESIGN §17) slow the head's traverse.

const SETTINGS_PATH := "res://data/enemies.json"
const GROUP := "turrets"
## Collision layer of rocks and walls: what blocks the turret's sight.
const SIGHT_MASK := 1
const Hull := preload("res://src/combat/hull.gd")

var settings: Dictionary
## The ship being fought, or null when no hostile ship is left.
var target: Node3D

var _rng := RandomNumberGenerator.new()
## Global yaw the head points along (0 faces -Z).
var _head_yaw := 0.0
var _sight_time := 0.0
var _rest_left := 0.0
var _shots_left := 0

@onready var visual: Node3D = $Visual
@onready var head: Node3D = $Visual/Head
@onready var hull: Node = $Hull
@onready var abilities: Node = $Abilities


func _ready() -> void:
	settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))["turret"]
	add_to_group(GROUP)
	collision_layer = 1  # solid like a rock: ships go around it
	collision_mask = 0
	position.y = settings["hover_height"]
	var shape := CylinderShape3D.new()
	shape.radius = settings["collision_radius"]
	shape.height = settings["collision_height"]
	$Collision.shape = shape
	$Collision.position.y = float(settings["collision_height"]) * 0.5 - float(settings["hover_height"])
	_head_yaw = rotation.y
	_rng.randomize()
	_rest_left = _rng.randf_range(float(settings["first_rest_min_seconds"]), float(settings["first_rest_max_seconds"]))
	_shots_left = int(settings["burst_shots"])
	hull.configure_stages(settings["damage_stages"])


## The damage-stage factor on the head's traverse (1.0 when intact).
func speed_multiplier() -> float:
	return float(settings["damage_stages"]["speed_multipliers"][hull.stage])


## Makes the turret's random choices repeatable (tests).
func seed_random(seed_value: int) -> void:
	_rng.seed = seed_value


## Skips the opening pause before its first burst (tests).
func skip_rest() -> void:
	_rest_left = 0.0


## True if the target is in range and no rock stands between the turret and it.
func can_see_target() -> bool:
	if target == null:
		return false
	var to_target := _to_target()
	if to_target.length() > float(settings["range"]):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position, target.global_position, SIGHT_MASK)
	var skipped: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		skipped.append(target.get_rid())
	query.exclude = skipped
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Seconds of unbroken sight so far (0 when it cannot see its target).
func sight_time() -> float:
	return _sight_time


## Global yaw the head points along.
func head_yaw() -> float:
	return _head_yaw


func _physics_process(delta: float) -> void:
	target = _nearest_target()
	_rest_left -= delta
	_traverse(delta)
	if can_see_target():
		_sight_time += delta
	else:
		_sight_time = 0.0
		return
	if _sight_time < float(settings["lock_seconds"]) or _rest_left > 0.0 or not _aligned():
		return
	# Only ask once the shell's cooldown is over: a refused press would be buffered and fire anyway.
	var shell: RefCounted = abilities.ability("primary")
	if shell != null and shell.is_ready() and abilities.request("primary", target.global_position):
		_shots_left -= 1
		if _shots_left <= 0:
			_shots_left = int(settings["burst_shots"])
			_rest_left = float(settings["rest_seconds"])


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


func _wanted_yaw() -> float:
	var look := _to_target()
	return atan2(-look.x, -look.z) if look.length() > 0.05 else _head_yaw


func _aligned() -> bool:
	var tolerance := deg_to_rad(float(settings["aim_tolerance_degrees"]))
	return absf(wrapf(_wanted_yaw() - _head_yaw, -PI, PI)) <= tolerance


func _traverse(delta: float) -> void:
	if target != null:
		var step := deg_to_rad(float(settings["traverse_degrees"])) * speed_multiplier() * delta
		var difference := wrapf(_wanted_yaw() - _head_yaw, -PI, PI)
		_head_yaw = wrapf(_head_yaw + clampf(difference, -step, step), -PI, PI)
	head.rotation.y = _head_yaw - rotation.y
