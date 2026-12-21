extends Node3D
## One autocannon round (DESIGN §18), the Ravager's ability effect. It flies level and straight at the
## launcher's height toward the aim point, with no homing, and stops on the first thing it hits: a
## hostile hull takes its damage, and rocks stop it. It passes the room's invisible edge bounds and
## fades at the end of its range. Tuning is the ability's params in data/abilities.json.

const SCENE_PATH := "res://src/combat/autocannon_round.tscn"
const GROUP := "autocannon_rounds"
const Damage := preload("res://src/combat/damage.gd")
const Hull := preload("res://src/combat/hull.gd")
const Fx := preload("res://src/fx/fx.gd")

var direction := Vector3.FORWARD
var params: Dictionary
var team := ""
var role := ""
var source: Node

var _travelled := 0.0
var _last_position := Vector3.ZERO
var _exclude: Array[RID] = []


## The effect entry point (see ability.gd).
static func activate(user: Node3D, ability: RefCounted, aim_point: Variant, role_id: String) -> void:
	var origin := user.global_position
	var heading := Vector3.ZERO
	if aim_point != null:
		heading = aim_point - origin
		heading.y = 0.0
	if heading.length() < 0.1:
		heading = -user.global_basis.z
		heading.y = 0.0
	heading = heading.normalized()

	var shot: Node3D = Fx.resource(SCENE_PATH).instantiate()  # cached: reloading hitched
	var user_hull := Hull.of(user)
	shot.direction = heading
	shot.params = ability.params
	shot.team = user_hull.team if user_hull != null else ""
	shot.role = role_id
	shot.source = user
	user.get_parent().add_child(shot)
	shot.launch(origin, origin + heading * float(ability.params["spawn_offset"]))
	Fx.flipbook(user, origin + heading * 0.75, "autocannon_muzzle")


func launch(origin: Vector3, spawn_point: Vector3) -> void:
	add_to_group(GROUP)
	_last_position = origin
	global_position = spawn_point
	_travelled = origin.distance_to(spawn_point)
	global_basis = Basis.looking_at(direction, Vector3.UP)
	# No friendly fire: the ray ignores the shooter and its teammates.
	if source is CollisionObject3D:
		_exclude.append(source.get_rid())
	for hull: Node in get_tree().get_nodes_in_group(Hull.GROUP):
		if hull.team == team and hull.body is CollisionObject3D:
			_exclude.append(hull.body.get_rid())
	# The invisible room edges only keep ships in; rounds fly on over the drop.
	var bounds := get_parent().get_node_or_null("Bounds") as CollisionObject3D
	if bounds != null:
		_exclude.append(bounds.get_rid())


func _physics_process(delta: float) -> void:
	var next := global_position + direction * float(params["speed"]) * delta
	var query := PhysicsRayQueryParameters3D.create(_last_position, next)
	query.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		_strike(hit["collider"])
		return
	_travelled += global_position.distance_to(next)
	global_position = next
	_last_position = next
	if _travelled >= float(params["range"]):
		queue_free()


func _strike(collider: Object) -> void:
	var hull: Node = Hull.of(collider) if collider is Node else null
	if hull != null and hull.team != team and hull.is_alive():
		var attacker: Node = source if is_instance_valid(source) else null
		hull.take_damage(Damage.new(float(params["damage"]), attacker, "autocannon_hit", role, global_position))
	Fx.flipbook(self, global_position - direction * 0.07, "autocannon_impact")
	queue_free()
