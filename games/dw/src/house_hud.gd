extends CanvasLayer

signal command(action: String)

const Sim = preload("res://src/house_sim.gd")
const ACCENT := Color("#e0c58c")
const TEXT := Color("#e7e5d6")
const MUTED := Color("#b5bbab")
const BUTTONS := {
	"stance": "C  Stance", "takedown": "F  Takedown", "lure": "L  Lure",
	"pistol": "1  Pistol", "club": "2  Club", "pause": "Space  Pause",
}

var confirming := false
var _root := Control.new()
var _objectives: Label
var _hint: Label
var _dialog: PanelContainer
var _dialog_line: Label
var _speaker: Label
var _portrait := TextureRect.new()
var _controls: PanelContainer
var _squad: PanelContainer
var _result: PanelContainer
var _result_title: Label
var _retry: PanelContainer
var _drag := Panel.new()
var _buttons: Dictionary = {}
var _portraits: Dictionary = {}
var _typed_at := 0.0
var _message_until := 0
var _state_signature := ""


func _ready() -> void:
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme()
	add_child(_root)
	var objective_panel := _panel(Vector4(20, 20, 363, 104), Vector2.ZERO)
	var header := _column(objective_panel, 5)
	header.add_child(_label("THE HOUSE IN THE WOODS", 18, ACCENT))
	_objectives = _label("", 15, TEXT)
	header.add_child(_objectives)
	_squad = _panel(Vector4(-292, 20, -20, 104), Vector2(1, 0))
	var squad_row := HBoxContainer.new()
	squad_row.add_theme_constant_override("separation", 10)
	_squad.add_child(squad_row)
	for id in ["fighter", "scout"]:
		var button := _button("", id)
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(114, 39)
		_buttons[id] = button
		squad_row.add_child(button)
	_controls = _panel(Vector4(20, -119, 744, -20), Vector2(0, 1))
	var action_lines := _column(_controls, 7)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	action_lines.add_child(actions)
	for id: String in BUTTONS:
		var button := _button(BUTTONS[id], id)
		button.toggle_mode = id != "stance"
		_buttons[id] = button
		actions.add_child(button)
	_hint = _label("", 15, MUTED)
	action_lines.add_child(_hint)
	var retry_panel := _panel(Vector4(-122, -63, -20, -20), Vector2.ONE)
	retry_panel.add_child(_button("R  Retry", "retry"))
	_dialog = _panel(Vector4(-390, -162, 390, -22), Vector2(0.5, 1))
	var dialogue_row := HBoxContainer.new()
	dialogue_row.add_theme_constant_override("separation", 14)
	_dialog.add_child(dialogue_row)
	_portrait.custom_minimum_size = Vector2(106, 106)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue_row.add_child(_portrait)
	var text := _column(dialogue_row, 4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker = _label("", 18, ACCENT)
	text.add_child(_speaker)
	_dialog_line = _label("", 19, TEXT)
	_dialog_line.custom_minimum_size.y = 55
	_dialog_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(_dialog_line)
	var advance := _button("Continue  ↵", "advance")
	advance.size_flags_horizontal = Control.SIZE_SHRINK_END
	text.add_child(advance)
	_dialog.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			command.emit("advance")
	)
	_result = _panel(Vector4(-168, -58, 168, 58), Vector2(0.5, 0.5))
	var results := _column(_result, 9)
	_result_title = _label("", 21, ACCENT)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	results.add_child(_result_title)
	results.add_child(_button("Retry encounter", "confirm"))
	_result.hide()
	_retry = _panel(Vector4(-168, -58, 168, 58), Vector2(0.5, 0.5))
	var confirmation := _column(_retry, 9)
	confirmation.add_child(_label("Restart the encounter?", 20, ACCENT))
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 10)
	confirmation.add_child(options)
	options.add_child(_button("Restart", "confirm"))
	options.add_child(_button("Cancel", "cancel"))
	_retry.hide()
	_drag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag.add_theme_stylebox_override("panel", _style(Color(0.8, 0.75, 0.43, 0.12), ACCENT, 0))
	_root.add_child(_drag)
	_drag.hide()


func _process(delta: float) -> void:
	if _dialog.visible and _dialog_line.visible_ratio < 1:
		_typed_at += delta * 60.0
		_dialog_line.visible_characters = int(_typed_at)


func update_state(sim: Sim, selected: Array[String], pending: String, paused: bool) -> void:
	var cass: Dictionary = sim.actors.fighter
	var eli: Dictionary = sim.actors.scout
	var signature := "%s%s%s%s%s%s%s%s%s%s" % [
		cass.hp, eli.hp, cass.stance, eli.stance, eli.weapon, selected, sim.ammo, sim.status, pending, paused,
	]
	var opened := 0
	var remaining := 0
	for crate: Dictionary in sim.crates.values():
		opened += int(crate.open)
	for zombie in sim.zombies:
		remaining += int(zombie.hp > 0)
	signature += "/%d/%d" % [opened, remaining]
	if signature != _state_signature or (_message_until != 0 and Time.get_ticks_msec() >= _message_until):
		_state_signature = signature
		_objectives.text = "Zombies  %d     Crates  %d/%d     Ammo  %d" % [remaining, opened, sim.crates.size(), sim.ammo]
		_buttons.fighter.text = "F1  Cass   %d" % cass.hp
		_buttons.scout.text = "F2  Eli   %d" % eli.hp
		_buttons.fighter.set_pressed_no_signal(selected.has("fighter"))
		_buttons.scout.set_pressed_no_signal(selected.has("scout"))
		_buttons.takedown.disabled = not selected.has("fighter")
		_buttons.lure.disabled = not selected.has("scout")
		_buttons.pistol.disabled = not selected.has("scout")
		_buttons.club.disabled = not selected.has("scout")
		_buttons.pistol.set_pressed_no_signal(eli.weapon == "pistol" and selected.has("scout"))
		_buttons.club.set_pressed_no_signal(eli.weapon == "club" and selected.has("scout"))
		_buttons.takedown.set_pressed_no_signal(pending == "takedown")
		_buttons.lure.set_pressed_no_signal(pending == "lure")
		_buttons.pause.set_pressed_no_signal(paused)
		if Time.get_ticks_msec() >= _message_until:
			_message_until = 0
			_hint.text = _status_line(sim, selected, pending, paused)


func _status_line(sim: Sim, selected: Array[String], pending: String, paused: bool) -> String:
	if pending == "lure":
		return "Choose where Eli should throw the lure."
	if pending == "takedown":
		return "Choose a zombie for Cass to take down."
	if paused:
		return "Paused"
	var stances: PackedStringArray = []
	for id in selected:
		var name := "Cass" if id == "fighter" else "Eli"
		stances.append("%s · %s" % [name, str(sim.actors[id].stance).capitalize()])
	return "   /   ".join(stances) + "     •     Click to move or interact"


func message(text: String) -> void:
	_hint.text = text
	_message_until = Time.get_ticks_msec() + 1800


func show_dialogue(line: Dictionary) -> void:
	_dialog.visible = not line.is_empty()
	_controls.visible = line.is_empty()
	_squad.visible = line.is_empty()
	if line.is_empty():
		return
	var kind := "fighter" if line.speaker == "Cass" else "scout"
	var key := "%s_%s" % [kind, line.mood]
	if not _portraits.has(key):
		_portraits[key] = load("res://art/portraits/portrait_" + key + ".png")
	_portrait.texture = _portraits[key]
	_speaker.text = line.speaker
	_typed_at = 0.0
	_dialog_line.text = line.text
	_dialog_line.visible_characters = 0


func finish_typing() -> bool:
	if _dialog_line.visible_ratio >= 1:
		return false
	_dialog_line.visible_characters = -1
	return true


func show_result(status: String) -> void:
	_result.visible = status != "" and not confirming
	_result_title.text = "Encounter cleared" if status == "cleared" else "A survivor fell"


func open_retry() -> void:
	confirming = true
	_retry.show()
	_result.hide()


func close_retry() -> void:
	confirming = false
	_retry.hide()


func show_drag(area: Rect2) -> void:
	_drag.position = area.position
	_drag.size = area.size
	_drag.visible = area.has_area()


func _panel(edges: Vector4, anchor: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	_root.add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = edges.x
	panel.offset_top = edges.y
	panel.offset_right = edges.z
	panel.offset_bottom = edges.w
	return panel


func _column(parent: Node, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, action: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func() -> void:
		_state_signature = ""
		command.emit(action)
	)
	return button


func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	theme.set_stylebox("panel", "PanelContainer", _style(Color("#202a24ec"), Color("#65705b"), 11))
	theme.set_stylebox("normal", "Button", _style(Color("#354139"), Color("#606f5b"), 7))
	theme.set_stylebox("pressed", "Button", _style(Color("#56543a"), ACCENT, 7))
	theme.set_stylebox("hover", "Button", _style(Color("#495746"), ACCENT, 7))
	theme.set_stylebox("disabled", "Button", _style(Color("#2a342c"), Color("#435247"), 7))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", ACCENT)
	theme.set_color("font_disabled_color", "Button", Color("#7d887c"))
	return theme


func _style(bg: Color, edge: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_top = margin
	style.content_margin_bottom = margin
	style.content_margin_left = margin + 2
	style.content_margin_right = margin + 2
	return style
