extends Node3D
## Plays a radio call once, when Khai first comes within `radius` of this node (S14). Place it at
## the spot that starts the call, for the slice the rice sacks (levels/slice.md §5).

const RadioCall := preload("res://src/comms/radio_call.gd")

@export var call_id := "rice_store"
@export var radius := 3.0

var fired := false


func _physics_process(_delta: float) -> void:
	if fired:
		return
	var director := get_tree().get_first_node_in_group("stealth_director")
	var khai: Node3D = director.target if director != null else null
	if khai != null:
		check(khai.global_position)


## Starts the call if `point` is inside the radius and the call has not played. Returns true when it starts.
func check(point: Vector3) -> bool:
	if fired or point.distance_to(global_position) > radius:
		return false
	var screen := RadioCall.ensure(get_tree())
	if screen.has_played(call_id):
		fired = true
		return false
	fired = screen.start(call_id)
	return fired
