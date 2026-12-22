extends RefCounted
## Room geometry for the Canyons run (DESIGN §18). data/rooms.json places things in the screen axes
## of the isometric camera: u runs right across the screen and v down it, in world units from the
## room centre. A cover layout moves each named rock's collision body under `Cover` together with its
## scanned mesh, `CanyonArt/<name> scan`, so what the player sees is what blocks shots.

const HALF_SQRT2 := 0.7071067811865476
const ARENA_SCALE := 2.23606797749979  # sqrt(5), for five times the ground area
const ARENA_HALF_SIZE := Vector2(12.0, 11.0) * ARENA_SCALE


static func expand_position(position: Vector3) -> Vector3:
	return Vector3(position.x * ARENA_SCALE, position.y, position.z * ARENA_SCALE)


## Expands the playable canyon floor. Cover and decorative props keep their original size.
static func expand_arena(room: Node3D) -> void:
	var floor: CollisionShape3D = room.get_node("Floor/Collision")
	var floor_shape: BoxShape3D = floor.shape.duplicate()
	floor_shape.size = expand_position(floor_shape.size)
	floor.shape = floor_shape

	var bounds := room.get_node("Bounds")
	var wall_centres := {
		"Right": [ARENA_HALF_SIZE.x + 0.5, 0.0],
		"Left": [-ARENA_HALF_SIZE.x - 0.5, 0.0],
		"Top": [0.0, -ARENA_HALF_SIZE.y - 0.5],
		"Bottom": [0.0, ARENA_HALF_SIZE.y + 0.5],
	}
	for wall: CollisionShape3D in bounds.get_children():
		wall.position = to_world(wall_centres[wall.name], wall.position.y)
		var shape: BoxShape3D = wall.shape.duplicate()
		if shape.size.x < shape.size.z:
			shape.size.z = 2.0 * ARENA_HALF_SIZE.y + 2.0
		else:
			shape.size.x = 2.0 * ARENA_HALF_SIZE.x + 2.0
		wall.shape = shape

	for rock: Node3D in room.get_node("Cover").get_children():
		rock.position = expand_position(rock.position)
	var art := room.get_node("CanyonArt")
	var terrain_scale := Transform3D(Basis.from_scale(expand_position(Vector3.ONE)), Vector3.ZERO)
	for piece: Node3D in art.get_children():
		if piece.name.ends_with(" scan") or piece.name.begins_with("Loose stone") \
				or piece.name.begins_with("Wreck fragment"):
			piece.position = expand_position(piece.position)
		else:
			piece.transform = terrain_scale * piece.transform

	# The follow camera sees beyond the playable shelf near the edges.
	var surroundings := MeshInstance3D.new()
	surroundings.name = "CanyonSurroundings"
	var ground := PlaneMesh.new()
	ground.size = Vector2(130.0, 130.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.32, 0.24, 0.19)
	ground.material = material
	surroundings.mesh = ground
	surroundings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surroundings.position.y = -1.08
	room.add_child(surroundings)


## A screen spot [u, v] on the ground plane, at `height`.
static func to_world(spot: Array, height := 0.0) -> Vector3:
	var u := float(spot[0])
	var v := float(spot[1])
	return Vector3((u + v) * HALF_SQRT2, height, (v - u) * HALF_SQRT2)


## A world position in screen axes (u, v).
static func to_screen(position: Vector3) -> Vector2:
	return Vector2((position.x - position.z) * HALF_SQRT2, (position.x + position.z) * HALF_SQRT2)


## Moves each rock the layout names to its [u, v, yaw]. Rocks it does not name stay as authored.
static func apply_cover(room: Node3D, layout: Dictionary, scale := 1.0) -> void:
	for rock_name: String in layout:
		var spot: Array = layout[rock_name]
		var ground := to_world(spot)
		for path in ["Cover/" + rock_name, "CanyonArt/%s scan" % rock_name]:
			var rock := room.get_node_or_null(path) as Node3D
			if rock == null:
				push_error("Cover layout names a missing rock: " + path)
				continue
			rock.position = Vector3(ground.x * scale, rock.position.y, ground.z * scale)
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
