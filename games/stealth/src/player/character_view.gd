extends Node3D
## Shows a Quaternius character GLB (S4) and plays its clips. Clip names and speeds live in
## data/characters.json. The model faces +Z, so it is turned to face the body's -Z forward.

const CONFIG_PATH := "res://data/characters.json"

@export var model: PackedScene

var config: Dictionary = {}
var current_clip: StringName = &""
var animation_player: AnimationPlayer

var _model_root: Node3D


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if data is not Dictionary:
		push_error("Cannot read character settings from " + CONFIG_PATH)
		return
	config = data
	_model_root = model.instantiate()
	_model_root.rotation.y = PI
	var size := float(config["scale"])
	_model_root.scale = Vector3(size, size, size)
	add_child(_model_root)
	animation_player = _model_root.find_children("*", "AnimationPlayer", true, false)[0]
	for clip: String in config["loops"]:
		if animation_player.has_animation(clip):
			animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_restyle(_model_root)


## Plays clip with a short blend; repeated calls with the same clip only change the speed.
func play(clip: StringName, speed_scale: float = 1.0) -> void:
	if animation_player == null:
		return
	if clip != current_clip:
		current_clip = clip
		animation_player.play(clip, float(config["blend_seconds"]))
	animation_player.speed_scale = speed_scale


## The playback rate that keeps the feet planted at ground_speed (metres per second).
func speed_scale_for(clip: StringName, ground_speed: float) -> float:
	var natural: Dictionary = config["natural_speed"]
	if not natural.has(String(clip)):
		return 1.0
	var limits: Array = config["speed_scale_limits"]
	var rate := ground_speed / (float(natural[String(clip)]) * float(config["scale"]))
	return clampf(rate, float(limits[0]), float(limits[1]))


## Nearest filtering and matte surfaces; the thin gear and hat are drawn from both sides.
func _restyle(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var thin := mesh_instance.name.ends_with("_gear") or mesh_instance.name.ends_with("_hat")
		for surface in mesh_instance.mesh.get_surface_count():
			var source := mesh_instance.mesh.surface_get_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			material.vertex_color_use_as_albedo = false
			if thin:
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.roughness = 1.0
			material.metallic = 0.0
			material.metallic_specular = 0.0
			mesh_instance.set_surface_override_material(surface, material)
	for child in node.get_children():
		_restyle(child)
