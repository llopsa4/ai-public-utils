class_name Autofire
extends Node3D
## Automatic fire for every robot. Each robot keeps its own cooldown and picks its own target: the nearest
## block within range (horizontal distance, ties by spawn order) that its post allows and that it can see
## along a clear 3D line. Hits land at once and draw a short tracer. A robot that is transitioning cannot
## fire but its cooldown keeps running, so it can shoot as soon as it settles. `step()` is the whole
## per-frame update, so a test can call it with an exact delta.

signal shot_fired(robot: Robot, target: Target)

const MUZZLE_HEIGHT := 0.7  ## above the robot's feet; a ground shot stays under 0.8 m cover
const WORLD_MASK := 1  ## floor, walls, cover and perches
const TRACER_TIME := 0.08
const TRACER_COLOR := Color(1.0, 0.95, 0.55, 1)

@export var squad_path: NodePath
@export var targets_path: NodePath

var squad: Squad
var targets: Targets
var shots_fired: Dictionary = {}  ## Robot -> shots it has fired

var _cooldowns: Dictionary = {}  ## Robot -> seconds until it may fire
var _tracers: Array[Dictionary] = []
var _tracer_mesh := BoxMesh.new()
var _tracer_material := StandardMaterial3D.new()


func _ready() -> void:
	squad = get_node_or_null(squad_path) as Squad
	targets = get_node_or_null(targets_path) as Targets
	_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_material.albedo_color = TRACER_COLOR
	_tracer_mesh.size = Vector3(0.06, 0.06, 1.0)
	_tracer_mesh.material = _tracer_material


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_age_tracers(delta)
	if squad == null or targets == null:
		return
	for robot in squad.robots:
		if robot == null:
			continue
		var cooldown := maxf(float(_cooldowns.get(robot, 0.0)) - delta, 0.0)
		if cooldown <= 0.0 and not robot.transitioning:
			var target := find_target(robot)
			if target != null:
				_fire(robot, target)
				cooldown = robot.shot_interval
		_cooldowns[robot] = cooldown


## The block `robot` would shoot now, or null. The nearest in range that the post allows and that has a
## clear line, with ties broken by spawn order.
func find_target(robot: Robot) -> Target:
	if robot.transitioning:
		return null
	var candidates: Array[Dictionary] = []
	for target in targets.targets:
		var offset := target.global_position - robot.global_position
		offset.y = 0.0
		var distance := snappedf(offset.length(), 0.0001)
		if distance > robot.weapon_range or not robot.can_aim_at(offset):
			continue
		candidates.append({"distance": distance, "order": target.spawn_order, "target": target})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["distance"] != b["distance"]:
			return a["distance"] < b["distance"]
		return a["order"] < b["order"])
	for candidate in candidates:
		if has_clear_shot(robot, candidate["target"]):
			return candidate["target"]
	return null


## Whether nothing solid lies between the robot's weapon and the block's centre.
func has_clear_shot(robot: Robot, target: Target) -> bool:
	var aim := target.aim_point()
	var muzzle := muzzle_position(robot, aim - robot.global_position)
	var query := PhysicsRayQueryParameters3D.create(muzzle, aim, WORLD_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Where a shot toward `direction` leaves the robot. A robot on a perch fires from the edge of its structure
## on the side it faces, so it can hit blocks at the foot of the perch; the shot never starts inside it.
func muzzle_position(robot: Robot, direction: Vector3) -> Vector3:
	var origin := robot.global_position + Vector3(0.0, MUZZLE_HEIGHT, 0.0)
	if robot.is_elevated():
		var flat := Vector3(direction.x, 0.0, direction.z)
		var widest := maxf(absf(flat.x), absf(flat.z))
		if widest > 0.0001:
			origin += flat * (Perch.HALF_FOOTPRINT / widest)
	return origin


## Forget every cooldown, shot count and tracer.
func reset() -> void:
	_cooldowns.clear()
	shots_fired.clear()
	for tracer in _tracers:
		(tracer["node"] as Node).queue_free()
	_tracers.clear()


func cooldown_of(robot: Robot) -> float:
	return float(_cooldowns.get(robot, 0.0))


func shots_by(robot: Robot) -> int:
	return int(shots_fired.get(robot, 0))


func tracer_count() -> int:
	return _tracers.size()


func _fire(robot: Robot, target: Target) -> void:
	var aim := target.aim_point()
	var muzzle := muzzle_position(robot, aim - robot.global_position)
	shots_fired[robot] = shots_by(robot) + 1
	_spawn_tracer(muzzle, aim)
	target.take_damage(robot.damage)
	shot_fired.emit(robot, target)


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var tracer := MeshInstance3D.new()
	tracer.mesh = _tracer_mesh
	tracer.top_level = true
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tracer)
	var length := from.distance_to(to)
	tracer.global_position = (from + to) * 0.5
	if length > 0.001:
		tracer.look_at(to, Vector3.UP)
	tracer.scale = Vector3(1.0, 1.0, length)
	_tracers.append({"node": tracer, "left": TRACER_TIME})


func _age_tracers(delta: float) -> void:
	for tracer in _tracers.duplicate():
		tracer["left"] -= delta
		if tracer["left"] <= 0.0:
			(tracer["node"] as Node).queue_free()
			_tracers.erase(tracer)
