extends Node
## Hull points, shared by every ship (DESIGN §5, §11). Add it as a child named "Hull" of the ship's
## physics body. Damage arrives through take_damage(); a body whose is_invulnerable() returns true
## (the leader's dash) ignores it. At zero the hull emits `destroyed` and, unless free_on_destroy is
## off, removes the ship with an explosion (src/fx/fx.gd). Teams decide who can hurt whom: there is
## no friendly fire.
## Damage stages (DESIGN §17): a ship passes its thresholds from data/ through configure_stages().
## The hull is DAMAGED at or below the first fraction and CRIPPLED at or below the second, and emits
## `stage_changed` whenever damage, repair or a reset moves it across one. Unconfigured hulls stay
## INTACT.

signal damaged(damage: RefCounted, hull_left: float)
signal repaired(amount: float, hull_left: float)
signal destroyed(damage: RefCounted)
signal stage_changed(stage: int)

enum Stage { INTACT, DAMAGED, CRIPPLED }

const GROUP := "hulls"
const NODE_NAME := "Hull"
const Fx := preload("res://src/fx/fx.gd")

@export var max_hull := 100.0
@export var team := "squad"
@export var free_on_destroy := true

var hull := 0.0
var stage: int = Stage.INTACT

## Hull fractions at or below which each later stage starts: [damaged_at, crippled_at].
var _stage_thresholds: Array = []

@onready var body: Node3D = get_parent()


func _ready() -> void:
	hull = max_hull
	add_to_group(GROUP)


## Sets the stage thresholds from a ship's "damage_stages" data and recomputes the stage.
func configure_stages(stages: Dictionary) -> void:
	_stage_thresholds = [float(stages["damaged_at"]), float(stages["crippled_at"])]
	_update_stage()


## The stage a hull fraction falls in under this hull's thresholds.
func stage_for(hull_fraction: float) -> int:
	var found: int = Stage.INTACT
	for index in range(_stage_thresholds.size()):
		if hull_fraction <= _stage_thresholds[index] + 0.000001:
			found = index + 1
	return found


func _update_stage() -> void:
	var new_stage := stage_for(fraction())
	if new_stage != stage:
		stage = new_stage
		stage_changed.emit(stage)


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
	_update_stage()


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
	_update_stage()
	if hull <= 0.0:
		_destroy(damage)
	return dealt


func repair(amount: float) -> void:
	if not is_alive() or amount <= 0.0:
		return
	var before := hull
	hull = minf(hull + amount, max_hull)
	repaired.emit(hull - before, hull)
	_update_stage()


## Back to full and hittable again (used by respawning stand-ins).
func reset() -> void:
	hull = max_hull
	add_to_group(GROUP)
	_update_stage()


func _destroy(damage: RefCounted) -> void:
	hull = 0.0
	remove_from_group(GROUP)
	destroyed.emit(damage)
	if free_on_destroy and is_instance_valid(body):
		Fx.ship_destroyed(body)
		body.queue_free()
