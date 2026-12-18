class_name EnemyView
extends Node3D
## Presentation of one enemy: the approved P25 model (art/models/enemies/<kind>.glb, or its High
## version through ModelDetail), posed every frame from the enemy's state (Enemy.view_pose), with a rim light like the hero's and a tinted
## overlay for the telegraph (orange), a landed hit (white) and a block (blue). The view never moves
## the collision body; hurtboxes and timings stay in the enemy scripts.

const MODELS := "res://art/models/enemies"
## Enemy meshes and their rim lights share this render layer (the knight uses 1 << 1, the castle
## art without shrine light 1 << 2).
const RIM_LAYER := 1 << 3
const DEATH := &"death"
## A corpse holds its last frame this long, then sinks out of sight.
const CORPSE_HOLD := 0.6
const CORPSE_SINK := 0.5

var model: Node3D
var clip: StringName
## The file the model on show came from (Standard or High).
var model_path := ""

var _kind: String
var _scene: PackedScene
var _animation: AnimationPlayer
var _meshes: Array[MeshInstance3D] = []
var _overlay: StandardMaterial3D
var _overlay_on := false
var _time := 0.0


static func path_for(kind: String) -> String:
	return MODELS.path_join(kind + ".glb")


static func has_model(kind: String) -> bool:
	return ResourceLoader.exists(path_for(kind))


func _init(kind: String) -> void:
	name = "View"
	_kind = kind


func _ready() -> void:
	_load_model()
	_add_light(Vector3(0, 1.65, -1.15), Color(0.60, 0.76, 1.0), 2.0)
	_add_light(Vector3(0, 1.65, 1.15), Color(0.9, 0.92, 1.0), 0.85)
	_overlay = StandardMaterial3D.new()
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pose(&"idle", -1, 0.0, true)
	add_to_group(ModelDetail.GROUP)


func _load_model() -> void:
	model_path = ModelDetail.path(path_for(_kind))
	_scene = load(model_path) as PackedScene
	model = _scene.instantiate() as Node3D
	add_child(model)
	_animation = model.get_node("AnimationPlayer") as AnimationPlayer
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_meshes.assign(model.find_children("*", "MeshInstance3D", true, false))
	for mesh in _meshes:
		mesh.layers |= RIM_LAYER


## Swaps to the other model set, keeping the pose and tint (the game may be paused behind the menu).
func reload_model() -> void:
	if ModelDetail.path(path_for(_kind)) == model_path:
		return
	var old := model
	remove_child(old)
	old.queue_free()
	_load_model()
	model.basis = old.basis
	_animation.play(clip)
	_animation.advance(0.0)
	_animation.seek(_time, true)
	if _overlay_on:
		for mesh in _meshes:
			mesh.material_overlay = _overlay


func has_clip(name_: StringName) -> bool:
	return _animation != null and _animation.has_animation(name_)


## Shows `name_` facing `facing`. With `progress` in 0..1 the clip is held at that point (a state
## timer drives it); otherwise it advances by `step` seconds, looping or stopping at the end.
func pose(name_: StringName, facing: int, step: float, loop := false, progress := -1.0) -> void:
	if not has_clip(name_):
		name_ = &"idle"
	var side := -1 if facing < 0 else 1
	# The same three-quarter turn as the hero keeps faces and weapons readable in profile.
	model.basis = Basis.from_scale(Vector3(side, 1, 1)) * Basis(Vector3.UP, deg_to_rad(67.0))
	var length := _animation.get_animation(name_).length
	if clip != name_:
		clip = name_
		_time = 0.0
		_animation.play(name_)
		_animation.advance(0.0)
	elif progress < 0.0:
		_time += step
	if progress >= 0.0:
		_time = clampf(progress, 0.0, 1.0) * length
	_time = fposmod(_time, length) if loop else minf(_time, length)
	_animation.seek(_time, true)


## The current clip's point, 0..1.
func progress() -> float:
	var length := _animation.get_animation(clip).length
	return _time / length if length > 0.0 else 0.0


## A colour over the whole model; alpha 0 removes it.
func tint(color: Color) -> void:
	var on := color.a > 0.0
	if on:
		_overlay.albedo_color = color
	if on == _overlay_on:
		return
	_overlay_on = on
	for mesh in _meshes:
		mesh.material_overlay = _overlay if on else null


func tinted() -> Color:
	return _overlay.albedo_color if _overlay_on else Color(0, 0, 0, 0)


## Leaves a copy of the model beside the enemy that plays its death clip, holds, sinks and frees
## itself. The enemy itself is hidden at once (Enemy.set_down), so this is cosmetic only.
func leave_corpse() -> Node3D:
	var parent := get_parent().get_parent() if get_parent() != null else null
	if parent == null or not has_clip(DEATH):
		return null
	var corpse := _scene.instantiate() as Node3D
	corpse.name = "Corpse"
	parent.add_child(corpse)
	corpse.global_transform = model.global_transform
	for mesh: MeshInstance3D in corpse.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= RIM_LAYER
	var player := corpse.get_node("AnimationPlayer") as AnimationPlayer
	player.play(DEATH)
	var length := player.get_animation(DEATH).length
	var sink := corpse.create_tween()
	sink.tween_interval(length + CORPSE_HOLD)
	sink.tween_property(corpse, "position:y", corpse.position.y - 1.2, CORPSE_SINK)
	sink.tween_callback(corpse.queue_free)
	return corpse


func _add_light(at: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 4.0
	light.light_cull_mask = RIM_LAYER
	light.shadow_enabled = false
	add_child(light)
