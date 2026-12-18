class_name ChoiceRow
extends Button
## One settings row that picks from a short list: "Fullscreen    ‹ On ›". Left and right (arrows,
## d-pad, stick) step through the choices and stop at the ends; Enter or pad A steps forward and
## wraps, so a toggle flips with one press. `changed` carries the new index.

signal changed(index: int)

var label := ""
var choices: Array[String] = []
var index := 0


func setup(row_label: String, options: Array[String], start := 0) -> ChoiceRow:
	label = row_label
	choices = options
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	set_index(start, false)
	return self


## Moves to a choice (clamped); `notify` false for refreshing from the stored value.
func set_index(i: int, notify := true) -> void:
	if choices.is_empty():
		return
	var clamped := clampi(i, 0, choices.size() - 1)
	var moved := clamped != index
	index = clamped
	text = "%s     ‹ %s ›" % [label, choices[index]]
	if notify and moved:
		Sfx.emit(self, "menu_move")
		changed.emit(index)


func current_choice() -> String:
	return choices[index] if not choices.is_empty() else ""


func _pressed() -> void:
	if choices.size() > 1:
		set_index((index + 1) % choices.size())


func _gui_input(event: InputEvent) -> void:
	if not has_focus():
		return
	var exact_direction := event is InputEventJoypadMotion
	if event.is_action_pressed("ui_left", true, exact_direction):
		set_index(index - 1)
		accept_event()
	elif event.is_action_pressed("ui_right", true, exact_direction):
		set_index(index + 1)
		accept_event()
