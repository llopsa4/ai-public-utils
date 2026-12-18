extends SceneTree
## Validate imported clips and pose each candidate at gameplay scale in the Gatehouse.

const SLICE := preload("res://src/level/outskirts.tscn")
const OUTPUT := "res://out/p25-enemies"
const MODELS := "res://art/models/enemies"
const LINEUP := [
	["hollow_soldier", Vector3(110.5, 0, 0)],
	["carrion_bat", Vector3(113.5, 2.4, 0)],
	["shield_sentinel", Vector3(116.5, 0, 0)],
	["gate_warden", Vector3(120, 0, 0)],
]
const COMMON := [&"idle", &"move", &"telegraph", &"attack", &"hurt", &"death"]
const WARDEN := [&"telegraph_lunge", &"lunge", &"telegraph_slam", &"slam"]
const RIM_LAYER := 1 << 3


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	var demo := SLICE.instantiate()
	paused = true
	root.add_child(demo)
	var level := demo.get_node("Level") as Outskirts
	for enemy: Enemy in level.enemies:
		enemy.hide()
	for overlay: Node in demo.find_children("*", "CanvasLayer", true, false):
		overlay.hide()
	var hero := demo.get_node("Hero") as Player
	hero.position = Vector3(107.9, 0.9, 0)
	var camera := demo.get_node("SideCamera") as SideCamera
	camera.position.x = 114.6
	camera.position.y = 3.2
	camera.make_current()

	var players: Array[AnimationPlayer] = []
	for row: Array in LINEUP:
		var id: String = row[0]
		var scene := load(MODELS.path_join(id + ".glb")) as PackedScene
		if scene == null:
			_finish(demo, "Could not load " + id)
			return
		var placement := Node3D.new()
		demo.add_child(placement)
		placement.position = row[1]
		var model := scene.instantiate() as Node3D
		placement.add_child(model)
		model.basis = Basis.from_scale(Vector3(-1, 1, 1)) * Basis(Vector3.UP, deg_to_rad(67.0))
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = RIM_LAYER
		_add_light(placement, Vector3(0, 1.65, -1.15), Color(0.60, 0.76, 1), 2.0)
		_add_light(placement, Vector3(0, 1.65, 1.15), Color(0.9, 0.92, 1), 0.85)
		var player := model.get_node_or_null("AnimationPlayer") as AnimationPlayer
		var clips := COMMON + WARDEN if id == "gate_warden" else COMMON
		for clip: StringName in clips:
			if player == null or not player.has_animation(clip):
				_finish(demo, "%s is missing %s" % [id, clip])
				return
			var animation := player.get_animation(clip)
			if animation.length <= 0.0 or animation.get_track_count() == 0:
				_finish(demo, "%s has empty clip %s" % [id, clip])
				return
		players.append(player)
		print("%s imported %d clips" % [id, clips.size()])

	if DisplayServer.get_name() == "headless":
		_finish(demo)
		return

	var directory := ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		_finish(demo, "Could not create " + directory)
		return
	for clip: StringName in [&"idle", &"telegraph"]:
		for player: AnimationPlayer in players:
			player.play(clip)
			player.seek(player.get_animation(clip).length * (0.50 if clip == &"idle" else 0.92), true)
		await process_frame
		await RenderingServer.frame_post_draw
		var path := directory.path_join("gatehouse-" + clip + ".png")
		if root.get_texture().get_image().save_png(path) != OK:
			_finish(demo, "Could not capture " + path)
			return
		print("Captured " + path)
	_finish(demo)


func _add_light(parent: Node3D, at: Vector3, color: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 4.0
	light.light_cull_mask = RIM_LAYER


func _finish(demo: Node, error := "") -> void:
	demo.free()
	if not error.is_empty():
		push_error(error)
	quit(0 if error.is_empty() else 1)
