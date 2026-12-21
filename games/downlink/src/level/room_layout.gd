extends RefCounted
## Room geometry for the Canyons run (DESIGN §18). data/rooms.json places things in the screen axes
## of the isometric camera: u runs right across the screen and v down it, in world units from the
## room centre. A cover layout moves each named rock's collision body under `Cover` together with its
## scanned mesh, `CanyonArt/<name> scan`, so what the player sees is what blocks shots.

const HALF_SQRT2 := 0.7071067811865476


## A screen spot [u, v] on the ground plane, at `height`.
static func to_world(spot: Array, height := 0.0) -> Vector3:
	var u := float(spot[0])
	var v := float(spot[1])
	return Vector3((u + v) * HALF_SQRT2, height, (v - u) * HALF_SQRT2)


## A world position in screen axes (u, v).
static func to_screen(position: Vector3) -> Vector2:
	return Vector2((position.x - position.z) * HALF_SQRT2, (position.x + position.z) * HALF_SQRT2)


## Moves each rock the layout names to its [u, v, yaw]. Rocks it does not name stay as authored.
static func apply_cover(room: Node3D, layout: Dictionary) -> void:
	for rock_name: String in layout:
		var spot: Array = layout[rock_name]
		var ground := to_world(spot)
		for path in ["Cover/" + rock_name, "CanyonArt/%s scan" % rock_name]:
			var rock := room.get_node_or_null(path) as Node3D
			if rock == null:
				push_error("Cover layout names a missing rock: " + path)
				continue
			rock.position = Vector3(ground.x, rock.position.y, ground.z)
			rock.rotation_degrees.y = float(spot[2])


## Ground spots for `count` ships entering from `sides`: ships go to the sides in turn and spread
## evenly along each side's edge (data/rooms.json "spawn_edges").
static func entry_spots(edges: Dictionary, sides: Array, count: int) -> Array[Vector3]:
	var per_side := {}
	for index in range(count):
		var side: String = sides[index % sides.size()]
		per_side[side] = int(per_side.get(side, 0)) + 1
	var spots: Array[Vector3] = []
	var placed := {}
	for index in range(count):
		var side: String = sides[index % sides.size()]
		var edge: Dictionary = edges[side]
		var slot := int(placed.get(side, 0)) + 1
		placed[side] = slot
		var along := float(slot) / float(int(per_side[side]) + 1)
		var from := Vector2(float(edge["from"][0]), float(edge["from"][1]))
		var to := Vector2(float(edge["to"][0]), float(edge["to"][1]))
		var at := from.lerp(to, along)
		spots.append(to_world([at.x, at.y]))
	return spots
