class_name FrontArt
extends Node3D
## P9 visuals follow the existing campaign state without changing the map's gameplay geometry.

const WALL := preload("res://art/models/curtain_wall.glb")
const BASTION := preload("res://art/models/bastion.glb")
const GUN := preload("res://art/models/bronze_gun.glb")
const POSES := preload("res://art/models/infantry_poses.glb")
const SOLDIERS := {
	"coronela": preload("res://art/models/coronela.glb"),
	"regular": preload("res://art/models/regular.glb"),
	"besieger": preload("res://art/models/besieger.glb"),
}
const COLORS := {
	"coronela": Color("#903d46"), "regular": Color("#3d6588"),
	"besieger": Color("#ddceae"), "artillery": Color("#ad8d49"),
}
const MODULE_LENGTH := 30.0
const NEAR_ZOOM := 120.0
const REFRESH_SECONDS := 0.125
const TARGET_3D_HEIGHT := 810.0

var campaign: Campaign
var _front: Dictionary
var _posts: Dictionary = {}
var _intact: Dictionary = {}
var _breached: Dictionary = {}
var _batches: Dictionary = {}
var _markers: Dictionary = {}
var _actors: Dictionary = {}
var _signature: Array = []
var _elapsed := 0.0
@onready var _sun := get_node_or_null("../Sun") as DirectionalLight3D


func setup(map: FrontMap, current_campaign: Campaign) -> void:
	campaign = current_campaign
	_front = map.data
	map.get_node("Rampart").hide()
	map.get_node("Parapet").hide()
	_build_works()
	_build_units()
	get_viewport().size_changed.connect(_resize_3d)
	_resize_3d()
	refresh()


func _resize_3d() -> void:
	var viewport := get_viewport()
	# Keep the HUD at native resolution while limiting the cost of the 3D pass.
	var height := maxf(1.0, float(get_window().size.y))
	viewport.scaling_3d_scale = minf(1.0, TARGET_3D_HEIGHT / height)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= REFRESH_SECONDS:
		_elapsed = 0.0
		refresh()


func _build_works() -> void:
	var sample := WALL.instantiate()
	var curtain: Mesh = sample.get_node("Curtain_30m").mesh
	sample.free()
	var stone: Material = curtain.surface_get_material(0)
	sample = BASTION.instantiate()
	var standing := sample.get_node("Standing").mesh as Mesh
	var breach := sample.get_node("Breached").mesh as Mesh
	sample.free()
	for mesh: Mesh in [standing, breach]:
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat.resource_name == stone.resource_name:
				mesh.surface_set_material(i, stone)

	var half_span: float = float(_front.bastion_shape.gorge_half) + float(_front.wall.rampart_depth)
	var sites: Array = _front.bastions.duplicate()
	sites.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.x) < float(b.x))
	var last: float = _front.trace_ends[0]
	var previous := ""
	for site: Dictionary in sites:
		var id: String = site.id
		var x: float = site.x
		var band := "curtain" if previous == "santa_clara" and id == "portal_nou" else ""
		_curtain_span(curtain, last, x - half_span, band)
		_intact[id] = _mesh_at(standing, Vector3(x, 0, 0))
		_breached[id] = _mesh_at(breach, Vector3(x, 0, 0))
		_posts[id] = Vector3(x, _front.wall.height, float(_front.bastion_shape.salient) * 0.43)
		last = x + half_span
		previous = id
	_curtain_span(curtain, last, float(_front.trace_ends[1]), "")
	_posts["curtain"] = Vector3(float(campaign.army.cfg.sector_x.curtain), _front.wall.height, -7.0)
	_posts["reserve"] = Vector3(0, 0.02, -62)


func _curtain_span(mesh: Mesh, start: float, end: float, work: String) -> void:
	if end <= start:
		return
	var count := maxi(1, roundi((end - start) / MODULE_LENGTH))
	var length := (end - start) / count
	var transforms: Array[Transform3D] = []
	var gap: Array[Transform3D] = []
	for i in count:
		var at := Vector3(start + (float(i) + 0.5) * length, 0, 0)
		var tile := Transform3D(Basis.from_scale(Vector3(length / MODULE_LENGTH, 1, 1)), at)
		if work != "" and absi(i * 2 - count + 1) <= 1:
			gap.append(tile)
		else:
			transforms.append(tile)
	var strips := _batch(mesh)
	_fill(strips, transforms)
	if work == "":
		return
	var intact := _batch(mesh)
	_fill(intact, gap)
	_intact[work] = intact
	var rubble: Array[Transform3D] = []
	for tile in gap:
		var low := tile.scaled_local(Vector3(1.0, 0.21, 1.0))
		rubble.append(low)
	var remains := _batch(mesh)
	_fill(remains, rubble)
	_breached[work] = remains


func _build_units() -> void:
	var poses := POSES.instantiate()
	var sample := GUN.instantiate()
	for type: String in SOLDIERS:
		_batches[type] = _batch(poses.get_node(type).mesh, false)
	_batches["artillery"] = _batch(sample.get_node("BronzeGun").mesh, false)
	poses.free()
	sample.free()
	for type: String in COLORS:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(1.0, 0.04, 0.65)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = COLORS[type]
		mesh.material = mat
		_markers[type] = _batch(mesh, false)


func refresh() -> void:
	var breaches: PackedStringArray = []
	for id: String in _intact:
		var failed := campaign.forts.is_breached(id)
		_intact[id].visible = not failed
		_breached[id].visible = failed
		if failed:
			breaches.append(id)

	var camera := get_viewport().get_camera_3d()
	var zoom := camera.size if camera != null else NEAR_ZOOM
	var near := zoom <= NEAR_ZOOM
	if _sun != null:
		_sun.shadow_enabled = near
	var marker_size := 0.025 * snappedf(zoom, 20.0)
	var army := campaign.army
	var battle: Battle = army.battle if army.in_battle() else null
	var turn := battle.turn if battle != null else -1
	# Snapshot the fields the visuals use. A new game or load uses the same path.
	var groups: Array[Array] = []
	for id: String in army.ids():
		var sq: Dictionary = army.squads[id]
		var type: String = sq.type
		if float(sq.men) <= 0.0 or sq.sortie != "" or not _batches.has(type):
			continue
		var post: String = sq.post if int(sq.arrive) <= turn or int(sq.arrive) == 0 else "reserve"
		groups.append([id, type, post, 0])
	if battle != null and battle.is_fighting():
		var targets := battle.sectors.keys()
		targets.sort()
		for id: String in targets:
			var column: Dictionary = battle.sectors[id]
			if not bool(column.broken) and float(column.men) > 0.0:
				groups.append([id, "besieger", id, int(column.approach)])
	var signature := [near, marker_size if not near else 0.0, turn, groups, breaches]
	if signature == _signature:
		return
	_signature = signature
	_show_groups(groups, marker_size, near, turn)


func _show_groups(groups: Array[Array], marker_size: float, near: bool, turn: int) -> void:
	var transforms := {}
	var markers := {}
	var counts := {}
	var active := {}
	var animated_posts := {}
	for type: String in _batches:
		transforms[type] = [] as Array[Transform3D]
		markers[type] = [] as Array[Transform3D]
	var attacked := {}
	for group: Array in groups:
		if group[1] == "besieger":
			attacked[group[2]] = true
	for group: Array in groups:
		var id: String = group[0]
		var type: String = group[1]
		var post: String = group[2]
		var approach: int = group[3]
		var anchor: Vector3 = _posts[post]
		var facing := Basis.IDENTITY
		if type == "besieger":
			anchor.y = 0.05
			anchor.z = (0.0 if post == "curtain" else float(_front.bastion_shape.salient)) + 9.0 + approach * 11.0
			facing = Basis(Vector3.UP, PI)
		else:
			if post == "curtain" and campaign.forts.is_breached(post):
				anchor.y *= 0.21
			var i: int = counts.get(post, 0)
			var columns := 7 if post == "reserve" else 3
			anchor.x += (float(i % columns) - float(columns - 1) / 2.0) * 5.2
			@warning_ignore("integer_division")
			anchor.z -= float(i / columns) * 4.1
			counts[post] = i + 1
		if not near:
			var marker_basis := Basis.from_scale(Vector3(marker_size, 1.0, marker_size))
			markers[type].append(Transform3D(marker_basis, anchor + Vector3.UP * 0.12))
			continue
		var formation := 1 if type == "artillery" else (6 if type == "besieger" else 3)
		var is_fighting := attacked.has(post) and turn >= 0 and type != "artillery"
		var animate := is_fighting and (type == "besieger" or not animated_posts.has(post))
		for i in formation:
			@warning_ignore("integer_division")
			var offset := facing * Vector3((float(i % 3) - 1.0) * 1.25, 0, -float(i / 3) * 1.35)
			var pose := Transform3D(facing, anchor + offset)
			if animate and i == 1:
				active[id] = true
				if type != "besieger":
					animated_posts[post] = true
				var clip := &"walk" if type == "besieger" and approach > 0 else &"fire"
				_animate(id, type, pose, clip, turn)
			else:
				transforms[type].append(pose)
	for id: String in _actors.keys():
		if not active.has(id):
			_actors[id].node.queue_free()
			_actors.erase(id)
	for type: String in _batches:
		_fill(_batches[type], transforms[type])
		_fill(_markers[type], markers[type])


func _animate(id: String, type: String, pose: Transform3D, clip: StringName, turn: int) -> void:
	if not _actors.has(id):
		var figure := (SOLDIERS[type] as PackedScene).instantiate() as Node3D
		add_child(figure)
		(figure.find_child(type.capitalize(), true, false) as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_actors[id] = {"node": figure, "clip": &"", "turn": -1}
	var actor: Dictionary = _actors[id]
	var figure: Node3D = actor.node
	figure.transform = pose
	var player := figure.get_node("AnimationPlayer") as AnimationPlayer
	if actor.clip != clip or (clip == &"fire" and actor.turn != turn):
		player.play(clip)
		player.seek(0.0, true)
		actor.clip = clip
		actor.turn = turn
	if clip == &"walk":
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR


func _mesh_at(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	return node


func _batch(mesh: Mesh, shadows: bool = true) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _fill(batch: MultiMeshInstance3D, transforms: Array[Transform3D]) -> void:
	batch.multimesh.instance_count = transforms.size()
	for i in transforms.size():
		batch.multimesh.set_instance_transform(i, transforms[i])
