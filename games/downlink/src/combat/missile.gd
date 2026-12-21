extends Node3D
## The Striker missile (DESIGN §11), an ability effect. It flies level at the launcher's height
## toward the aim point, can home on a hostile hull ahead of it, and explodes on the first thing it
## hits or at the end of its range. A direct hit deals hit_damage to that hull; every other hostile
## hull within splash_radius takes splash_damage. Tuning is the ability's params in
## data/abilities.json.

const SCENE_PATH := "res://src/combat/missile.tscn"
const GROUP := "missiles"
const Damage := preload("res://src/combat/damage.gd")
const Hull := preload("res://src/combat/hull.gd")
const Fx := preload("res://src/fx/fx.gd")

var direction := Vector3.FORWARD
var params: Dictionary
var team := ""
var role := ""
var source: Node
var target: Node = null

var _travelled := 0.0
var _last_position := Vector3.ZERO
var _exclude: Array[RID] = []
var _flare: MeshInstance3D
var _trail: CPUParticles3D
var _flare_size := 1.0
var _flicker := 0.0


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

	var missile: Node3D = Fx.resource(SCENE_PATH).instantiate()  # cached: reloading hitched
	var user_hull := Hull.of(user)
	missile.direction = heading
	missile.params = ability.params
	missile.team = user_hull.team if user_hull != null else ""
	missile.role = role_id
	missile.source = user
	user.get_parent().add_child(missile)
	missile.launch(origin, origin + heading * float(ability.params["spawn_offset"]))


## The look (DESIGN §13): the model, an amber-white flare at the nozzle and a grey smoke trail.
func _ready() -> void:
	var look: Dictionary = Fx.settings()["missile"]
	var flare: Dictionary = look["flare"]
	_flare = Fx.glow(flare["color"], float(flare["size"]))
	_flare.position = Vector3(0.0, 0.0, float(flare["offset"]))
	_flicker = float(flare["flicker"])
	add_child(_flare)
	_trail = Fx.particles(look["smoke"])
	_trail.name = "Smoke"
	_trail.position = _flare.position
	_trail.direction = Vector3.BACK
	_trail.spread = 12.0
	add_child(_trail)


func _process(_delta: float) -> void:
	_flare.scale = Vector3.ONE * (1.0 + randf_range(-_flicker, _flicker))


func launch(origin: Vector3, spawn_point: Vector3) -> void:
	add_to_group(GROUP)
	_last_position = origin
	global_position = spawn_point
	_travelled = origin.distance_to(spawn_point)
	_face()
	# No friendly fire: the ray ignores the launcher and its teammates.
	if source is CollisionObject3D:
		_exclude.append(source.get_rid())
	for hull: Node in get_tree().get_nodes_in_group(Hull.GROUP):
		if hull.team == team and hull.body is CollisionObject3D:
			_exclude.append(hull.body.get_rid())


func _physics_process(delta: float) -> void:
	_steer(delta)
	var next := global_position + direction * float(params["speed"]) * delta
	var query := PhysicsRayQueryParameters3D.create(_last_position, next)
	query.exclude = _exclude
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		_explode(hit["collider"])
		return
	_travelled += global_position.distance_to(next)
	global_position = next
	_last_position = next
	_face()
	if _travelled >= float(params["range"]):
		_explode(null)


func _steer(delta: float) -> void:
	var turn_rate := deg_to_rad(float(params.get("homing_turn_degrees", 0.0)))
	if turn_rate <= 0.0:
		return
	if target == null or not is_instance_valid(target) or not target.is_alive() \
			or not is_instance_valid(target.body):
		target = _acquire()
	if target == null:
		return
	var to_target: Vector3 = target.body.global_position - global_position
	to_target.y = 0.0
	if to_target.length() < 0.01:
		return
	var angle := direction.signed_angle_to(to_target.normalized(), Vector3.UP)
	direction = direction.rotated(Vector3.UP, clampf(angle, -turn_rate * delta, turn_rate * delta)).normalized()


## The hostile hull within homing range whose bearing is closest to the flight line, inside the cone.
func _acquire() -> Node:
	var half_cone := deg_to_rad(float(params.get("homing_cone_degrees", 0.0))) / 2.0
	var reach := float(params.get("homing_range", 0.0))
	var best: Node = null
	var best_angle := INF
	for hull: Node in Hull.hostiles_of(get_tree(), team):
		var to_hull: Vector3 = hull.body.global_position - global_position
		to_hull.y = 0.0
		if to_hull.length() > reach or to_hull.length() < 0.01:
			continue
		var angle := absf(direction.signed_angle_to(to_hull.normalized(), Vector3.UP))
		if angle <= half_cone and angle < best_angle:
			best = hull
			best_angle = angle
	return best


func _explode(collider: Object) -> void:
	var attacker: Node = source if is_instance_valid(source) else null
	var direct: Node = Hull.of(collider) if collider is Node else null
	if direct != null and direct.team != team and direct.is_alive():
		direct.take_damage(Damage.new(float(params["hit_damage"]), attacker, "missile_hit", role, global_position))
	else:
		direct = null
	var radius := float(params["splash_radius"])
	for hull: Node in Hull.hostiles_of(get_tree(), team):
		if hull == direct:
			continue
		var offset: Vector3 = hull.body.global_position - global_position
		offset.y = 0.0
		if offset.length() <= radius:
			hull.take_damage(Damage.new(float(params["splash_damage"]), attacker, "missile_splash", role, global_position))
	Fx.release(_trail)
	Fx.flipbook(self, global_position, "missile_explosion")
	# No scorch where the missile meets the invisible room edge over the riverbed drop.
	if not (collider is Node and collider.name == "Bounds"):
		Fx.scorch(self, global_position)
	Fx.shake(self, "missile_hit")
	queue_free()


func _face() -> void:
	global_basis = Basis.looking_at(direction, Vector3.UP)
