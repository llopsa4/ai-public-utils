extends CanvasLayer
## The radio-call screen (DESIGN §15): the game pauses, a portrait stands on each side, the
## speaker's name and the frequency show on top, and the line types out character by character.
##
## Accept (Space, Enter, A) finishes the line being typed, then moves to the next. Skip (Esc, B,
## Start) ends the call at once. Either way the game resumes and `finished` fires. A call that is
## skipped counts as played. `start()` takes a line to resume from, and `progress()` gives the
## line to save, so a save in the middle of a call can pick it up again (S11).

signal finished(call_id: String, skipped: bool)

const Controls := preload("res://src/player/controls.gd")
const Dialogue := preload("res://src/comms/dialogue_data.gd")
const HudStyle := preload("res://src/hud/hud_style.gd")

var data: RefCounted
var call_id := ""
var line_index := 0
var active := false

var _lines: Array = []
var _typed := 0.0
var _played: Dictionary = {}
var _was_paused := false
var _accept_down := false
var _skip_down := false
var _shade := ColorRect.new()
var _frequency := Label.new()
var _name := Label.new()
var _text := Label.new()
var _prompt := Label.new()
var _portraits: Dictionary = {}
var _plates: Dictionary = {}


## Finds the level's call screen, or adds one beside the main scene.
static func ensure(tree: SceneTree) -> Node:
	var found := tree.get_first_node_in_group("radio_call")
	if found != null:
		return found
	var screen: Node = (load("res://src/comms/radio_call.gd") as GDScript).new()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(screen)
	return screen


func _ready() -> void:
	Controls.register_defaults()
	add_to_group("radio_call")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	if data == null:
		data = Dialogue.load_file()
	_build()
	_set_visible(false)


func _build() -> void:
	var settings_shade: Array = data.setting("shade")
	_shade.color = Color(settings_shade[0], settings_shade[1], settings_shade[2], settings_shade[3])
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shade)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(root)

	for side: String in ["left", "right"]:
		var plate := PanelContainer.new()
		plate.add_theme_stylebox_override("panel", HudStyle.panel())
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var picture := TextureRect.new()
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.flip_h = side == "right"  # the art looks right, so the right-hand speaker is turned to face left
		plate.add_child(picture)
		root.add_child(plate)
		_portraits[side] = picture
		_plates[side] = plate

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", HudStyle.panel())
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 48)
	top.add_child(top_row)
	HudStyle.style_label(_name)
	HudStyle.style_label(_frequency)
	_name.add_theme_color_override("font_color", Color("#F0D8AA"))
	_frequency.add_theme_color_override("font_color", Color("#C7A572"))
	top_row.add_child(_name)
	top_row.add_child(_frequency)
	root.add_child(top)
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.offset_top = 28.0
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", HudStyle.panel())
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	box.add_child(column)
	HudStyle.style_label(_text)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	HudStyle.style_label(_prompt)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt.add_theme_font_size_override("font_size", 18)
	column.add_child(_prompt)
	root.add_child(box)
	box.anchor_left = 0.12
	box.anchor_right = 0.88
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_top = -(float(data.setting("panel_height")) + 40.0)
	box.offset_bottom = -40.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN

	root.resized.connect(_layout_portraits.bind(root))
	_layout_portraits.call_deferred(root)


func _layout_portraits(root: Control) -> void:
	var desired := 128.0 * float(data.setting("portrait_scale")) * maxf(root.size.y / 480.0, 1.0)
	var size := minf(desired, minf(root.size.x * 0.30, root.size.y * 0.49))
	for side: String in _plates:
		var plate: Control = _plates[side]
		plate.custom_minimum_size = Vector2(size, size)
		plate.size = Vector2(size, size)
		var edge := root.size.x * 0.06
		plate.position = Vector2(edge if side == "left" else root.size.x - edge - plate.size.x, root.size.y * 0.5 - size * 0.7)


## Starts a call, from `from_line` if it was interrupted. Returns false for an unknown call.
func start(id: String, from_line := 0) -> bool:
	if active or not data.has_call(id):
		return false
	call_id = id
	_lines = data.call_data(id).get("lines", [])
	if _lines.is_empty():
		return false
	line_index = clampi(from_line, 0, _lines.size() - 1)
	_frequency.text = str(data.call_data(id).get("frequency", ""))
	_accept_down = Input.is_action_pressed("ui_accept") or Input.is_action_pressed("interact")
	_skip_down = Input.is_action_pressed(Controls.PAUSE) or Input.is_action_pressed("ui_cancel")
	_was_paused = get_tree().paused
	get_tree().paused = true
	active = true
	_set_visible(true)
	_seat_speakers()
	_show_line()
	return true


func has_played(id: String) -> bool:
	return _played.has(id)


func mark_played(id: String) -> void:
	_played[id] = true


func played_calls() -> Array:
	return _played.keys()


func restore_played(ids: Array) -> void:
	_played.clear()
	for id in ids:
		_played[str(id)] = true


## The call and line to save: {} when no call is running.
func progress() -> Dictionary:
	return {"call": call_id, "line": line_index} if active else {}


func line_text() -> String:
	return str((_lines[line_index] as Dictionary).get("text", ""))


func typed_count() -> int:
	return mini(int(_typed), line_text().length())


func line_done() -> bool:
	return typed_count() >= line_text().length()


## Types out more of the line. `_process` feeds it real time, and tests feed it fixed steps.
func tick(delta: float) -> void:
	if not active or line_done():
		return
	_typed += delta * float(data.setting("chars_per_second"))
	_refresh_text()


func advance() -> void:
	if not active:
		return
	if not line_done():
		_typed = float(line_text().length())
		_refresh_text()
		return
	if line_index + 1 >= _lines.size():
		_end(false)
		return
	line_index += 1
	_show_line()


func skip() -> void:
	if active:
		_end(true)


func _process(delta: float) -> void:
	tick(delta)


func _input(event: InputEvent) -> void:
	if not active or event.is_echo():
		return
	var pressed := event.is_pressed()
	var escape: bool = event is InputEventKey and event.keycode == KEY_ESCAPE
	if event.is_action(Controls.PAUSE) or event.is_action("ui_cancel") or escape:
		var fresh := pressed and not _skip_down
		_skip_down = pressed
		if fresh:
			skip()
	elif event.is_action("ui_accept") or event.is_action("interact"):
		var fresh := pressed and not _accept_down
		_accept_down = pressed
		if fresh:
			advance()
	elif event is InputEventMouseButton and pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance()
	else:
		return
	# Release events also reset the menu's confirm state.
	if pressed:
		get_viewport().set_input_as_handled()


func _end(skipped: bool) -> void:
	active = false
	_played[call_id] = true
	_set_visible(false)
	get_tree().paused = _was_paused
	finished.emit(call_id, skipped)


func _show_line() -> void:
	_typed = 0.0
	var line: Dictionary = _lines[line_index]
	var who := str(line.get("speaker", ""))
	var info: Dictionary = data.speaker(who)
	_name.text = str(info.get("name", who))
	var dim := float(data.setting("dim"))
	for side: String in _plates:
		var speaking: bool = side == str(info.get("side", "left"))
		var picture: TextureRect = _portraits[side]
		(_plates[side] as Control).modulate = Color(1, 1, 1, 1) if speaking else Color(dim, dim, dim, 1)
		if speaking:
			picture.texture = load(data.portrait_path(who, str(line.get("emotion", "neutral")))) as Texture2D
	_refresh_text()


## Puts each speaker's neutral portrait on their side, so the listener is on screen from line one.
func _seat_speakers() -> void:
	for line: Dictionary in _lines:
		var who := str(line.get("speaker", ""))
		var side := str(data.speaker(who).get("side", "left"))
		var picture: TextureRect = _portraits[side]
		if picture.get_meta("seated", "") != who:
			picture.set_meta("seated", who)
			picture.texture = load(data.portrait_path(who, "neutral")) as Texture2D


func _refresh_text() -> void:
	_text.text = line_text().substr(0, typed_count())
	var action := "Next" if line_done() else "Finish line"
	_prompt.text = "%s   %s      B / Menu / Esc   Skip" % [Controls.interact_label(), action]


func _set_visible(shown: bool) -> void:
	_shade.visible = shown
