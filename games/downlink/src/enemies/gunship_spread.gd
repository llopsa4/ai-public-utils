extends RefCounted
## The heavy gunship's volley (DESIGN §18), an ability effect: `count` bolts fanned evenly across
## `arc_degrees`, centred on the aim point. Each one is an ordinary bolt (src/enemies/bolt.gd) with
## the ability's params, so rocks stop them and a dash passes through them.

const Bolt := preload("res://src/enemies/bolt.gd")


## The flat directions of one volley from `user` toward `aim_point` (null: straight ahead).
static func headings(user: Node3D, params: Dictionary, aim_point: Variant) -> Array[Vector3]:
	var centre := Vector3.ZERO
	if aim_point != null:
		centre = aim_point - user.global_position
		centre.y = 0.0
	if centre.length() < 0.1:
		centre = -user.global_basis.z
		centre.y = 0.0
	centre = centre.normalized()
	var count := maxi(int(params["count"]), 1)
	var arc := deg_to_rad(float(params["arc_degrees"]))
	var found: Array[Vector3] = []
	for index in range(count):
		var angle := 0.0 if count == 1 else lerpf(-arc * 0.5, arc * 0.5, float(index) / float(count - 1))
		found.append(centre.rotated(Vector3.UP, angle))
	return found


## The effect entry point (see ability.gd).
static func activate(user: Node3D, ability: RefCounted, aim_point: Variant, role_id: String) -> void:
	for heading: Vector3 in headings(user, ability.params, aim_point):
		Bolt.activate(user, ability, user.global_position + heading * 10.0, role_id)
