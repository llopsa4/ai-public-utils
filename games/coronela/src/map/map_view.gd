extends Node3D
## Draws a battle map as grey boxes and fades the walls and roofs that hide units.
## Tall pieces keep a low stump, so a faded wall still shows where it stands.

const BattleMap := preload("res://src/map/battle_map.gd")
const WallFade := preload("res://src/map/wall_fade.gd")
const SHADER := preload("res://src/map/greybox.gdshader")
const STUMP := 0.45
const GROUND_BOTTOM := -2.0
const ROOF_THICKNESS := 0.25
const ROOF_COLOR := Color("8d6f60")
const FADE_SPEED := 5.0

var map: BattleMap

var _material: ShaderMaterial
var _fade: WallFade
var _hidden := {}
## The camera and unit positions _hidden was worked out for.
var _seen_from := Vector3.INF
var _seen_units: Array[Vector3] = []
var _walls: MultiMesh
var _roofs: MultiMesh
## Vector2i to instance number in _walls.
var _wall_index := {}
var _wall_fades: Array[float] = []
var _roof_fades: Array[float] = []


func show_map(new_map: BattleMap) -> void:
	map = new_map
	rebuild()


## Draws everything again; call after map.set_kind.
func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("tile_size", map.tile_size)
	_wall_index.clear()
	_fade = WallFade.new(map)
	_seen_from = Vector3.INF

	var ground: Array[Dictionary] = []
	var low: Array[Dictionary] = []
	var walls: Array[Dictionary] = []
	for y in map.size.y:
		for x in map.size.x:
			var tile := Vector2i(x, y)
			var kind: Dictionary = map.kinds[map.kind_at(tile)]
			var center := map.tile_to_world(tile)
			var floor_y := map.floor_height(tile)
			var top := map.top_height(tile)
			var ground_kind: Dictionary = kind if map.is_walkable(tile) else map.kinds.ground
			ground.append(_box(center, map.tile_size, GROUND_BOTTOM, floor_y, Color(ground_kind.color)))
			if top <= floor_y:
				continue
			var color := Color(kind.color)
			var width: float = map.tile_size * (1.0 - float(kind.get("inset", 0.0)))
			if kind.get("pieces", false):
				low.append_array(_rubble(tile, center, top, color))
			elif not _fade.is_tall(tile):
				low.append(_box(center, width, floor_y, top, color))
			else:
				low.append(_box(center, width, floor_y, floor_y + STUMP, color))
				_wall_index[tile] = walls.size()
				walls.append(_box(center, width, floor_y + STUMP, top, color))

	var roofs: Array[Dictionary] = []
	for roof in map.roofs:
		var middle := (Vector2(roof.position) + Vector2(roof.size) * 0.5) * map.tile_size
		var extent := Vector2(roof.size) * map.tile_size
		roofs.append({
			"at": Transform3D(Basis.from_scale(Vector3(extent.x, ROOF_THICKNESS, extent.y)),
					Vector3(middle.x, map.roof_height() + ROOF_THICKNESS * 0.5, middle.y)),
			"color": ROOF_COLOR,
		})

	_add_boxes(ground, true, false)
	_add_boxes(low, false, false)
	_walls = _add_boxes(walls, false, true)
	_roofs = _add_boxes(roofs, false, true)
	_wall_fades.resize(walls.size())
	_wall_fades.fill(0.0)
	_roof_fades.resize(roofs.size())
	_roof_fades.fill(0.0)


## Moves every wall and roof towards faded or solid, for units with feet at `units`.
func update_fade(camera: Vector3, units: Array[Vector3], delta: float) -> void:
	if camera != _seen_from or units != _seen_units:
		_seen_from = camera
		_seen_units = units.duplicate()
		_hidden = _fade.hidden_by(camera, units)
	for tile: Vector2i in _wall_index:
		_fade_towards(_walls, _wall_fades, _wall_index[tile],
				1.0 if _hidden.tiles.has(tile) else 0.0, delta)
	for i in _roof_fades.size():
		_fade_towards(_roofs, _roof_fades, i, 1.0 if _hidden.roofs.has(i) else 0.0, delta)


func wall_fade(tile: Vector2i) -> float:
	return _wall_fades[_wall_index[tile]]


func roof_fade(roof: int) -> float:
	return _roof_fades[roof]


func _fade_towards(mesh: MultiMesh, fades: Array[float], i: int, goal: float, delta: float) -> void:
	if fades[i] == goal:
		return
	fades[i] = move_toward(fades[i], goal, FADE_SPEED * delta)
	mesh.set_instance_custom_data(i, Color(fades[i], 0.0, 0.0, 0.0))


func _box(center: Vector3, width: float, bottom: float, top: float, color: Color) -> Dictionary:
	return {
		"at": Transform3D(Basis.from_scale(Vector3(width, top - bottom, width)),
				Vector3(center.x, (bottom + top) * 0.5, center.z)),
		"color": color,
	}


## A few turned blocks; the same tile always gets the same heap.
func _rubble(tile: Vector2i, center: Vector3, top: float, color: Color) -> Array[Dictionary]:
	var random := RandomNumberGenerator.new()
	random.seed = hash(tile)
	var boxes: Array[Dictionary] = []
	for i in 5:
		var first := i == 0
		var across := map.tile_size * random.randf_range(0.35, 0.6)
		var height := top if first else top * random.randf_range(0.4, 0.8)
		var reach := 0.0 if first else map.tile_size * 0.24
		var turned := Basis(Vector3.UP, random.randf() * TAU) \
				* Basis.from_scale(Vector3(across, height, across * random.randf_range(0.6, 1.0)))
		var offset := Vector3(random.randf_range(-reach, reach), height * 0.5,
				random.randf_range(-reach, reach))
		boxes.append({"at": Transform3D(turned, center + offset),
				"color": color.darkened(random.randf_range(0.0, 0.2))})
	return boxes


## With `fades`, a second copy casts the shadows, so a faded wall keeps its whole shadow.
func _add_boxes(boxes: Array[Dictionary], grid: bool, fades: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = BoxMesh.new()
	multi.instance_count = boxes.size()
	for i in boxes.size():
		multi.set_instance_transform(i, boxes[i].at)
		# Instance colours reach the shader as they are, so convert them for lighting here.
		multi.set_instance_color(i, Color(boxes[i].color).srgb_to_linear())
		multi.set_instance_custom_data(i, Color(0.0, 1.0 if grid else 0.0, 0.0, 0.0))
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = multi
	drawn.material_override = _material
	add_child(drawn)
	if fades:
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shadow := MultiMeshInstance3D.new()
		shadow.multimesh = multi
		shadow.material_override = StandardMaterial3D.new()
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(shadow)
	return multi
