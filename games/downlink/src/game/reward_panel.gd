extends Control
## The Upgrade route's glass panel (DESIGN §16, §18): the room pauses and the player picks one of
## three run-only boosts with a click, the arrow keys and Enter, or the keys 1-3.

signal chosen(id: String)

const OPTION_SIZE := Vector2(118, 62)

var options: Array[String] = []

@onready var _choices: HBoxContainer = %Choices


func _ready() -> void:
	hide()


func is_open() -> bool:
	return visible


## Shows one button per entry of `offers`, each a Dictionary with id, name and text.
func open(offers: Array) -> void:
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	options.clear()
	for index in range(offers.size()):
		var offer: Dictionary = offers[index]
		options.append(offer["id"])
		_choices.add_child(_option_button(index, offer))
	var buttons := _choices.get_children()
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		button.focus_neighbor_left = button.get_path_to(buttons[index - 1])
		button.focus_neighbor_right = button.get_path_to(buttons[(index + 1) % buttons.size()])
	show()
	if not buttons.is_empty():
		(buttons[0] as Button).grab_focus()


func button(index: int) -> Button:
	return _choices.get_child(index)


func pick(index: int) -> void:
	if not visible or index < 0 or index >= options.size():
		return
	hide()
	chosen.emit(options[index])


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_9:
		get_viewport().set_input_as_handled()
		pick(key - KEY_1)


func _option_button(index: int, offer: Dictionary) -> Button:
	var option := Button.new()
	option.name = "Option%d" % (index + 1)
	option.custom_minimum_size = OPTION_SIZE
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.pressed.connect(pick.bind(index))
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 7)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.add_child(stack)
	var key := Label.new()
	key.text = str(index + 1)
	key.theme_type_variation = &"GlassDetail"
	stack.add_child(key)
	var title := Label.new()
	title.name = "Name"
	title.text = offer["name"]
	title.theme_type_variation = &"GlassHeading"
	stack.add_child(title)
	var detail := Label.new()
	detail.name = "Text"
	detail.text = offer["text"]
	detail.theme_type_variation = &"GlassDetail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(detail)
	for label: Label in [key, title, detail]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return option
