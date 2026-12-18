extends Node
## Found bodies (DESIGN §9 body rules). Put one in each level. It lets every active guard look
## for downed guards: a dead body raises a full alert; a knocked-out guard is walked over to and
## woken early, and then both search the area without a full alert. A body hidden in a hiding
## spot is never found.

const Config := preload("res://src/stealth/stealth_config.gd")
const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const BODY_EYE := 0.3

var _bodies: Dictionary = {}
var _clock: float = 0.0


func _enter_tree() -> void:
	add_to_group("bodies")


func _ready() -> void:
	_bodies = WeaponsConfig.section("bodies")


func _physics_process(delta: float) -> void:
	_clock -= delta
	if _clock > 0.0:
		return
	_clock = float(_bodies["check_interval"])
	check(get_tree().get_nodes_in_group("guards"))


## One look by every active guard at every downed one. Tests call it directly.
func check(guards: Array) -> void:
	var downed: Array[Node] = []
	for guard: Node in guards:
		if _findable(guard):
			downed.append(guard)
	if downed.is_empty():
		return
	for watcher: Node in guards:
		if not watcher.call("is_active"):
			continue
		for body: Node in downed:
			if _findable(body) and can_see(watcher, body):
				_found(watcher, body)


## True when the watcher's sight reaches the body, lying on the ground.
static func can_see(watcher: Node, body: Node) -> bool:
	var guard := watcher as Node3D
	var target := body as Node3D
	var profile: Dictionary = watcher.get("profile")
	var to := target.global_position - guard.global_position
	to.y = 0.0
	var distance := to.length()
	var reach := float(profile["range"]) * float(WeaponsConfig.section("bodies")["sight_factor"])
	if distance > reach:
		return false
	if distance > float(profile["near_radius"]):
		var half_angle := deg_to_rad(float(profile["half_angle_degrees"]))
		if (watcher.call("forward") as Vector3).angle_to(to / distance) > half_angle:
			return false
	if not guard.is_inside_tree():
		return false
	var eye := guard.global_position + Vector3.UP * float(profile["eye_height"])
	var point := target.global_position + Vector3.UP * BODY_EYE
	var exclude: Array[RID] = [(guard as CollisionObject3D).get_rid(), (target as CollisionObject3D).get_rid()]
	var query := PhysicsRayQueryParameters3D.create(eye, point, int(Config.data()["world_mask"]), exclude)
	return guard.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _findable(guard: Node) -> bool:
	if not is_instance_valid(guard) or guard.call("is_active") or guard.get("hidden"):
		return false
	if str(guard.get("condition")) == "dead":
		return not guard.get("found")
	return guard.get("rescuer") == null


func _found(watcher: Node, body: Node) -> void:
	var at := (body as Node3D).global_position
	if str(body.get("condition")) == "dead":
		body.set("found", true)
		var brain: RefCounted = watcher.get("brain")
		brain.call("raise_alert", at)
	else:
		watcher.call("go_wake", body)
