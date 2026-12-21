extends Control
## The radio dialogue box (DESIGN §2, §11): portrait, speaker name and typewriter text at the top of
## the window. While it is open the room is paused. `dialogue_advance` finishes the line being typed,
## then moves to the next; the last line closes the box. `dialogue_skip` closes it at once. Drawn on the
## shared cockpit grid. A grey bust stands in for missing portrait art.

signal line_changed(index: int)
## Emitted after the box has closed and the room is running again.
signal finished(skipped: bool)

const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const Controls := preload("res://src/input/controls.gd")

const MOUTH_PERIOD := 0.11  # seconds per mouth frame while typing
## Physics steps to wait after closing, so the click or key that closed the box is not also read as
## a missile or dash by the pilot (the room's inputs read "just pressed" in physics steps).
const RELEASE_STEPS := 2

const GREY := Color(0.4, 0.43, 0.45)
const GREY_LIGHT := Color(0.58, 0.61, 0.63)
const GREY_DARK := Color(0.12, 0.14, 0.15)

@export_file("*.json") var dialogue_path := ""
## Play dialogue_path as soon as the scene is ready.
@export var autostart := true

var data := {}
var line_index := -1
var elapsed := 0.0

var _open := false
var _paused_by_box := false
var _textures := {}

@onready var _portrait: Control = %Portrait
@onready var _name_label: Label = %Speaker
@onready var _text_label: Label = %Body
@onready var _hint_label: Label = %Controls


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.draw.connect(_draw_portrait)
	visible = false
	if not InputMap.has_action("dialogue_advance"):
		Controls.install()
	if autostart and dialogue_path != "":
		play_file(dialogue_path)


func _exit_tree() -> void:
	if _paused_by_box and is_inside_tree():
		get_tree().paused = false


## Opens the box on a dialogue file. Returns false if the file is missing or invalid.
func play_file(path: String) -> bool:
	return play(DialogueData.load_file(path))


## Opens the box on dialogue data and pauses the room. Returns false if the data is invalid.
func play(dialogue: Dictionary) -> bool:
	if dialogue.is_empty() or not DialogueData.validate(dialogue).is_empty():
		return false
	data = dialogue
	_open = true
	visible = true
	_paused_by_box = not get_tree().paused
	get_tree().paused = true
	_show_line(0)
	return true


func is_open() -> bool:
	return _open


func is_typing() -> bool:
	return _open and visible_count() < current_text().length()


func current_line() -> Dictionary:
	if not _open:
		return {}
	return data["lines"][line_index]


func current_text() -> String:
	return String(current_line().get("text", ""))


func visible_count() -> int:
	if not _open:
		return 0
	return mini(int(elapsed * DialogueData.speed_of(data)), current_text().length())


func speaker_name() -> String:
	var line := current_line()
	return String(data["speakers"][line["speaker"]]["name"]) if not line.is_empty() else ""


func mouth_open() -> bool:
	return is_typing() and int(elapsed / MOUTH_PERIOD) % 2 == 1


## The portrait frame now shown, like "worried_open".
func frame_name() -> String:
	return "%s_%s" % [current_line().get("mood", "neutral"), "open" if mouth_open() else "closed"]


## Finishes the line being typed; if it is finished, moves on, and after the last line closes.
func advance() -> void:
	if not _open:
		return
	if is_typing():
		elapsed = current_text().length() / DialogueData.speed_of(data) + 0.001
		_refresh()
	elif line_index + 1 < data["lines"].size():
		_show_line(line_index + 1)
	else:
		_close(false)


## Closes the whole dialogue at once.
func skip() -> void:
	if _open:
		_close(true)


func _process(delta: float) -> void:
	if not _open:
		return
	elapsed += delta
	_refresh()


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("dialogue_skip"):
		skip()
	elif event.is_action_pressed("dialogue_advance"):
		advance()
	else:
		return
	get_viewport().set_input_as_handled()


func _show_line(index: int) -> void:
	line_index = index
	elapsed = 0.0
	_name_label.text = speaker_name()
	_text_label.text = current_text()
	_hint_label.text = _hint_text()
	_refresh()
	line_changed.emit(index)


func _refresh() -> void:
	_text_label.visible_characters = visible_count()
	_hint_label.self_modulate.a = 0.0 if is_typing() else 1.0
	_portrait.queue_redraw()


func _close(skipped: bool) -> void:
	_open = false
	visible = false
	for _step in range(RELEASE_STEPS):
		await get_tree().physics_frame
	if _paused_by_box:
		get_tree().paused = false
		_paused_by_box = false
	finished.emit(skipped)


func _hint_text() -> String:
	return "%s  Continue     /     %s  Skip" % [_binding("dialogue_advance"), _binding("dialogue_skip")]


func _binding(action: String) -> String:
	var events := InputMap.action_get_events(action)
	return String(events[0].as_text()).replace(" (Physical)", "") if not events.is_empty() else "-"


# --- drawing -------------------------------------------------------------------------------------

func _draw_portrait() -> void:
	if not _open:
		return
	var rect := Rect2(Vector2.ZERO, _portrait.size)
	var line := current_line()
	var speaker := String(line.get("speaker", ""))
	var mood := String(line.get("mood", "neutral"))
	var texture := _portrait_texture(speaker, mood, mouth_open())
	if texture != null:
		_portrait.draw_texture_rect(texture, rect, false)
	else:
		_draw_placeholder(rect, mood, mouth_open())
	_portrait.draw_rect(rect, Color(0.40, 0.65, 0.72, 0.54), false, 1.0)


func _portrait_texture(speaker: String, mood: String, open_mouth: bool) -> Texture2D:
	var path := DialogueData.portrait_path(speaker, mood, open_mouth)
	if not _textures.has(path):
		_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return _textures[path]


## The grey stand-in bust: head, shoulders, brows slanted by mood and a mouth that opens.
func _draw_placeholder(rect: Rect2, mood: String, open_mouth: bool) -> void:
	var u := rect.size.x / 240.0
	var at := func(x: float, y: float) -> Vector2: return rect.position + Vector2(x, y) * u
	_portrait.draw_rect(rect, GREY_DARK)
	_portrait.draw_rect(Rect2(at.call(30.0, 190.0), Vector2(180.0, 50.0) * u), GREY)  # shoulders
	_portrait.draw_rect(Rect2(at.call(100.0, 150.0), Vector2(40.0, 44.0) * u), GREY)  # neck
	_portrait.draw_circle(at.call(120.0, 100.0), 62.0 * u, GREY_LIGHT)  # head
	var tilt := {"neutral": 0.0, "worried": -8.0, "angry": 9.0}[mood] as float
	_portrait.draw_line(at.call(78.0, 78.0 - tilt), at.call(108.0, 78.0 + tilt), GREY_DARK, 5.0 * u)
	_portrait.draw_line(at.call(132.0, 78.0 + tilt), at.call(162.0, 78.0 - tilt), GREY_DARK, 5.0 * u)
	_portrait.draw_circle(at.call(94.0, 96.0), 6.0 * u, GREY_DARK)
	_portrait.draw_circle(at.call(146.0, 96.0), 6.0 * u, GREY_DARK)
	if open_mouth:
		_portrait.draw_rect(Rect2(at.call(104.0, 128.0), Vector2(32.0, 16.0) * u), GREY_DARK)
	else:
		_portrait.draw_line(at.call(104.0, 134.0), at.call(136.0, 134.0), GREY_DARK, 4.0 * u)
