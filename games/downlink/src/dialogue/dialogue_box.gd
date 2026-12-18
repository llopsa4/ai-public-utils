extends Control
## The radio dialogue box (DESIGN §2, §11): portrait, speaker name and typewriter text at the top of
## the window. While it is open the room is paused. `dialogue_advance` finishes the line being typed,
## then moves to the next; the last line closes the box. `dialogue_skip` closes it at once. Drawn at
## window resolution; sizes are in pixels for a 1080-pixel-high window and scale with it.
## The portrait is the approved art when it exists, otherwise a grey placeholder bust (D8 pending).

signal line_changed(index: int)
## Emitted after the box has closed and the room is running again.
signal finished(skipped: bool)

const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const Controls := preload("res://src/input/controls.gd")

const PANEL_MAX_WIDTH := 1560.0
const PANEL_HEIGHT := 300.0
const PANEL_TOP := 40.0
const PADDING := 30.0
const PORTRAIT_SIZE := 240.0
const NAME_SIZE := 30
const TEXT_SIZE := 34
const HINT_SIZE := 24
const MOUTH_PERIOD := 0.11  # seconds per mouth frame while typing
## Physics steps to wait after closing, so the click or key that closed the box is not also read as
## a missile or dash by the pilot (the room's inputs read "just pressed" in physics steps).
const RELEASE_STEPS := 2

const PANEL_FILL := Color(0.035, 0.07, 0.09, 0.92)
const PANEL_FRAME := Color(0.04, 0.84, 0.98, 0.9)
const NAME_COLOR := Color(0.04, 0.84, 0.98)
const TEXT_COLOR := Color(0.92, 0.95, 0.97)
const HINT_COLOR := Color(0.53, 0.6, 0.65)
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
var _name_label: Label
var _text_label: Label
var _hint_label: Label
var _textures := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_name_label = _make_label()
	_text_label = _make_label()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label = _make_label()
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	resized.connect(_layout)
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
	_layout()
	_refresh()
	line_changed.emit(index)


func _refresh() -> void:
	_text_label.visible_characters = visible_count()
	_hint_label.visible = not is_typing()
	queue_redraw()


func _close(skipped: bool) -> void:
	_open = false
	visible = false
	queue_redraw()
	for _step in range(RELEASE_STEPS):
		await get_tree().physics_frame
	if _paused_by_box:
		get_tree().paused = false
		_paused_by_box = false
	finished.emit(skipped)


# --- layout --------------------------------------------------------------------------------------

func panel_rect(area: Vector2 = size) -> Rect2:
	var unit := area.y / 1080.0
	var width := minf(area.x - 80.0 * unit, PANEL_MAX_WIDTH * unit)
	return Rect2((area.x - width) / 2.0, PANEL_TOP * unit, width, PANEL_HEIGHT * unit)


func portrait_rect(area: Vector2 = size) -> Rect2:
	var unit := area.y / 1080.0
	var panel := panel_rect(area)
	return Rect2(panel.position + Vector2.ONE * PADDING * unit, Vector2.ONE * PORTRAIT_SIZE * unit)


func text_rect(area: Vector2 = size) -> Rect2:
	var unit := area.y / 1080.0
	var panel := panel_rect(area)
	var left := portrait_rect(area).end.x + PADDING * unit
	return Rect2(left, panel.position.y + 76.0 * unit, panel.end.x - PADDING * unit - left, 160.0 * unit)


func _layout() -> void:
	if _name_label == null:
		return
	var unit := size.y / 1080.0
	var panel := panel_rect()
	var text := text_rect()
	_place(_name_label, Rect2(text.position.x, panel.position.y + 24.0 * unit, text.size.x, 44.0 * unit), NAME_SIZE, NAME_COLOR)
	_place(_text_label, text, TEXT_SIZE, TEXT_COLOR)
	_place(_hint_label, Rect2(text.position.x, panel.end.y - 56.0 * unit, text.size.x, 36.0 * unit), HINT_SIZE, HINT_COLOR)
	queue_redraw()


func _place(label: Label, rect: Rect2, font_size: int, color: Color) -> void:
	var unit := size.y / 1080.0
	label.position = rect.position
	label.size = rect.size
	label.add_theme_font_size_override("font_size", maxi(int(round(font_size * unit)), 8))
	label.add_theme_color_override("font_color", color)


func _make_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	add_child(label)
	return label


func _hint_text() -> String:
	return "%s: continue      %s: skip" % [_binding("dialogue_advance"), _binding("dialogue_skip")]


func _binding(action: String) -> String:
	var events := InputMap.action_get_events(action)
	return String(events[0].as_text()).replace(" (Physical)", "") if not events.is_empty() else "-"


# --- drawing -------------------------------------------------------------------------------------

func _draw() -> void:
	if not _open:
		return
	var unit := size.y / 1080.0
	var panel := panel_rect()
	draw_rect(panel, PANEL_FILL)
	draw_rect(panel, PANEL_FRAME, false, 2.0 * unit)
	_draw_portrait(portrait_rect())


func _draw_portrait(rect: Rect2) -> void:
	var line := current_line()
	var speaker := String(line.get("speaker", ""))
	var mood := String(line.get("mood", "neutral"))
	var texture := _portrait_texture(speaker, mood, mouth_open())
	if texture != null:
		draw_texture_rect(texture, rect, false)
		draw_rect(rect, PANEL_FRAME, false, 2.0 * size.y / 1080.0)
		return
	_draw_placeholder(rect, mood, mouth_open())


func _portrait_texture(speaker: String, mood: String, open_mouth: bool) -> Texture2D:
	var path := DialogueData.portrait_path(speaker, mood, open_mouth)
	if not _textures.has(path):
		_textures[path] = load(path) if ResourceLoader.exists(path) else null
	return _textures[path]


## The grey stand-in bust: head, shoulders, brows slanted by mood and a mouth that opens.
func _draw_placeholder(rect: Rect2, mood: String, open_mouth: bool) -> void:
	var u := rect.size.x / 240.0
	var at := func(x: float, y: float) -> Vector2: return rect.position + Vector2(x, y) * u
	draw_rect(rect, GREY_DARK)
	draw_rect(Rect2(at.call(30.0, 190.0), Vector2(180.0, 50.0) * u), GREY)  # shoulders
	draw_rect(Rect2(at.call(100.0, 150.0), Vector2(40.0, 44.0) * u), GREY)  # neck
	draw_circle(at.call(120.0, 100.0), 62.0 * u, GREY_LIGHT)  # head
	var tilt := {"neutral": 0.0, "worried": -8.0, "angry": 9.0}[mood] as float
	draw_line(at.call(78.0, 78.0 - tilt), at.call(108.0, 78.0 + tilt), GREY_DARK, 5.0 * u)
	draw_line(at.call(132.0, 78.0 + tilt), at.call(162.0, 78.0 - tilt), GREY_DARK, 5.0 * u)
	draw_circle(at.call(94.0, 96.0), 6.0 * u, GREY_DARK)
	draw_circle(at.call(146.0, 96.0), 6.0 * u, GREY_DARK)
	if open_mouth:
		draw_rect(Rect2(at.call(104.0, 128.0), Vector2(32.0, 16.0) * u), GREY_DARK)
	else:
		draw_line(at.call(104.0, 134.0), at.call(136.0, 134.0), GREY_DARK, 4.0 * u)
	draw_rect(rect, PANEL_FRAME, false, 2.0 * u)
