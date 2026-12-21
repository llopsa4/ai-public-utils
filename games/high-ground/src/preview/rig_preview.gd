extends Node
## Optional playtest for the two scrap chassis on the existing arena.

const LINEUP_CENTER := Vector3(0, 0, 6.6)
const LINEUP_HEADING := Vector3(1.0, 0.0, 0.13)

@onready var _camera: Camera3D = $"../Camera"
var _arena_camera_size: float
var _close_up := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var enabled := "--rig-preview" in args and not (
		"--benchmark=100" in args or "--benchmark=67" in args)
	set_process_unhandled_key_input(enabled)
	if not enabled:
		return

	var squad: Squad = $"../Squad"
	var run: Run = $"../Run"
	var targets: Targets = $"../Targets"
	run.set_physics_process(false)
	targets.auto_spawn = false

	var across := _camera.global_basis.x * 2.05
	var trike := squad.get_active_robot()
	var interceptor := squad.add_robot("rapid", LINEUP_CENTER + across)
	trike.reset_to("balanced", LINEUP_CENTER - across, LINEUP_HEADING.normalized())
	interceptor.reset_to("rapid", LINEUP_CENTER + across, LINEUP_HEADING.normalized())

	var row: HBoxContainer = $"../RunHud/Top/Row"
	row.get_node("TimeLabel").hide()
	row.get_node("DestroyedLabel").hide()
	var help := Label.new()
	help.text = "1 / 2  Select     WASD  Drive     Space  Boost     Tab  Squad     C  Camera"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(help)
	row.move_child(help, row.get_child_count() - 2)

	_arena_camera_size = _camera.size
	_toggle_camera()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		_toggle_camera()
		get_viewport().set_input_as_handled()


func _toggle_camera() -> void:
	_close_up = not _close_up
	_camera.set_process(not _close_up)
	if _close_up:
		_camera.size = 7.0
		_camera.global_position = LINEUP_CENTER + Vector3.UP * 0.6 + _camera.global_basis.z * 28.0
	else:
		_camera.size = _arena_camera_size
