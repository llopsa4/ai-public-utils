extends Marker3D
## A place to hide a body (DESIGN §9): tall grass, under a hut, a ditch or a tunnel alcove.
## Levels mark them with this node. A body dropped within radius metres is hidden for good.

@export var radius: float = 1.2
## What the spot is, for prompts and the level designer: grass, hut, ditch or alcove.
@export var kind: String = "grass"


func _enter_tree() -> void:
	add_to_group("hiding_spots")


func contains(point: Vector3) -> bool:
	var offset := point - global_position
	offset.y = 0.0
	return offset.length() <= radius


## The spot that contains point, or null.
static func spot_at(tree: SceneTree, point: Vector3) -> Node:
	for spot: Node in tree.get_nodes_in_group("hiding_spots"):
		if spot.call("contains", point):
			return spot
	return null
