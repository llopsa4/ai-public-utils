extends Node3D

const ASSET_PATH := "res://art/models/"
const Sim = preload("res://src/house_sim.gd")
const FigureMotion = preload("res://src/figure_motion.gd")
const ACTOR_ASSETS := {"fighter": "cass", "scout": "eli", "zombie": "zombie"}
const USE_QUATERNIUS_CASS := true
const USE_QUATERNIUS_ELI := true
const USE_QUATERNIUS_ZOMBIE := true
const QUATERNIUS_ENABLED := {
	"cass": USE_QUATERNIUS_CASS, "eli": USE_QUATERNIUS_ELI, "zombie": USE_QUATERNIUS_ZOMBIE,
}
const CROWD_SIZE := 60
const CROWD_POSES := 12

var sim: Sim
var models: Dictionary = {}
var actors: Dictionary = {}
var crates: Dictionary = {}
var roof: Node3D
var camera := Camera3D.new()
var camera_focus := Vector2(32, 38)
var zoom_steps := [24.0, 16.0, 12.0, 8.0]
var zoom_index := 1
var _walls: Array[MultiMeshInstance3D] = []
var _forest_groups: Array[Dictionary] = []
var _furniture: Array[Node3D] = []
var _overlays := ImmediateMesh.new()
var _overlay_material := StandardMaterial3D.new()
var _crowd_batches: Array[MultiMesh] = []
var _crowd_shadows: MultiMesh
var _contact_material := ShaderMaterial.new()
var _contact_mesh := PlaneMesh.new()


func _init(state: Sim) -> void:
	sim = state


func _ready() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#cadae0")
	environment.environment.ambient_light_energy = 0.76
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-37, -37, 0)
	sun.light_energy = 0.90
	sun.light_color = Color("#ffe4c1")
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.78
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 39.0
	add_child(sun)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	add_child(camera)
	update_camera()
	_ground()
	_set_dressing()
	_contact_material.shader = preload("res://src/contact_shadow.gdshader")
	_contact_mesh.size = Vector2(0.95, 0.76)
	for id: String in sim.actors:
		var actor: Dictionary = sim.actors[id]
		actors[id] = _figure(str(ACTOR_ASSETS[actor.kind]), actor.p)
	for id: String in sim.crates:
		var item: Dictionary = sim.crates[id]
		crates[id] = _asset("crate", world_point(item.p))
	var marker := MeshInstance3D.new()
	marker.mesh = _overlays
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay_material.vertex_color_use_as_albedo = true
	_overlay_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker.material_override = _overlay_material
	add_child(marker)


static func world_point(grid: Vector2, height := 0.0) -> Vector3:
	return Vector3(grid.x, height, grid.y)


func update_camera() -> void:
	camera_focus = camera_focus.clamp(Vector2(22, 25), Vector2(44, 46))
	var target := world_point(camera_focus)
	camera.position = target + Vector3(14, 18, 19)
	camera.look_at(target)
	camera.size = zoom_steps[zoom_index]


func point_at(screen_point: Vector2) -> Vector2:
	var origin := camera.project_ray_origin(screen_point)
	var ray := camera.project_ray_normal(screen_point)
	var hit := origin + ray * (-origin.y / ray.y)
	return Vector2(hit.x, hit.z)


func _model(name: String) -> PackedScene:
	if not models.has(name):
		models[name] = load(ASSET_PATH + name + ".glb")
	return models[name]


func _asset(name: String, at: Vector3) -> Node3D:
	var model := _model(name).instantiate() as Node3D
	add_child(model)
	model.position = at
	return model


func _ground() -> void:
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(14, 57):
		for x in range(9, 57):
			var point := Vector2(x, y)
			var corners := [
				point + Vector2(-.5, -.5), point + Vector2(.5, -.5),
				point + Vector2(.5, .5), point + Vector2(-.5, .5),
			]
			var weights: PackedFloat32Array = []
			for corner: Vector2 in corners:
				weights.append(_trail_corner(corner))
			var center_weight := 1.0 if sim.tile(Vector2i(point)) == "," else 0.0
			for edge in range(4):
				var next := (edge + 1) % 4
				_ground_vertex(ground, point, center_weight)
				_ground_vertex(ground, corners[edge], weights[edge])
				_ground_vertex(ground, corners[next], weights[next])
	var plane := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/forest_floor.gdshader")
	material.set_shader_parameter("litter", preload("res://art/materials/forest_floor_diff_1k.jpg"))
	plane.mesh = ground.commit()
	plane.material_override = material
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)


func _trail_corner(corner: Vector2) -> float:
	var weight := 0.0
	for offset: Vector2 in [Vector2(-.5, -.5), Vector2(.5, -.5), Vector2(-.5, .5), Vector2(.5, .5)]:
		if sim.tile(Vector2i(corner + offset)) == ",":
			weight += .23
	return weight


func _ground_vertex(ground: SurfaceTool, point: Vector2, trail: float) -> void:
	ground.set_normal(Vector3.UP)
	ground.set_uv(Vector2(trail, 0))
	ground.add_vertex(world_point(point, -.025))


func _set_dressing() -> void:
	var placements := {"wall": [], "door": [], "shutter": [], "pine": [], "pine_young": [], "bush": [], "cover": [], "debris": []}
	var outskirts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	for y in range(18, 53):
		for x in range(14, 52):
			var cell := Vector2i(x, y)
			var point := Vector2(cell)
			if not Sim.AREA.has_point(cell):
				if rng.randf() < 0.21:
					var offset := Vector2(sin(x * 13.0 + y) * .29, cos(y * 17.0 + x) * .31)
					outskirts.append(_forest_transform(point + offset, rng))
				continue
			var symbol := sim.tile(cell)
			match symbol:
				"#", "D":
					var horizontal: bool = sim.tile(cell + Vector2i.LEFT) in "#D" or sim.tile(cell + Vector2i.RIGHT) in "#D"
					var turn := 0.0 if horizontal else PI / 2.0
					placements.wall.append(Transform3D(Basis(Vector3.UP, turn), world_point(point)))
				"T":
					var species := "pine_young" if (x + y * 3) % 5 < 2 else "pine"
					placements[species].append(_forest_transform(point, rng))
				"b":
					placements.bush.append(_forest_transform(point, rng))
				_:
					if symbol in Sim.COVER:
						placements.cover.append(_forest_transform(point, rng))
					elif symbol == "." and not sim.inside(point) and (x * 19 + y * 31) % 17 < 3:
						placements.debris.append(_forest_transform(point, rng))
	for opening: Vector2 in [Vector2(28, 35), Vector2(35, 25)]:
		placements.door.append(Transform3D(Basis.IDENTITY, world_point(opening)))
	placements.shutter.append(Transform3D(Basis(Vector3.UP, PI), world_point(Vector2(33, 35))))
	placements.shutter.append(Transform3D(Basis(Vector3.UP, -PI / 2.0), world_point(Vector2(38, 29))))
	for name: String in placements:
		if not placements[name].is_empty():
			var group := _batch(name, placements[name])
			if name in ["wall", "door", "shutter"]:
				_walls.append(group)
			if name.begins_with("pine"):
				_register_forest_group(group, placements[name])
			if name in ["debris", "bush", "cover"]:
				group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var distant_pines := _batch("pine_distant", outskirts)
	distant_pines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_register_forest_group(distant_pines, outskirts)
	for piece: Dictionary in sim.spec.furniture:
		var prop := _asset(piece.key, world_point(Vector2(piece.x, piece.y)))
		prop.hide()
		_furniture.append(prop)
	var center := Vector2(sim.house.position) + (Vector2(sim.house.size) - Vector2.ONE) / 2
	_make_floor(center)
	roof = _asset("roof", world_point(center))


func _make_floor(center: Vector2) -> void:
	var boards := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(sim.house.size)
	var material := StandardMaterial3D.new()
	material.albedo_texture = preload("res://art/materials/wooden_planks_diff_1k.jpg")
	material.normal_enabled = true
	material.normal_texture = preload("res://art/materials/wooden_planks_nor_gl_1k.jpg")
	material.normal_scale = 0.55
	material.roughness = 0.91
	material.uv1_scale = Vector3(surface.size.x / 3.8, surface.size.y / 3.8, 1.0)
	boards.mesh = surface
	boards.material_override = material
	boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boards.position = world_point(center, .015)
	add_child(boards)


func _register_forest_group(batch: MultiMeshInstance3D, transforms: Array) -> void:
	var heights := PackedFloat32Array()
	heights.resize(transforms.size())
	heights.fill(1.0)
	_forest_groups.append({"mesh": batch.multimesh, "transforms": transforms, "heights": heights})


func _forest_transform(point: Vector2, rng: RandomNumberGenerator) -> Transform3D:
	var scale_factor := rng.randf_range(0.76, 1.12)
	return Transform3D(
		Basis(Vector3.UP, rng.randf_range(-PI, PI)).scaled(Vector3.ONE * scale_factor),
		world_point(point)
	)


func _batch(name: String, transforms: Array) -> MultiMeshInstance3D:
	var model := _model(name).instantiate()
	var mesh_node := model as MeshInstance3D
	if mesh_node == null:
		mesh_node = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh_node.mesh
	multi.instance_count = transforms.size()
	for index in transforms.size():
		multi.set_instance_transform(index, transforms[index])
	model.free()
	var result := MultiMeshInstance3D.new()
	result.multimesh = multi
	add_child(result)
	return result


func _figure(asset: String, at: Vector2) -> Dictionary:
	var root := _asset(asset, world_point(at))
	var player := root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var skeleton := root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var motion := FigureMotion.new(player, at, asset, QUATERNIUS_ENABLED.get(asset, false))
	var parts := {"root": root, "skeleton": skeleton, "motion": motion}
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow := MeshInstance3D.new()
	shadow.mesh = _contact_mesh
	shadow.material_override = _contact_material
	shadow.position.y = 0.045
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)
	parts.shadow = shadow
	return parts


func add_crowd() -> void:
	var model := _model("zombie_crowd").instantiate()
	var pieces := model.find_children("*", "MeshInstance3D", true, false)
	pieces.sort_custom(func(a: Node, b: Node) -> bool: return String(a.name) < String(b.name))
	for piece: MeshInstance3D in pieces:
		_crowd_batches.append(_crowd_batch(piece.mesh))
	model.free()
	_crowd_shadows = _crowd_batch(_contact_mesh, _contact_material)


func _crowd_batch(mesh: Mesh, material: Material = null) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = CROWD_SIZE
	batch.visible_instance_count = 0
	batch.custom_aabb = AABB(Vector3(20, -1, 24), Vector3(26, 6, 23))
	var world_batch := MultiMeshInstance3D.new()
	world_batch.multimesh = batch
	world_batch.lod_bias = 0.35
	world_batch.material_override = material
	world_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(world_batch)
	return batch


func _draw_crowd(time: float) -> void:
	var counts := PackedInt32Array()
	counts.resize(CROWD_POSES)
	for index in range(CROWD_SIZE):
		var phase := index * 0.41 + time
		var point := Vector2(24.0 + (index % 12) * 1.35, 36.0 + floorf(index / 12.0) * 1.6)
		point += Vector2(sin(phase) * 0.52, cos(phase) * 0.51)
		var pose := floori(phase * 7.0 / TAU * CROWD_POSES) % CROWD_POSES
		var facing := Basis(Vector3.UP, phase)
		_crowd_batches[pose].set_instance_transform(counts[pose], Transform3D(facing, world_point(point)))
		_crowd_shadows.set_instance_transform(index, Transform3D(facing, world_point(point, 0.045)))
		counts[pose] += 1
	for pose in range(CROWD_POSES):
		_crowd_batches[pose].visible_instance_count = counts[pose]
	_crowd_shadows.visible_instance_count = CROWD_SIZE


func draw_state(alpha: float, dt: float, selection: Array[String], camera_clock: float, visual_dt: float) -> void:
	_clear_foreground(dt)
	var wall_y := lerpf(_walls[0].scale.y, 0.46 if sim.roof_open else 1.0, minf(dt * 9.0, 1.0))
	for wall_group in _walls:
		wall_group.scale.y = wall_y
	if roof.visible and sim.roof_open:
		for prop in _furniture:
			prop.show()
		roof.scale.y = lerpf(roof.scale.y, 0.02, minf(dt * 15.0, 1.0))
		if roof.scale.y < 0.08:
			roof.hide()
	for id: String in actors:
		var actor: Dictionary = sim.actors[id]
		var parts: Dictionary = actors[id]
		var root: Node3D = parts.root
		root.visible = actor.side == "survivor" or sim.visible_in_world(actor.p)
		parts.shadow.visible = actor.hp > 0
		var position: Vector2 = actor.prev.lerp(actor.p, alpha)
		root.position = world_point(position)
		var heading := atan2(actor.facing.x, actor.facing.y)
		var turn := 0.0
		if sim.tick <= 1:
			root.rotation.y = heading
		elif actor.hp > 0:
			turn = angle_difference(root.rotation.y, heading)
			var turn_rate := 7.5 if actor.side == "zombie" else 12.0
			if actor.stance in ["crouch", "crawl"]:
				turn_rate = 9.0
			root.rotation.y = rotate_toward(root.rotation.y, heading, visual_dt * turn_rate)
		parts.motion.pose(actor, position, sim.tick, alpha, visual_dt, turn)
	for id: String in crates:
		var model: Node3D = crates[id]
		var crate: Dictionary = sim.crates[id]
		model.visible = sim.visible_in_world(crate.p)
		var lid := model.find_child("Lid", true, false) as Node3D
		lid.rotation.x = lerpf(lid.rotation.x, -1.30 if crate.open else 0.0, minf(dt * 11.0, 1.0))
	if not _crowd_batches.is_empty():
		_draw_crowd(camera_clock)
	_draw_overlays(selection, alpha)


func _clear_foreground(dt: float) -> void:
	for group in _forest_groups:
		var heights: PackedFloat32Array = group.heights
		for index in group.transforms.size():
			var original: Transform3D = group.transforms[index]
			var at := Vector2(original.origin.x, original.origin.z)
			var desired := _foliage_height(at)
			var height := heights[index]
			if absf(height - desired) < 0.004:
				continue
			height = move_toward(height, desired, dt * 3.8)
			heights[index] = height
			var scaled := original
			scaled.basis = original.basis.scaled(Vector3(1, height, 1))
			group.mesh.set_instance_transform(index, scaled)
		group.heights = heights


func _foliage_height(at: Vector2) -> float:
	const CAMERA_FORWARD := Vector2(0.59, 0.81)
	for survivor in sim.survivors:
		var offset: Vector2 = at - survivor.p
		var forward := offset.dot(CAMERA_FORWARD)
		if forward > 0.0 and forward < 4.6 and absf(offset.cross(CAMERA_FORWARD)) < 1.17:
			return 0.24
	return 1.0


func _draw_overlays(selection: Array[String], alpha: float) -> void:
	_overlays.clear_surfaces()
	_overlays.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := 0
	for id in selection:
		var actor: Dictionary = sim.actors[id]
		if actor.hp > 0:
			var at: Vector2 = actor.prev.lerp(actor.p, alpha)
			_ring(at, 0.54, 0.07, Color("#f1d885"))
			triangles += 1
	for zombie in sim.zombies:
		if zombie.hp > 0 and sim.visible_in_world(zombie.p):
			var at: Vector2 = zombie.prev.lerp(zombie.p, alpha)
			var tint := Color(0.91, 0.49, 0.22, 0.26)
			if zombie.mode == "chase":
				tint = Color(0.99, 0.25, 0.17, 0.42)
			var first := _cone_point(zombie, at, -0.5)
			var edge := Color(tint.r, tint.g, tint.b, 0.65)
			_stroke(at, first, 0.024, edge)
			for index in range(1, 21):
				var next := _cone_point(zombie, at, index / 20.0 - 0.5)
				_triangle(at, first, next, tint)
				_stroke(first, next, 0.024, edge)
				first = next
			_stroke(at, first, 0.024, edge)
			triangles += 1
	for sound in sim.rings:
		var progress := clampf((sim.tick - int(sound.tick) + alpha) * Sim.STEP, 0.0, 1.0)
		if progress > 0.01 and progress < 1.0:
			_ring(sound.at, maxf(0.22, float(sound.radius) * progress), 0.045,
				Color(0.77, 0.86, 0.66, (1.0 - progress) * 0.7))
			triangles += 1
	if triangles == 0:
		# ImmediateMesh requires at least one vertex when ending a surface.
		_triangle(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color.TRANSPARENT)
	_overlays.surface_end()


func _cone_point(zombie: Dictionary, origin: Vector2, edge: float) -> Vector2:
	var facing: Vector2 = zombie.facing
	var sight: Dictionary = sim.tuning.sight
	var direction := facing.rotated(edge * deg_to_rad(sight.angle))
	var last_cell := Vector2i(origin.round())
	for step in range(1, ceili(float(sight.radius) * 8.0) + 1):
		var cell := Vector2i((origin + direction * (step / 8.0)).round())
		if cell == last_cell:
			continue
		last_cell = cell
		if sim.tile(cell) in "#DT":
			return origin + direction * ((step - 1) / 8.0)
	return origin + direction * float(sight.radius)


func _ring(center: Vector2, radius: float, width: float, tint: Color) -> void:
	for index in range(24):
		var d0 := Vector2.from_angle(index * TAU / 24)
		var d1 := Vector2.from_angle((index + 1) * TAU / 24)
		var a := center + d0 * radius
		var b := center + d1 * radius
		var c := center + d0 * (radius - width)
		var d := center + d1 * (radius - width)
		_triangle(a, b, c, tint)
		_triangle(b, d, c, tint)


func _triangle(a: Vector2, b: Vector2, c: Vector2, tint: Color) -> void:
	for point in [a, b, c]:
		_overlays.surface_set_color(tint)
		_overlays.surface_add_vertex(world_point(point, 0.052))


func _stroke(a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	var offset := (b - a).orthogonal().normalized() * width
	_triangle(a, b, b + offset, tint)
	_triangle(a, b + offset, a + offset, tint)
