extends Control
## The pause menu (D41, DESIGN §19): Esc pauses the game behind a glass panel. In a run it offers Resume,
## Abandon run and Quit to title; at the base only Resume and Quit to title. Abandon run asks the room
## flow for the Link lost report (Salvage kept, the run counted). Quit to title saves with the run still
## marked in progress, so the next launch counts it as a link drop (RunState.quit_to_title).
## The owner (RoomFlow or BaseFlow) calls `setup` with whether this is a run and a gate that says whether
## the game may pause right now. The menu itself never opens over a pause that is already on (a dialogue
## box, the Upgrade panel, an end screen), a fade, or a closing dialogue. An open dialogue box takes Esc
## first and skips itself, so the key reaches this menu only when no box is open.

signal opened
## Emitted once the room runs again.
signal resumed
signal abandon_requested

const Controls := preload("res://src/input/controls.gd")
## Physics steps to wait before the room runs again, so the click or key that resumed is not also read
## as a missile or dash (the same wait as the dialogue box's).
const RELEASE_STEPS := 2

var _in_run := false
var _gate := Callable()
var _closing := false
var _debug_label := ""
var _can_destroy := Callable()
var _destroy := Callable()

@onready var resume_button: Button = %Resume
@onready var abandon_button: Button = %Abandon
@onready var quit_button: Button = %QuitTitle
@onready var _hint: Label = %Hint
@onready var _title: Label = %Title
@onready var _debug_context: Label = %DebugContext
@onready var _debug_destroy: Button = %DestroyEnemies
@onready var _run: Node = get_node("/root/RunState")


func _ready() -> void:
	if not InputMap.has_action("pause"):
		Controls.install()
	hide()
	resume_button.pressed.connect(close)
	abandon_button.pressed.connect(_on_abandon)
	quit_button.pressed.connect(_on_quit)
	_debug_destroy.pressed.connect(_on_debug_destroy)
	_hint.text = "%s  Resume" % _binding("pause")
	setup(_in_run, _gate)


## `in_run` shows Abandon run. `gate` is a Callable returning whether the game may pause now.
func setup(in_run: bool, gate: Callable) -> void:
	_in_run = in_run
	_gate = gate
	abandon_button.visible = in_run
	_set_pause_focus()


func setup_debug(scene_label: String, can_destroy := Callable(), destroy := Callable()) -> void:
	_debug_label = scene_label
	_can_destroy = can_destroy
	_destroy = destroy
	_hint.text += "    F9  Debug"


func _set_pause_focus() -> void:
	var buttons: Array[Button] = [resume_button]
	if _in_run:
		buttons.append(abandon_button)
	buttons.append(quit_button)
	for index in buttons.size():
		var button := buttons[index]
		var next := button.get_path_to(buttons[(index + 1) % buttons.size()])
		var previous := button.get_path_to(buttons[(index - 1 + buttons.size()) % buttons.size()])
		button.focus_neighbor_bottom = next
		button.focus_next = next
		button.focus_neighbor_top = previous
		button.focus_previous = previous


func is_open() -> bool:
	return visible


## Whether Esc would open the menu now.
func can_open() -> bool:
	return not visible and not _closing and not get_tree().paused and not _run.is_transitioning() \
		and _run.fade_alpha() == 0.0 and (not _gate.is_valid() or _gate.call())


## Pauses the game and shows the menu. False when it cannot open now.
func open(debug := false) -> bool:
	if not can_open():
		return false
	_set_debug_view(debug)
	show()
	get_tree().paused = true
	resume_button.grab_focus()
	opened.emit()
	return true


## Hides the menu and lets the room run again after a short release.
func close() -> void:
	if not visible or _closing:
		return
	_closing = true
	hide()
	for _step in range(RELEASE_STEPS):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	get_tree().paused = false
	_closing = false
	resumed.emit()


func _set_debug_view(debug: bool) -> void:
	_title.text = "Debug" if debug else "Paused"
	_hint.text = "%s / F9  Resume" % _binding("pause") if debug else "%s  Resume    F9  Debug" % _binding("pause")
	_debug_context.visible = debug
	_debug_context.text = _debug_label
	_debug_destroy.visible = debug
	_debug_destroy.disabled = not _can_destroy.is_valid() or not _can_destroy.call()
	abandon_button.visible = _in_run and not debug
	quit_button.visible = not debug
	if debug:
		var target := _debug_destroy if not _debug_destroy.disabled else resume_button
		for property in ["focus_neighbor_bottom", "focus_neighbor_top", "focus_next", "focus_previous"]:
			resume_button.set(property, resume_button.get_path_to(target))
			_debug_destroy.set(property, _debug_destroy.get_path_to(resume_button))
	else:
		_set_pause_focus()


func _on_debug_destroy() -> void:
	if _can_destroy.is_valid() and _can_destroy.call():
		_destroy.call()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_F9 and not _debug_label.is_empty():
		if visible:
			if _debug_context.visible:
				close()
			else:
				_set_debug_view(true)
				resume_button.grab_focus()
			get_viewport().set_input_as_handled()
		elif open(true):
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if visible:
		get_viewport().set_input_as_handled()
		close()
	elif can_open():
		get_viewport().set_input_as_handled()
		open()


func _on_abandon() -> void:
	# The tree stays paused: the room flow's Link lost report takes over.
	hide()
	abandon_requested.emit()


func _on_quit() -> void:
	hide()
	_run.quit_to_title()


func _binding(action: String) -> String:
	var events := InputMap.action_get_events(action)
	return String(events[0].as_text()).replace(" (Physical)", "") if not events.is_empty() else "-"
