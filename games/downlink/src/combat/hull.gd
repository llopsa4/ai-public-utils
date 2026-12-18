extends Node
## Hull points, shared by every ship (DESIGN §5, §11). Add it as a child named "Hull" of the ship's
## physics body. Damage arrives through take_damage(); a body whose is_invulnerable() returns true
## (the leader's dash) ignores it. At zero the hull emits `destroyed` and, unless free_on_destroy is
## off, removes the ship with a blast. Teams decide who can hurt whom: there is no friendly fire.

signal damaged(damage: RefCounted, hull_left: float)
signal repaired(amount: float, hull_left: float)
signal destroyed(damage: RefCounted)

const GROUP := "hulls"
const NODE_NAME := "Hull"
const Blast := preload("res://src/combat/blast.gd")

@export var max_hull := 100.0
@export var team := "squad"
@export var free_on_destroy := true
@export var destroy_blast_radius := 1.4

var hull := 0.0

@onready var body: Node3D = get_parent()


func _ready() -> void:
	hull = max_hull
	add_to_group(GROUP)


## The hull of a ship body, or null.
static func of(node: Node) -> Node:
	return node.get_node_or_null(NODE_NAME) if node != null else null


## Every living hull on another team than `team`.
static func hostiles_of(tree: SceneTree, own_team: String) -> Array:
	var found := []
	for hull_node: Node in tree.get_nodes_in_group(GROUP):
		if hull_node.team != own_team and hull_node.is_alive() and is_instance_valid(hull_node.body) \
				and hull_node.body.is_inside_tree():
			found.append(hull_node)
	return found


func setup(new_max: float, new_team: String) -> void:
	max_hull = new_max
	team = new_team
	hull = max_hull


func is_alive() -> bool:
	return hull > 0.0


func fraction() -> float:
	return hull / max_hull if max_hull > 0.0 else 0.0


## Applies a hit and returns the hull it removed (0 when ignored).
func take_damage(damage: RefCounted) -> float:
	if not is_alive() or damage.amount <= 0.0:
		return 0.0
	if body.has_method("is_invulnerable") and body.is_invulnerable():
		return 0.0
	var dealt := minf(damage.amount, hull)
	hull -= dealt
	damaged.emit(damage, hull)
	if hull <= 0.0:
		_destroy(damage)
	return dealt


func repair(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var before := hull
	hull = minf(hull + amount, max_hull)
	repaired.emit(hull - before, hull)


## Back to full and hittable again (used by respawning stand-ins).
func reset() -> void:
	hull = max_hull
	add_to_group(GROUP)


func _destroy(damage: RefCounted) -> void:
	hull = 0.0
	remove_from_group(GROUP)
	destroyed.emit(damage)
	if free_on_destroy and is_instance_valid(body):
		Blast.spawn(body.get_parent(), body.global_position, destroy_blast_radius)
		body.queue_free()
