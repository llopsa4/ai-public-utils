class_name Run
extends Node3D
## The timed run: the clock, the seeded recruit draws, the choice state, the results and the full restart.
## It owns when things happen; `RunHud` only shows the state and relays the player's choice. A run lasts
## `duration` seconds. At each time in `recruit_times` it pauses and offers `offer_count` distinct unowned
## variants; the pick joins the squad on clear ground near the active robot. At `duration` it shows the
## results. At each time in `upgrade_times` it offers one squad upgrade and one individual upgrade (each
## drawn from the effects not yet earned this run); an individual pick then asks for a recipient by roster slot.
## Squad effects live here and apply to every robot, including later recruits; individual effects are tied to
## a slot. While a choice or the results are up, the clock stops and the squad, targets and autofire stop
## stepping and the squad stops reading input. `step()` is the whole clock update, so a test can call it with
## an exact delta (and switch off this node's own physics step).

signal state_changed(state: int)
signal choice_opened(offers: Array)  ## variant ids, in the order they are shown
signal recruited(robot: Robot, variant_id: String)
signal results_shown(destroyed: int)
signal run_started(seed_value: int)  ## a fresh run began, at startup or after a restart
signal choice_changed(kind: int)  ## the open choice moved to another step (a `Choice` value)
signal upgrade_taken(scope: String, id: String, slot: int)  ## slot is -1 for a squad upgrade

enum State { RUNNING, CHOOSING, RESULTS }
## What a CHOOSING state is asking for: a recruit, an upgrade, or the robot an individual upgrade goes to.
enum Choice { NONE, RECRUIT, UPGRADE, RECIPIENT }

const DATA_KEY := "run"
const UPGRADES_PATH := "res://data/upgrades.json"
const SCOPES: Array[String] = ["squad", "individual"]
static var _upgrade_data: Dictionary = {}
const SEED_ARG := "--seed="
## The recruit is checked as a robot-sized cylinder against the world (1), robots (2) and blocks (4).
const SPAWN_MASK := 1 | 2 | 4
const SPAWN_RADIUS := 0.7  ## the robot's 0.6 m body plus a margin
const TIME_EPSILON := 0.0001

@export var squad_path: NodePath
@export var targets_path: NodePath
@export var autofire_path: NodePath

var squad: Squad
var targets: Targets
var autofire: Autofire

var state := State.RUNNING
var elapsed := 0.0
var seed_value := 0
## While true the squad, targets and autofire step on their own; false during a choice or the results.
var combat_active := true
## The variant ids on offer during a choice, and the variants taken this run in order.
var offers: Array[String] = []
var recruits: Array[String] = []
var choice := Choice.NONE
## The upgrades on offer (each with `scope`, `id`, `name`, `text` and its effect), the one waiting for a
## recipient, and what has been earned: squad ids, and individual ids with the slot that holds each.
var upgrade_offers: Array[Dictionary] = []
var pending_upgrade: Dictionary = {}
var squad_upgrades: Array[String] = []
var personal_upgrades: Array[Dictionary] = []  ## each {"id": String, "slot": int}
var rng := RandomNumberGenerator.new()

var duration := 90.0
var recruit_times: Array[float] = [15.0, 50.0]
var recruit_pool: Array[String] = ["rapid", "heavy", "longshot"]
var offer_count := 2
var spawn_start_radius := 1.6
var spawn_max_radius := 8.0
var spawn_radius_step := 0.8
var spawn_angles := 16
var upgrade_times: Array[float] = [35.0, 70.0]

var _events: Array[Dictionary] = []  ## the recruit and upgrade times in order, each {"time", "kind"}
var _event_index := 0  ## how many events have passed
var _spawn_shape := CylinderShape3D.new()


func _ready() -> void:
	_load_data()
	squad = get_node_or_null(squad_path) as Squad
	targets = get_node_or_null(targets_path) as Targets
	autofire = get_node_or_null(autofire_path) as Autofire
	_spawn_shape.radius = SPAWN_RADIUS
	_spawn_shape.height = 1.0
	if squad != null:
		squad.robot_added.connect(_on_robot_added)
	begin(_seed_from_arguments())


func _physics_process(delta: float) -> void:
	step(delta)


## Advance the clock. Stops exactly at the next recruit or upgrade time or at the end of the run, so the event lands on
## its own time whatever the frame length; the rest of that frame is dropped. Does nothing during a choice or
## the results.
func step(delta: float) -> void:
	if state != State.RUNNING:
		return
	var next := _next_event_time()
	if elapsed + delta < next - TIME_EPSILON:
		elapsed += delta
		return
	elapsed = next
	if _event_index < _events.size():
		var kind: String = _events[_event_index]["kind"]
		_event_index += 1
		if kind == "recruit":
			_open_recruit_choice()
		else:
			_open_upgrade_choice()
	else:
		_show_results()


## Start a fresh run: restore the arena and roster, clear the clock, recruits, targets and cooldowns, and seed
## every draw from `new_seed` (a negative value draws a new one). Combat resumes.
func begin(new_seed := -1) -> void:
	seed_value = new_seed if new_seed >= 0 else int(randi() & 0x7FFFFFFF)
	rng.seed = seed_value
	elapsed = 0.0
	_event_index = 0
	offers.clear()
	recruits.clear()
	upgrade_offers.clear()
	pending_upgrade = {}
	squad_upgrades.clear()
	personal_upgrades.clear()
	choice = Choice.NONE
	if squad != null:
		squad.reset_roster()
	if targets != null:
		targets.clear()
		targets.rng.seed = hash(seed_value)
	if autofire != null:
		autofire.reset()
	_set_combat(true)
	_set_state(State.RUNNING)
	run_started.emit(seed_value)


## Restart from the results (or at any time) with a fresh seed.
func restart() -> void:
	begin(-1)


## Take offer `index` of the open choice: the variant joins the next empty slot on clear ground near the
## active robot, the selection stays where it was, and the run resumes. Returns the new robot, or null when
## no choice is open, the index is wrong or the roster is full.
func choose(index: int) -> Robot:
	if state != State.CHOOSING or choice != Choice.RECRUIT or index < 0 or index >= offers.size() or squad == null:
		return null
	var variant := offers[index]
	var robot := squad.add_robot(variant, find_spawn_point(_anchor_point()))
	if robot == null:
		return null
	recruits.append(variant)
	offers.clear()
	choice = Choice.NONE
	_set_combat(true)
	_set_state(State.RUNNING)
	recruited.emit(robot, variant)
	return robot


## Take upgrade offer `index` of the open upgrade choice. A squad upgrade applies to every robot and the run
## resumes; an individual one moves the choice on to picking its recipient. Returns false when no upgrade
## choice is open or the index is wrong.
func choose_upgrade(index: int) -> bool:
	if state != State.CHOOSING or choice != Choice.UPGRADE or index < 0 or index >= upgrade_offers.size():
		return false
	var offer := upgrade_offers[index]
	if offer["scope"] == "squad":
		squad_upgrades.append(offer["id"])
		_finish_upgrade(offer["scope"], offer["id"], -1)
	else:
		pending_upgrade = offer
		choice = Choice.RECIPIENT
		choice_changed.emit(choice)
	return true


## Give the pending individual upgrade to the robot in roster slot `slot` (0-based) and resume the run.
## Returns false when no recipient is being asked for or the slot holds no robot.
func choose_recipient(slot: int) -> bool:
	if state != State.CHOOSING or choice != Choice.RECIPIENT or squad == null or squad.get_robot(slot) == null:
		return false
	personal_upgrades.append({"id": pending_upgrade["id"], "slot": slot})
	_finish_upgrade(pending_upgrade["scope"], pending_upgrade["id"], slot)
	return true


## Step back from picking a recipient to the two upgrade offers. Returns false at any other step.
func back_to_offers() -> bool:
	if state != State.CHOOSING or choice != Choice.RECIPIENT:
		return false
	pending_upgrade = {}
	choice = Choice.UPGRADE
	choice_changed.emit(choice)
	return true


## Seconds since the run began, not counting any choice or results screen.
func time_left() -> float:
	return maxf(duration - elapsed, 0.0)


## The variants the squad has not recruited yet, in pool order.
func unowned_variants() -> Array[String]:
	var owned: Array[String] = []
	if squad != null:
		for robot in squad.robots:
			if robot != null:
				owned.append(robot.variant_id)
	var free: Array[String] = []
	for id in recruit_pool:
		if not owned.has(id):
			free.append(id)
	return free


## Draw up to `count` distinct unowned variants with the run's seeded generator.
func draw_offers(count: int) -> Array[String]:
	var free := unowned_variants()
	var drawn: Array[String] = []
	while drawn.size() < count and not free.is_empty():
		drawn.append(free.pop_at(rng.randi_range(0, free.size() - 1)))
	return drawn


## The offer for upgrade `id` of `scope` ("squad" or "individual"): its data plus `scope` and `id`. Empty when
## the id is unknown.
func upgrade_info(scope: String, id: String) -> Dictionary:
	var scope_data: Dictionary = _upgrade_data.get(scope, {})
	var entry: Dictionary = scope_data.get(id, {})
	if entry.is_empty():
		return {}
	var info := entry.duplicate()
	info["scope"] = scope
	info["id"] = id
	return info


## Whether an effect has been taken this run, as a squad or an individual upgrade.
func is_earned(id: String) -> bool:
	if squad_upgrades.has(id):
		return true
	for entry in personal_upgrades:
		if entry["id"] == id:
			return true
	return false


## The effects that apply to the robot in `slot`: every squad effect and that slot's own.
func effects_for(slot: int) -> Array[Dictionary]:
	var effects: Array[Dictionary] = []
	for id in squad_upgrades:
		effects.append(upgrade_info("squad", id))
	for entry in personal_upgrades:
		if entry["slot"] == slot:
			effects.append(upgrade_info("individual", entry["id"]))
	return effects


## The personal upgrade ids the robot in `slot` holds.
func personal_ids(slot: int) -> Array[String]:
	var ids: Array[String] = []
	for entry in personal_upgrades:
		if entry["slot"] == slot:
			ids.append(entry["id"])
	return ids


## Draw one upgrade of each scope with the run's seeded generator, from the effects not earned yet. A scope
## with nothing left offers nothing.
func draw_upgrade_offers() -> Array[Dictionary]:
	var drawn: Array[Dictionary] = []
	for scope in SCOPES:
		var scope_data: Dictionary = _upgrade_data.get(scope, {})
		var free: Array[String] = []
		for id: String in scope_data:
			if not is_earned(id):
				free.append(id)
		if not free.is_empty():
			drawn.append(upgrade_info(scope, free[rng.randi_range(0, free.size() - 1)]))
	return drawn


## Push the earned effects onto every robot's live settings.
func apply_upgrades() -> void:
	if squad == null:
		return
	for robot in squad.robots:
		if robot != null:
			robot.set_upgrades(effects_for(robot.slot))


## The clear ground point nearest to `near` for a new robot: rings of candidate points outward from `near`,
## starting at a seeded angle, checked as a robot-sized cylinder against the floor, walls, cover, perches,
## robots and blocks. Falls back to a floor grid, then to `near` itself.
func find_spawn_point(near: Vector3) -> Vector3:
	var start_angle := rng.randf() * TAU
	var radius := spawn_start_radius
	while radius <= spawn_max_radius + TIME_EPSILON:
		for index in spawn_angles:
			var angle := start_angle + TAU * float(index) / float(spawn_angles)
			var point := Vector3(near.x + cos(angle) * radius, 0.0, near.z + sin(angle) * radius)
			if is_clear_ground(point):
				return point
		radius += spawn_radius_step
	var best: Variant = null
	var best_distance := INF
	var grid_limit := floori(targets.floor_half_extent - SPAWN_RADIUS)
	for ix in range(-grid_limit, grid_limit + 1):
		for iz in range(-grid_limit, grid_limit + 1):
			var point := Vector3(ix, 0.0, iz)
			var distance := Vector2(point.x - near.x, point.z - near.z).length()
			if distance < best_distance and is_clear_ground(point):
				best_distance = distance
				best = point
	return best if best != null else Vector3(near.x, 0.0, near.z)


## Whether a robot standing at `point` would fit on the floor without touching anything solid.
func is_clear_ground(point: Vector3) -> bool:
	var limit := targets.floor_half_extent - SPAWN_RADIUS
	if absf(point.x) > limit or absf(point.z) > limit:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _spawn_shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(point.x, 0.7, point.z))
	query.collision_mask = SPAWN_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _load_data() -> void:
	var run_data: Dictionary = Robot.load_data().get(DATA_KEY, {})
	duration = float(run_data.get("duration", duration))
	recruit_times = _floats(run_data.get("recruit_times", recruit_times))
	recruit_pool = _strings(run_data.get("recruit_pool", recruit_pool))
	offer_count = int(run_data.get("offer_count", offer_count))
	spawn_start_radius = float(run_data.get("spawn_start_radius", spawn_start_radius))
	spawn_max_radius = float(run_data.get("spawn_max_radius", spawn_max_radius))
	spawn_radius_step = float(run_data.get("spawn_radius_step", spawn_radius_step))
	spawn_angles = int(run_data.get("spawn_angles", spawn_angles))
	_upgrade_data = _read_upgrade_data()
	upgrade_times = _floats(_upgrade_data.get("times", upgrade_times))
	_events.clear()
	for time in recruit_times:
		_events.append({"time": time, "kind": "recruit"})
	for time in upgrade_times:
		_events.append({"time": time, "kind": "upgrade"})
	_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] < b["time"])


static func _read_upgrade_data() -> Dictionary:
	var file := FileAccess.open(UPGRADES_PATH, FileAccess.READ)
	return JSON.parse_string(file.get_as_text()) if file != null else {}


func _next_event_time() -> float:
	if _event_index < _events.size():
		return minf(_events[_event_index]["time"], duration)
	return duration


func _open_recruit_choice() -> void:
	if squad == null or squad.robot_count() >= Squad.SLOT_COUNT:
		return
	var drawn := draw_offers(offer_count)
	if drawn.is_empty():
		return
	offers = drawn
	choice = Choice.RECRUIT
	_set_combat(false)
	_set_state(State.CHOOSING)
	choice_opened.emit(offers.duplicate())
	choice_changed.emit(choice)


func _open_upgrade_choice() -> void:
	var drawn := draw_upgrade_offers()
	if drawn.is_empty():
		return
	upgrade_offers = drawn
	pending_upgrade = {}
	choice = Choice.UPGRADE
	_set_combat(false)
	_set_state(State.CHOOSING)
	choice_changed.emit(choice)


func _finish_upgrade(scope: String, id: String, slot: int) -> void:
	upgrade_offers.clear()
	pending_upgrade = {}
	choice = Choice.NONE
	apply_upgrades()
	_set_combat(true)
	_set_state(State.RUNNING)
	upgrade_taken.emit(scope, id, slot)


# A robot added by any route (a recruit, or a test fixture) starts with the effects its slot has earned.
func _on_robot_added(robot: Robot, slot: int) -> void:
	robot.set_upgrades(effects_for(slot))


func _show_results() -> void:
	_set_combat(false)
	_set_state(State.RESULTS)
	results_shown.emit(targets.destroyed_total if targets != null else 0)


# Where a recruit is placed: the active robot's ground position, or the foot of its perch while it is up.
func _anchor_point() -> Vector3:
	var robot := squad.get_active_robot()
	if robot == null:
		return Vector3.ZERO
	if robot.perch != null:
		return robot.perch.ground_landing()
	return Vector3(robot.global_position.x, 0.0, robot.global_position.z)


func _set_combat(active: bool) -> void:
	combat_active = active
	for node: Node in [squad, targets, autofire]:
		if node != null:
			node.set_physics_process(active)
	if squad != null:
		squad.set_process_unhandled_input(active)


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(new_state)


func _seed_from_arguments() -> int:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(SEED_ARG) and argument.substr(SEED_ARG.length()).is_valid_int():
			return maxi(int(argument.substr(SEED_ARG.length())), 0)
	return -1


static func _floats(values: Array) -> Array[float]:
	var result: Array[float] = []
	for value in values:
		result.append(float(value))
	return result


static func _strings(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(str(value))
	return result
