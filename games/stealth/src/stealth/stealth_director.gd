extends Node3D
## The stealth director for a level (DESIGN §9). It carries noises to the guards that hear them
## and draws their rings, turns Khai's footsteps into noises, relays calls for help, shares
## sightings during an alert, and reports the level's alert phase and its timer for the HUD.
## Put one in each level and point target at Khai.

signal phase_changed(phase: String)
## The level has just entered the alert phase: the HUD flashes and shakes the screen.
signal alert_raised(guard: Node)
signal noise_made(position: Vector3, radius: float)

const Config := preload("res://src/stealth/stealth_config.gd")
const NoiseRing := preload("res://src/stealth/noise_ring.gd")
## Level phases by severity. A suspicious guard does not change the phase.
const PHASES: Array[String] = ["", "caution", "evasion", "alert"]

@export var target: Node3D
@export var footsteps_enabled: bool = true
@export var draw_rings: bool = true

## "", "caution", "evasion" or "alert".
var phase: String = ""
var phase_time_left: float = 0.0
var guards: Array[Node] = []

var _step_clock: float = 0.0
var _last_alerting_guard: Node


func _enter_tree() -> void:
	add_to_group("stealth_director")


func register(guard: Node) -> void:
	if guards.has(guard):
		return
	guards.append(guard)
	guard.set("director", self)
	guard.connect("state_changed", _on_guard_state_changed)
	guard.tree_exiting.connect(_on_guard_leaving.bind(guard))


## A sound at a world position that carries radius metres. Guards inside the radius hear it.
func make_noise(position: Vector3, radius: float) -> void:
	if radius <= 0.0:
		return
	if draw_rings and is_inside_tree():
		var ring := NoiseRing.new()
		add_child(ring)
		ring.start(position, radius)
	noise_made.emit(position, radius)
	for guard: Node in guards:
		var offset := (guard as Node3D).global_position - position
		offset.y = 0.0
		if offset.length() <= radius:
			guard.call("hear", position)


func call_for_help(caller: Node, position: Vector3) -> void:
	var alert: Dictionary = Config.section("states")["alert"]
	var reach := float(alert["call_radius"])
	var from := (caller as Node3D).global_position
	for guard: Node in guards:
		if guard != caller and (guard as Node3D).global_position.distance_to(from) <= reach:
			guard.call("call_in", position)


func share_sighting(source: Node, position: Vector3) -> void:
	for guard: Node in guards:
		if guard != source:
			guard.call("share_sighting", position)


func _physics_process(delta: float) -> void:
	_footsteps(delta)
	_update_phase()


func _footsteps(delta: float) -> void:
	if not footsteps_enabled or target == null or not target.has_method("noise_radius"):
		return
	var radius := float(target.call("noise_radius"))
	if radius <= 0.0:
		_step_clock = 0.0
		return
	_step_clock -= delta
	if _step_clock <= 0.0:
		_step_clock += float(Config.section("footsteps")["interval"])
		make_noise(target.global_position, radius)


func _update_phase() -> void:
	var best := 0
	var time_left := 0.0
	for guard: Node in guards:
		if guard.has_method("is_active") and not guard.call("is_active"):
			continue
		var brain: RefCounted = guard.get("brain")
		var rank := PHASES.find(str(brain.get("state")))
		var guard_time := float(brain.get("state_time_left"))
		if rank > best:
			best = rank
			time_left = guard_time
		elif rank == best and rank > 0:
			time_left = maxf(time_left, guard_time)
	phase_time_left = maxf(0.0, time_left)
	var next := PHASES[best]
	if next == phase:
		return
	phase = next
	phase_changed.emit(phase)
	if phase == "alert":
		alert_raised.emit(_last_alerting_guard)


func _on_guard_state_changed(guard: Node, _previous: String, current: String) -> void:
	if current == "alert":
		_last_alerting_guard = guard


func _on_guard_leaving(guard: Node) -> void:
	guards.erase(guard)
