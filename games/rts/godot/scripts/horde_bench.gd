extends Node

const FlowField = preload("res://scripts/flow_field.gd")
const Horde = preload("res://scripts/horde.gd")
const HordeView = preload("res://scripts/horde_view.gd")
const MAP := Rect2i(0, 0, 64, 64)
const HQ := Rect2i(27, 28, 10, 8)
const CENTER := Vector2(32, 32)
const BARRICADE := Vector2i(32, 27)
const BLOCKS: Array[Rect2i] = [
	Rect2i(19, 23, 9, 1), Rect2i(36, 23, 9, 1), Rect2i(19, 24, 1, 5),
	Rect2i(44, 24, 1, 5), Rect2i(19, 39, 1, 3), Rect2i(44, 39, 1, 3),
	Rect2i(19, 42, 9, 1), Rect2i(36, 42, 9, 1), Rect2i(22, 32, 3, 5),
	Rect2i(39, 32, 3, 5),
]
const TOWERS: Array[Vector2i] = [
	Vector2i(21, 25), Vector2i(42, 25), Vector2i(21, 40), Vector2i(42, 40),
]
const TICK := 1.0 / 30.0
const WARMUP := 2.0
const SAMPLE := 9.0
const SCALES: Array[int] = [100, 75, 67]
const SUITE_COUNTS: Array[int] = [100, 500, 100, 500, 100, 500]

@onready var _world: SubViewport = $World
@onready var _siege: Node3D = $World/Siege
@onready var _camera: Camera3D = $World/Siege/Camera
@onready var _view: HordeView = $World/Siege/Horde
@onready var _status: Label = %Status
@onready var _result: Label = %Results

var _count := 500
var _scale := 100
var _profile := false
var _suite_index := 0
var _flow: FlowField
var _entries: Array[Vector2i] = []
var _horde: Horde
var _previous := PackedVector2Array()
var _directions := PackedVector2Array()
var _attacking := PackedByteArray()
var _contacts := Vector2i.ZERO
var _focus := Vector3(32, 0, 32)
var _clock := 0.0
var _accumulator := 0.0
var _tick := 0
var _last_frame := 0
var _next_status := 0.0
var _sampling := true
var _frames := PackedFloat64Array()
var _sim_times := PackedFloat64Array()
var _tracers: Array[MeshInstance3D] = []
var _flashes: Array[MeshInstance3D] = []
var _tower_origins: Array[Vector3] = []
var _next_shot := 0
var _shot_expiry := PackedInt32Array()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--profile":
			_profile = true
		elif arg.begins_with("--scale="):
			var requested := arg.get_slice("=", 1).to_int()
			if requested in SCALES:
				_scale = requested

	DisplayServer.window_set_title("Last Perimeter | Animated Horde Benchmark")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	$Display.texture = _world.get_texture()
	get_viewport().size_changed.connect(_resize_world)
	%Small.pressed.connect(_start.bind(100))
	%Large.pressed.connect(_start.bind(500))
	%Rerun.pressed.connect(func() -> void: _start(_count))
	%Scale.pressed.connect(_cycle_scale)
	for button in [%Small, %Large, %Rerun, %Scale]:
		button.disabled = _profile
	_resize_world()
	_build_siege()
	_prepare_routes()
	_center_camera()
	_start(SUITE_COUNTS[0] if _profile else _count)


func _resize_world() -> void:
	_world.size = Vector2i((Vector2(DisplayServer.window_get_size()) * _scale / 100.0).round()).max(Vector2i.ONE)
	%Scale.text = "Render %d%%" % _scale


func _cycle_scale() -> void:
	_scale = SCALES[(SCALES.find(_scale) + 1) % SCALES.size()]
	_resize_world()
	_start(_count)


func _prepare_routes() -> void:
	var terrain := PackedByteArray()
	terrain.resize(MAP.get_area())
	for block in BLOCKS:
		for y in range(block.position.y, block.end.y):
			for x in range(block.position.x, block.end.x):
				terrain[y * MAP.size.x + x] = 1
	_flow = FlowField.new(MAP, terrain)
	_flow.rebuild(HQ, BARRICADE, 18)
	for y in range(10, 54):
		for x in range(7, 57):
			var cell := Vector2i(x, y)
			var cost := _flow.distance[_flow.index(cell)]
			if cost >= 28 and cost <= 252 and cell != BARRICADE:
				_entries.append(cell)
	assert(_entries.size() >= 500)


func _start(count: int) -> void:
	_count = count
	_result.text = ""
	_frames.clear()
	_sim_times.clear()
	_sampling = true
	Engine.max_fps = 0
	_reset_siege()
	_last_frame = Time.get_ticks_usec()


func _reset_siege() -> void:
	_horde = Horde.new()
	_flow.rebuild(HQ, BARRICADE, 18)
	_previous.resize(_count)
	_directions.resize(_count)
	_attacking.resize(_count)
	_attacking.fill(0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71322
	var cells: Array[Vector2i] = _entries.duplicate()
	for i in _count:
		var j := rng.randi_range(i, cells.size() - 1)
		var cell := cells[j]
		cells[j] = cells[i]
		var offset := Vector2(rng.randf_range(-0.41, 0.41), rng.randf_range(-0.41, 0.41))
		_horde.spawn(_flow, cell, offset, rng.randf_range(1.05, 2.12))
		_previous[i] = _horde.positions[i]
		_directions[i] = (CENTER - _previous[i]).normalized()
	_tick = 0
	_next_shot = 0
	_clock = 0.0
	_next_status = 0.0
	_accumulator = 0.0
	_contacts = Vector2i.ZERO
	_shot_expiry.fill(0)
	for tracer in _tracers:
		tracer.hide()
	for flash in _flashes:
		flash.hide()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var wall_seconds := float(now - _last_frame) / 1000000.0
	_last_frame = now
	if _sampling and _clock >= WARMUP:
		_frames.append(wall_seconds * 1000.0)
	_clock += wall_seconds
	_accumulator += minf(wall_seconds, 0.25)
	while _accumulator >= TICK:
		var before := Time.get_ticks_usec()
		_step_siege()
		if _sampling and _clock >= WARMUP:
			_sim_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		_accumulator -= TICK

	_view.draw_horde(_horde.positions, _previous, _directions, _attacking,
		_accumulator / TICK, float(_tick) * TICK + _accumulator)
	_update_camera(delta)
	if _clock >= _next_status:
		_next_status = _clock + 0.25
		var stage := "Replay" if not _sampling else "Warming up" if _clock < WARMUP else "Sampling"
		_status.text = "%d zombies · %d attacking · %s · %d×%d" % [
			_count, _contacts.x + _contacts.y, stage, _world.size.x, _world.size.y]
	if _clock >= WARMUP + SAMPLE:
		if _sampling:
			_finish_sample()
		else:
			_reset_siege()


func _step_siege() -> void:
	for i in _count:
		_previous[i] = _horde.positions[i]
	_contacts = _horde.advance(_flow, HQ, BARRICADE, TICK)
	for i in _count:
		var movement := _horde.positions[i] - _previous[i]
		# All siege spawn cells can reach HQ. An actor standing still has reached contact.
		_attacking[i] = int(movement.length_squared() < 0.00000001)
		if _attacking[i] == 0:
			_directions[i] = movement.normalized()
	_tick += 1
	if _tick == 135:
		# Include a breach-cost refresh during the timed siege.
		_flow.rebuild(HQ, BARRICADE, 12)
	_update_tower_effects()


func _update_tower_effects() -> void:
	for tower in _tower_origins.size():
		if _tick == _shot_expiry[tower]:
			_tracers[tower].hide()
			_flashes[tower].hide()
	if _tick % 4 != 0:
		return
	var tower := _next_shot
	_next_shot = (_next_shot + 1) % _tower_origins.size()
	var origin := _tower_origins[tower]
	var nearest := 13.0 * 13.0
	var target := Vector3.ZERO
	for point in _horde.positions:
		var distance := point.distance_squared_to(Vector2(origin.x, origin.z))
		if distance < nearest:
			nearest = distance
			target = Vector3(point.x, 0.92, point.y)
	if target == Vector3.ZERO:
		return
	var tracer := _tracers[tower]
	tracer.look_at_from_position((origin + target) * 0.5, target)
	tracer.scale.z = origin.distance_to(target)
	tracer.show()
	_flashes[tower].show()
	_shot_expiry[tower] = _tick + 2


func _finish_sample() -> void:
	_sampling = false
	_frames.sort()
	_sim_times.sort()
	var line := "Frame p50 / p95 / p99    %s ms\nSimulation p50 / p95 / p99    %s ms per tick" % [
		_percentiles(_frames), _percentiles(_sim_times)]
	_result.text = line
	print("LP3D3 %d zombies | %d%% %dx%d (output %s) | %d frames, %d ticks | %d in contact | %s" % [
		_count, _scale, _world.size.x, _world.size.y, str(DisplayServer.window_get_size()),
		_frames.size(), _sim_times.size(), _contacts.x + _contacts.y, line.replace("\n", " | ")])
	if _profile:
		_suite_index += 1
		if _suite_index == SUITE_COUNTS.size():
			get_tree().quit()
		else:
			_start(SUITE_COUNTS[_suite_index])
	else:
		Engine.max_fps = 60


func _percentiles(sorted: PackedFloat64Array) -> String:
	if sorted.is_empty():
		return "—"
	var values := PackedStringArray()
	for percentile in [0.50, 0.95, 0.99]:
		values.append("%.2f" % sorted[ceili(sorted.size() * percentile) - 1])
	return " / ".join(values)


func _center_camera() -> void:
	_focus = Vector3(32, 0, 32)
	_camera.size = 42.0
	_camera.position = _focus + _camera.basis.z * 72.0


func _update_camera(delta: float) -> void:
	if _profile:
		return
	var direction := Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0.0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if direction != Vector3.ZERO:
		_focus += direction.normalized() * delta * _camera.size * 0.62
		_focus.x = clampf(_focus.x, 8.0, 56.0)
		_focus.z = clampf(_focus.z, 8.0, 56.0)
		_camera.position = _focus + _camera.basis.z * 72.0


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			get_tree().quit()
		if _profile:
			return
		match event.physical_keycode:
			KEY_1: _start(100)
			KEY_2: _start(500)
			KEY_R: _start(_count)
			KEY_F: _center_camera()
	elif not _profile and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_camera.size = maxf(12.0, _camera.size * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_camera.size = minf(58.0, _camera.size / 0.88)


func _build_siege() -> void:
	var grass := _material(Color("#424940"))
	var dirt := _material(Color("#6e6150"))
	var gravel := _material(Color("#555b57"))
	var concrete := _material(Color("#777d74"))
	var steel := _material(Color("#3c4848"))
	var roof := _material(Color("#4b5757"))
	var wood := _material(Color("#715640"))
	var lamp := _material(Color("#ffb056"), true)
	var hot := _material(Color("#ffe0a2"), true)
	_box(Vector3(32, -0.21, 32), Vector3(90, 0.34, 86), grass)
	_box(Vector3(32, -0.045, 32), Vector3(36, 0.08, 29), dirt)
	_box(Vector3(32, -0.025, 32), Vector3(7, 0.05, 73), gravel)
	_box(Vector3(32, -0.022, 32), Vector3(70, 0.05, 4), gravel)

	for block in BLOCKS:
		var center := Vector2(block.position) + Vector2(block.size) * 0.5
		var larger := block.get_area() > 10
		var height := 1.85 if larger else 1.25
		_box(Vector3(center.x, height * 0.5, center.y), Vector3(block.size.x, height, block.size.y), concrete)
		_box(Vector3(center.x, height + 0.09, center.y), Vector3(block.size.x + 0.14, 0.18, block.size.y + 0.14), steel)
		if larger:
			_box(Vector3(center.x, height + 0.28, center.y), Vector3(1.2, 0.3, 1.5), roof)
	for x in range(28, 37, 2):
		_box(Vector3(x, 1.26, 36.0), Vector3(0.9, 1.36, 0.2), steel)
	_box(Vector3(32, 1.45, 32), Vector3(10, 2.9, 8), concrete)
	_box(Vector3(32, 3.03, 32), Vector3(10.3, 0.26, 8.3), roof)
	_box(Vector3(30.1, 3.29, 30.4), Vector3(3.2, 0.3, 2.8), steel)
	_box(Vector3(34.85, 3.7, 32.7), Vector3(0.12, 1.3, 0.12), steel)
	_box(Vector3(34.85, 4.35, 32.7), Vector3(0.21, 0.16, 0.21), lamp)
	_box(Vector3(32.5, 0.37, 27.5), Vector3(0.95, 0.74, 0.60), wood)
	_box(Vector3(32.5, 0.53, 27.5), Vector3(1.0, 0.16, 0.66), steel)

	for cell in TOWERS:
		var x := cell.x + 0.5
		var z := cell.y + 0.5
		_box(Vector3(x, 0.24, z), Vector3(1.24, 0.48, 1.24), concrete)
		_box(Vector3(x, 1.5, z), Vector3(0.53, 2.6, 0.53), steel)
		_box(Vector3(x, 2.83, z), Vector3(1.3, 0.28, 1.3), concrete)
		_box(Vector3(x, 3.03, z), Vector3(0.56, 0.23, 0.61), steel)
		var origin := Vector3(x, 3.18, z)
		_tower_origins.append(origin)
		_tracers.append(_box(origin, Vector3(0.034, 0.034, 1.0), hot))
		_flashes.append(_box(origin, Vector3(0.25, 0.22, 0.25), lamp))
	_shot_expiry.resize(TOWERS.size())

	# Small, static cover breaks up the ground while keeping the route and the camera readable.
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	for i in 44:
		var x := rng.randf_range(7, 57)
		var z := rng.randf_range(10, 54)
		if absf(x - 32) < 14 or absf(z - 32) < 6:
			continue
		var stone := _box(Vector3(x, 0.07, z), Vector3(0.55, 0.19, 0.28), gravel)
		stone.rotation.y = rng.randf_range(-PI, PI)


func _box(center: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = center
	_siege.add_child(instance)
	return instance


func _material(color: Color, unlit := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.96
	if unlit:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
