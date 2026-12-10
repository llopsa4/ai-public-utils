extends SceneTree
## Standalone P9 review. 1 = gameplay, 2 = exterior, 3 = uniform, Space = next clip.

const WALL := preload("res://art/models/curtain_wall.glb")
const CORONELA := preload("res://art/models/coronela.glb")
const CLIPS := [&"idle", &"walk", &"fire"]

var world := Node3D.new()
var camera := Camera3D.new()
var troops := Node3D.new()
var detail := Node3D.new()
var detail_player: AnimationPlayer
var clip_index := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.title = "1714 · P9 · 1 Gameplay / 2 Exterior / 3 Uniform / Space Animate"
	root.add_child(world)
	_add_lighting()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.05
	camera.far = 600.0
	camera.make_current()

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#79705a")
	mat.roughness = 1.0
	ground.material_override = mat
	ground.position.y = -0.02
	world.add_child(ground)

	for x in [-30.0, 0.0, 30.0]:
		var wall := WALL.instantiate() as Node3D
		wall.position.x = x
		world.add_child(wall)

	world.add_child(troops)
	for anchor: Vector3 in [Vector3(-10, 8, -5), Vector3(3, 8, -6), Vector3(16, 8, -6)]:
		for i in 5:
			var row := 0.0 if i < 3 else 1.0
			_add_soldier(troops, anchor + Vector3((i % 3) * 1.25, 0, -row * 1.35), 0.5)

	world.add_child(detail)
	detail_player = _add_soldier(detail, Vector3(0, 0, -22), -2.13)
	_show(1)

	var capture := "--capture" in OS.get_cmdline_user_args()
	if capture:
		await _capture()
	else:
		root.window_input.connect(_key)


func _add_soldier(parent: Node3D, at: Vector3, yaw: float) -> AnimationPlayer:
	var figure := CORONELA.instantiate() as Node3D
	figure.position = at
	figure.rotation.y = yaw
	parent.add_child(figure)
	var player := figure.get_node("AnimationPlayer") as AnimationPlayer
	for clip in CLIPS:
		assert(player.has_animation(clip), "Coronela is missing " + clip)
		if clip != &"fire":
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(CLIPS[0])
	return player


func _add_lighting() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color("#a8b2bc")
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color("#d0d6df")
	sky.environment.ambient_light_energy = 0.52
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 48, 0)
	sun.light_color = Color("#fff1da")
	sun.light_energy = 0.86
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	world.add_child(sun)


func _show(view: int) -> void:
	troops.visible = view != 3
	detail.visible = view == 3
	match view:
		1: _aim(Vector3(0, 4.5, -4), 40.0, 1.0)
		2: _aim(Vector3(0, 4.0, 0), 27.0, -1.0)
		3:
			var target := Vector3(0, 0.95, -22)
			camera.size = 2.45
			camera.position = target + Vector3(-3.9, 1.5, 0.1)
			camera.look_at(target)


func _aim(target: Vector3, size: float, side: float) -> void:
	# The approved game camera looks down at 35.264° with 45° yaw.
	var offset := Vector3(-side, 1, -side).normalized()
	camera.size = size
	camera.position = target + offset * (size * 1.1 + 6.0)
	camera.look_at(target)


func _key(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: _show(1)
		KEY_2: _show(2)
		KEY_3: _show(3)
		KEY_SPACE:
			clip_index = (clip_index + 1) % CLIPS.size()
			detail_player.play(CLIPS[clip_index])
		KEY_ESCAPE: quit()


func _capture() -> void:
	for view in [1, 2, 3]:
		_show(view)
		if view == 3:
			_capture_pose(&"idle", 0.2)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://out/p9-%d-%dp.png" % [view, root.size.y]
		if root.get_texture().get_image().save_png(path) != OK:
			push_error("Could not save " + path)
			quit(1)
			return
	for clip in [&"walk", &"fire"]:
		_capture_pose(clip, detail_player.get_animation(clip).length * 0.34)
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://out/p9-%s-%dp.png" % [clip, root.size.y]
		if root.get_texture().get_image().save_png(path) != OK:
			push_error("Could not save " + path)
			quit(1)
			return
	_show(1)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 45:
		await process_frame
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in 180:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now - start) / 1000.0)
		start = now
	samples.sort()
	print("P9 %s, 15 animated figures and 3 wall modules: %.2f ms median, %.2f ms p95" %
		[root.size, samples[90], samples[171]])
	quit()


func _capture_pose(clip: StringName, seconds: float) -> void:
	detail_player.play(clip)
	detail_player.seek(seconds, true)
	detail_player.pause()
