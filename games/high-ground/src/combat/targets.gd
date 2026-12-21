class_name Targets
extends Node3D
## The live test blocks: spawning up to the data file's cap, each block's goal, and the run's destruction
## total. A block heads for the nearest ground-level robot; when every robot is perched it heads for the
## foot of the nearest occupied perch. The run controller reads `destroyed_total` and its signal. `step()`
## is the whole per-frame update, so a test can call it with an exact delta.

signal target_destroyed(target: Target)
signal destroyed_total_changed(total: int)

const DATA_PATH := "res://data/targets.json"
const TARGET_SCENE := preload("res://src/combat/target.tscn")
const SPAWN_DISTANCE := 12.0
const SPAWN_DIRECTIONS := 16

static var _data: Dictionary = {}

@export var squad_path: NodePath
@export var floor_collision_path: NodePath
## When true, `step()` keeps the arena stocked with blocks near the selected robot. The run controller or a
## test can switch it off and call `spawn_target()` itself.
@export var auto_spawn := false
@onready var floor_half_extent := ((get_node(floor_collision_path) as CollisionShape3D).shape as BoxShape3D).size.x * 0.5

var squad: Squad
var targets: Array[Target] = []  ## live blocks in spawn order
var destroyed_total := 0
var max_live := 30
var spawn_interval := 1.0
var spawn_inset := 0.8
var rng := RandomNumberGenerator.new()

var _target_data: Dictionary = {}
var _spawn_clock := 0.0
var _spawned := 0
var _spawn_query := PhysicsShapeQueryParameters3D.new()


static func load_data() -> Dictionary:
	if _data.is_empty():
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		_data = JSON.parse_string(file.get_as_text()) if file != null else {}
	return _data


func _ready() -> void:
	var data := load_data()
	_target_data = data.get("target", {})
	var limits: Dictionary = data.get("limits", {})
	max_live = int(limits.get("max_live", max_live))
	spawn_interval = float(limits.get("spawn_interval", spawn_interval))
	spawn_inset = float(limits.get("spawn_inset", spawn_inset))
	squad = get_node_or_null(squad_path) as Squad
	var clearance := SphereShape3D.new()
	clearance.radius = 0.6
	_spawn_query.shape = clearance
	_spawn_query.collision_mask = 1 | 2 | 4
	rng.randomize()


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	for target in targets.duplicate():
		target.step(delta, goal_for(target))
	if auto_spawn:
		_spawn_clock += delta
		while _spawn_clock >= spawn_interval:
			_spawn_clock -= spawn_interval
			if _spawn_near_squad() == null:
				_spawn_clock = 0.0
				break


func live_count() -> int:
	return targets.size()


## Add a block at a ground position. Returns it, or null while the live cap is reached.
func spawn_target(world_position: Vector3) -> Target:
	if targets.size() >= max_live:
		return null
	var target := TARGET_SCENE.instantiate() as Target
	target.configure(_target_data, _spawned)
	_spawned += 1
	add_child(target)
	target.global_position = Vector3(world_position.x, 0.0, world_position.z)
	target.destroyed.connect(_on_target_destroyed)
	targets.append(target)
	return target


## Try a randomly oriented ring around the selected robot. At the perimeter, only inward points fit.
func _spawn_near_squad() -> Target:
	var robot := squad.get_active_robot()
	if robot == null or live_count() >= max_live:
		return null
	var center := robot.global_position if robot.perch == null else robot.perch.ground_landing()
	var start_angle := rng.randf() * TAU
	var edge := floor_half_extent - spawn_inset
	for index in SPAWN_DIRECTIONS:
		var angle := start_angle + TAU * index / SPAWN_DIRECTIONS
		var point := Vector3(center.x + cos(angle) * SPAWN_DISTANCE, 0.0,
			center.z + sin(angle) * SPAWN_DISTANCE)
		if absf(point.x) > edge or absf(point.z) > edge:
			continue
		_spawn_query.transform.origin = point + Vector3.UP * 0.65
		if get_world_3d().direct_space_state.intersect_shape(_spawn_query, 1).is_empty():
			return spawn_target(point)
	return null


## Where `target` is heading: the nearest ground-level robot, else the foot of the nearest occupied perch,
## else null. A robot is ground-level while it holds no perch, so one ascending or descending does not count.
func goal_for(target: Target) -> Variant:
	if squad == null:
		return null
	var best: Variant = null
	var best_distance := INF
	for robot in squad.robots:
		if robot == null or robot.perch != null:
			continue
		var distance := _flat_distance(target.global_position, robot.global_position)
		if distance < best_distance:
			best_distance = distance
			best = robot.global_position
	if best != null:
		return best
	for perch in squad.perches:
		if perch.is_free():
			continue
		var foot := perch.ground_landing()
		var distance := _flat_distance(target.global_position, foot)
		if distance < best_distance:
			best_distance = distance
			best = foot
	return best


## Remove every block and reset the destruction total and spawn clock.
func clear() -> void:
	for target in targets:
		target.queue_free()
	targets.clear()
	_spawn_clock = 0.0
	_spawned = 0
	if destroyed_total != 0:
		destroyed_total = 0
		destroyed_total_changed.emit(0)


func _on_target_destroyed(target: Target) -> void:
	if not targets.has(target):
		return
	targets.erase(target)
	destroyed_total += 1
	target.queue_free()
	target_destroyed.emit(target)
	destroyed_total_changed.emit(destroyed_total)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
