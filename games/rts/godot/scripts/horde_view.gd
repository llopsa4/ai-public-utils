extends Node3D
## Draw each sampled pose in one MultiMesh. Instances have no skeletons or animation players.

const POSES = preload("res://art/zombie_bench.glb")
const FRAMES := 10
const CAPACITY := 500
const WALK_SECONDS := 1.33333
const ATTACK_SECONDS := 1.8

var _batches: Array[MultiMesh] = []
var _visible := PackedInt32Array()


func _ready() -> void:
	var poses := POSES.instantiate()
	for clip in ["Walk", "Attack"]:
		for frame in FRAMES:
			var pose := poses.find_child("%s_%02d" % [clip, frame], true, false) as MeshInstance3D
			assert(pose != null and pose.mesh.get_surface_count() == 1)
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = true
			batch.mesh = pose.mesh
			batch.instance_count = CAPACITY
			batch.visible_instance_count = 0
			batch.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(68, 5, 68))
			var view := MultiMeshInstance3D.new()
			view.multimesh = batch
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(view)
			_batches.append(batch)
	poses.free()
	_visible.resize(_batches.size())


func draw_horde(positions: PackedVector2Array, previous: PackedVector2Array,
		facing: PackedVector2Array, attacking: PackedByteArray, alpha: float, seconds: float) -> void:
	_visible.fill(0)
	for i in positions.size():
		var attack := attacking[i] != 0
		var cycle := ATTACK_SECONDS if attack else WALK_SECONDS
		var phase := fposmod(seconds / cycle * (0.9 + float(i % 7) * 0.035) + i * 0.618034, 1.0)
		var pose := floori(phase * FRAMES) + (FRAMES if attack else 0)
		var batch := _batches[pose]
		var slot := _visible[pose]
		var point := previous[i].lerp(positions[i], alpha)
		var direction := facing[i]
		var size := 0.79 + float(i % 9) * 0.018
		var turn := Basis(Vector3.UP, atan2(direction.x, direction.y)).scaled(Vector3.ONE * size)
		batch.set_instance_transform(slot, Transform3D(turn, Vector3(point.x, 0.0, point.y)))
		var tint := 0.68 + float(i % 13) * 0.025
		batch.set_instance_color(slot, Color(tint, tint, tint, 1.0))
		_visible[pose] += 1
	for pose in _batches.size():
		_batches[pose].visible_instance_count = _visible[pose]
