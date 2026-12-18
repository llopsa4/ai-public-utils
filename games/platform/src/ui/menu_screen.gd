class_name MenuScreen
extends CanvasLayer
## Base of the title and pause screens (P16, DESIGN §13): named pages, each a translucent panel of
## text buttons in the menu theme (`art/ui/menu_theme.tres`), a back stack, and keyboard and pad
## navigation through Godot's `ui_*` actions (arrows, d-pad and stick move; Enter or pad A confirm;
## Esc or pad B go back). Only the current page is shown. A subclass builds its pages in `_ready`
## (after `super()`) and decides what Back does on its first page (`_on_cancel`).

const THEME := preload("res://art/ui/menu_theme.tres")
const TITLE_VARIATION := &"MenuTitle"

## Page placements for `make_page`.
enum Place { CENTER, LEFT }

## The page names, in the order they were added.
var pages: Array[String] = []
## The page being shown, "" before the first.
var current := ""

var _root: Control
var _panels := {}   # name -> PanelContainer
var _focus := {}    # name -> Control that gets focus when the page is shown
var _on_show := {}  # name -> Callable run before the page is shown
var _stack: Array[String] = []
var _remembered := {}  # name -> the control that had the focus when the page was left


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_pad_events()


## Add the pad events missing from Godot's built-in UI actions.
static func ensure_pad_events() -> void:
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var has_pad := false
		for e in InputMap.action_get_events(pair[0]):
			has_pad = has_pad or (e is InputEventJoypadButton and e.button_index == pair[1])
		if not has_pad:
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = pair[1] as JoyButton
			InputMap.action_add_event(pair[0], button)
	for direction: Array in [
		["ui_left", JOY_AXIS_LEFT_X, -1.0], ["ui_right", JOY_AXIS_LEFT_X, 1.0],
		["ui_up", JOY_AXIS_LEFT_Y, -1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0],
	]:
		var motion := InputEventJoypadMotion.new()
		motion.device = -1
		motion.axis = direction[1] as JoyAxis
		motion.axis_value = direction[2]
		if not InputMap.action_has_event(direction[0], motion):
			InputMap.action_add_event(direction[0], motion)


func _ready() -> void:
	Sfx.of(self)
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


## A new page: returns the column its content goes into. The first control added to `focus_on` (or
## the first focusable one) gets the focus when the page opens.
func make_page(page_name: String, heading: String, place := Place.CENTER, min_width := 420.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = page_name
	panel.visible = false
	panel.custom_minimum_size.x = min_width
	if place == Place.LEFT:
		panel.anchor_left = 0.0
		panel.anchor_right = 0.0
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = 96.0
		panel.offset_right = 96.0
		panel.grow_horizontal = Control.GROW_DIRECTION_END
	else:
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	panel.add_child(column)
	if heading != "":
		var label := Label.new()
		label.text = heading
		label.theme_type_variation = TITLE_VARIATION
		column.add_child(label)
	_root.add_child(panel)
	_panels[page_name] = panel
	pages.append(page_name)
	return column


## A left-aligned text button in `column`.
func add_button(column: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void: Sfx.emit(self, "menu_confirm"))
	button.pressed.connect(action)
	column.add_child(button)
	return button


func add_note(column: Control, text: String, size := 18) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.62, 0.61, 0.58))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)
	return label


## Which control takes the focus when the page opens, and what to run just before it is shown.
func set_page_hooks(page_name: String, focus: Control, on_show := Callable()) -> void:
	_focus[page_name] = focus
	if on_show.is_valid():
		_on_show[page_name] = on_show


## Opens a page on top of the current one (Back returns to it).
func go(page_name: String) -> void:
	if not _panels.has(page_name):
		return
	_remember_current()
	_stack.append(page_name)
	_show(page_name)


## Starts the stack afresh at one page.
func go_root(page_name: String) -> void:
	_stack.clear()
	go(page_name)


## Back one page; false when there is none to go back to.
func back() -> bool:
	if _stack.size() < 2:
		return false
	_stack.pop_back()
	_show(_stack[-1], true)
	return true


## The panel of a page (tests walk its controls).
func panel(page_name: String) -> Control:
	return _panels.get(page_name)


## How many pages deep the player is (1 on the first page).
func depth() -> int:
	return _stack.size()


func hide_pages() -> void:
	_remember_current()
	for p: PanelContainer in _panels.values():
		p.visible = false
	current = ""


## Shows the current page again (after something covered the screen), focus where it was.
func reshow() -> void:
	if not _stack.is_empty():
		_show(_stack[-1], true)


## The focused control, if it is on this screen.
func focused() -> Control:
	var holder := _root.get_viewport().gui_get_focus_owner() if _root.is_inside_tree() else null
	return holder if holder != null and _root.is_ancestor_of(holder) else null


func _remember_current() -> void:
	var held := focused()
	if current != "" and held != null:
		_remembered[current] = held


## `restore`: come back to the control that was focused when the page was left.
func _show(page_name: String, restore := false) -> void:
	for p: PanelContainer in _panels.values():
		p.visible = false
	if _on_show.has(page_name):
		_on_show[page_name].call()
	var panel: PanelContainer = _panels[page_name]
	panel.visible = true
	current = page_name
	var target: Control = _focus.get(page_name)
	if restore and is_instance_valid(_remembered.get(page_name)):
		target = _remembered[page_name]
	if target == null or not target.is_visible_in_tree() or target.focus_mode == Control.FOCUS_NONE:
		target = _first_focusable(panel)
	if target != null:
		target.grab_focus.call_deferred()


func _first_focusable(node: Node) -> Control:
	for child in node.get_children():
		if child is Control and child.visible:
			if child.focus_mode == Control.FOCUS_ALL and not (child is BaseButton and child.disabled):
				return child
			var inner := _first_focusable(child)
			if inner != null:
				return inner
	return null


func _input(event: InputEvent) -> void:
	if current != "" and (event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true)):
		Sfx.emit(self, "menu_move")


func _unhandled_input(event: InputEvent) -> void:
	if current == "" or event.is_echo() or not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	Sfx.emit(self, "menu_back")
	if not back():
		_on_cancel()


## What Back does on the first page; nothing by default.
func _on_cancel() -> void:
	pass
