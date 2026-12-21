extends Node
## An opt-in performance encounter that exercises the normal movement, targeting and HUD.

const SEED := 7042
const TARGET_COUNT := 30
const WARMUP_USEC := 5_000_000
const MEASUREMENT_USEC := 30_000_000
const SHOOTER_POSITIONS := [Vector3(-7, 0, 5), Vector3(0, 0, 5), Vector3(7, 0, 5)]

@onready var _run: Run = $"../Run"
@onready var _squad: Squad = $"../Squad"
@onready var _targets: Targets = $"../Targets"
@onready var _autofire: Autofire = $"../Autofire"
@onready var _hud: RunHud = $"../RunHud"

var _rng := RandomNumberGenerator.new()
var _shooters: Array[Robot] = []
var _initial_shots: Array[int] = []
var _frame_times := PackedFloat64Array()
var _scale := 100
var _capture_path := ""
var _previous_frame := 0
var _measurement_start := 0
var _min_targets := TARGET_COUNT
var _next_lane := 0
var _south_input := Vector2.ZERO
var _heading_south := true


func _ready() -> void:
	var enabled := false
	for argument in OS.get_cmdline_user_args():
		match argument:
			"--benchmark=100", "--benchmark=67":
				enabled = true
				_scale = int(argument.get_slice("=", 1))
			_:
				if argument.begins_with("--benchmark-capture="):
					_capture_path = argument.trim_prefix("--benchmark-capture=")
	set_process(enabled)
	set_physics_process(enabled)
	if enabled:
		_start()


func _start() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The High Ground benchmark needs a display.")
		get_tree().quit(1)
		return
	get_window().set_deferred("mode", Window.MODE_EXCLUSIVE_FULLSCREEN)
	_rng.seed = SEED
	_run.begin(SEED)
	_run.set_physics_process(false)
	_squad.live_input = false
	_squad.set_process_unhandled_input(false)
	_squad.toggle_squad_mode()
	_targets.auto_spawn = false
	_hud.set_world_scale(_scale, true)

	var starter := _squad.get_active_robot()
	starter.global_position = SHOOTER_POSITIONS[0]
	_shooters.assign([starter, _squad.add_robot("rapid", SHOOTER_POSITIONS[1]),
		_squad.add_robot("heavy", SHOOTER_POSITIONS[2])])
	_south_input = Vector2(_squad.world_direction(Vector2.RIGHT).z,
		_squad.world_direction(Vector2.DOWN).z)
	_fill_targets()
	print("High Ground benchmark: seed %d, %d robots, %d targets, %d%% world scale." %
		[SEED, _squad.robot_count(), _targets.live_count(), _scale])


func _physics_process(_delta: float) -> void:
	# Keep the blocks pursuing at full density instead of settling around stationary robots.
	var depth := _shooters[0].global_position.z
	if depth >= 9.75:
		_heading_south = false
	elif depth <= 4.5:
		_heading_south = true
	_squad.screen_input = _south_input if _heading_south else -_south_input
	_fill_targets()


func _fill_targets() -> void:
	for _missing in range(TARGET_COUNT - _targets.live_count()):
		var lane: Vector3 = SHOOTER_POSITIONS[_next_lane]
		_next_lane = (_next_lane + 1) % SHOOTER_POSITIONS.size()
		_targets.spawn_target(Vector3(lane.x + _rng.randf_range(-2.8, 2.8), 0.0,
			_rng.randf_range(8.5, 11.2)))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _previous_frame == 0:
		_previous_frame = now
		_measurement_start = now + WARMUP_USEC
		return
	if now >= _measurement_start:
		if _initial_shots.is_empty():
			for robot in _shooters:
				_initial_shots.append(_autofire.shots_by(robot))
			_measurement_start = now
		else:
			_frame_times.append((now - _previous_frame) / 1000.0)
			_min_targets = mini(_min_targets, _targets.live_count())
			if now - _measurement_start >= MEASUREMENT_USEC:
				_finish(now)
	_previous_frame = now


func _finish(now: int) -> void:
	set_process(false)
	_frame_times.sort()
	var seconds := (now - _measurement_start) / 1_000_000.0
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var output := frame.get_size()
	var shots: Array[int] = []
	for index in _shooters.size():
		shots.append(_autofire.shots_by(_shooters[index]) - _initial_shots[index])
	print(("HG7 | %dx%d output | %d%% world | %.2f s | %d frames | %.2f fps | " +
		"p95 %.2f ms | p99 %.2f ms | min targets %d | shots %s") %
		[output.x, output.y, _scale, seconds, _frame_times.size(), _frame_times.size() / seconds,
		_percentile(0.95), _percentile(0.99), _min_targets, shots])
	if not _capture_path.is_empty():
		var error := frame.save_png(_capture_path)
		if error != OK:
			push_error("Benchmark capture failed: %s (%s)" % [_capture_path, error_string(error)])
			get_tree().quit(1)
			return
	get_tree().quit()


func _percentile(fraction: float) -> float:
	return _frame_times[ceili(fraction * _frame_times.size()) - 1]
