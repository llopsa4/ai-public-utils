extends Node3D
## A slow enemy projectile (DESIGN §11), an ability effect. It flies level in a straight line, hurts
## the first hostile hull it reaches and bursts on rocks and walls or at the end of its range. A ship
## in the middle of its dash is invulnerable, so the bolt passes through it. Tuning is the ability's
## params in data/abilities.json.

const SCENE_PATH := "res://src/enemies/bolt.tscn"
const GROUP := "bolts"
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
var _tail: CPUParticles3D


## The effect entry point (see ability.gd). Aims from the user's ship toward the aim point.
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

	var bolt: Node3D = Fx.resource(SCENE_PATH).instantiate()  # cached: reloading hitched
	var user_hull := Hull.of(user)
	bolt.direction = heading
	bolt.params = ability.params
	bolt.team = user_hull.team if user_hull != null else ""
	bolt.role = role_id
	bolt.source = user
	user.get_parent().add_child(bolt)
	bolt.launch(origin, origin + heading * float(ability.params["spawn_offset"]))


## The look (DESIGN §13): a glowing amber slug with a short fading tail.
func _ready() -> void:
	var look: Dictionary = Fx.settings()["bolt"]
	add_child(Fx.glow(look["slug"]["color"], float(look["slug"]["size"])))
	var core := Fx.glow(look["core"]["color"], float(look["core"]["size"]))
	core.mesh.material.render_priority = 1  # drawn over the slug
	add_child(core)
	_tail = Fx.particles(look["tail"])
	_tail.name = "Tail"
	add_child(_tail)


func launch(origin: Vector3, spawn_point: Vector3) -> void:
	add_to_group(GROUP)
	_last_position = origin
	global_position = spawn_point
	_travelled = origin.distance_to(spawn_point)
	global_basis = Basis.looking_at(direction, Vector3.UP)
	# No friendly fire: the ray ignores the shooter and its teammates.
	for hull: Node in get_tree().get_nodes_in_group(Hull.GROUP):
		if hull.team == team and hull.body is CollisionObject3D:
			_exclude.append(hull.body.get_rid())
	if source is CollisionObject3D:
		_exclude.append(source.get_rid())


func _physics_process(delta: float) -> void:
	var remaining := maxf(float(params["range"]) - _travelled, 0.0)
	var step := minf(float(params["speed"]) * delta, remaining)
	var next := global_position + direction * step
	var hit := _cast(_last_position, next)
	if not hit.is_empty():
		global_position = hit["position"]
		_strike(hit["collider"])
		return
	_travelled += step
	global_position = next
	_last_position = next
	if step >= remaining:
		_burst()


## The first thing on the way that stops the bolt: invulnerable ships are skipped.
func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var skipped: Array[RID] = _exclude.duplicate()
	for attempt in range(4):
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = skipped
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return hit
		var collider: Object = hit["collider"]
		if collider is CollisionObject3D and collider.has_method("is_invulnerable") and collider.is_invulnerable():
			skipped.append(collider.get_rid())
			continue
		return hit
	return {}


func _strike(collider: Object) -> void:
	var hull: Node = Hull.of(collider) if collider is Node else null
	if hull != null and hull.team != team and hull.is_alive():
		var attacker: Node = source if is_instance_valid(source) else null
		hull.take_damage(Damage.new(float(params["damage"]), attacker, "bolt_hit", role, global_position))
	_burst()


func _burst() -> void:
	Fx.release(_tail)
	Fx.flipbook(self, global_position, "bolt_impact")
	queue_free()
