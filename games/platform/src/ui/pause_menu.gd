class_name PauseMenu
extends MenuScreen
## The pause menu (P16, DESIGN §13): Esc or pad Start stops the game and shows Resume, Map, Settings,
## Difficulty (a row that applies at once, DESIGN §15) and Quit to title (which autosaves first). Esc, Start or pad B go back a page, and resume from the
## first page. While the map is open over the menu, the menu hides and the map keeps Esc/Start/B for
## itself; closing the map shows the menu again. `auto_change` false keeps the scene change out
## (headless tests listen to `quit_to_title` instead).

signal opened
signal closed
signal quit_to_title

const PAGE := "pause"

var keeper: SaveKeeper
var map_view: MapView
var auto_change := true
var settings: SettingsPages
var difficulty: ChoiceRow

var _active := false
var _was_paused := false
var _dim: ColorRect


## `save_keeper` is the slot being played (null when nothing is saved); `map` is null in a level
## without rooms.
func setup(save_keeper: SaveKeeper, map: MapView) -> void:
	keeper = save_keeper
	map_view = map


func _ready() -> void:
	super()
	layer = 30
	_dim = ColorRect.new()
	_dim.color = Color(0.0, 0.0, 0.02, 0.6)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	_root.add_child(_dim)
	var col := make_page(PAGE, "Paused", Place.CENTER, 380.0)
	var resume_button := add_button(col, "Resume", resume)
	if map_view != null:
		add_button(col, "Map", map_view.open)
		map_view.opened.connect(_on_map_opened)
		map_view.closed.connect(_on_map_closed)
	add_button(col, "Settings", go.bind(SettingsPages.PAGE))
	settings = SettingsPages.new()
	settings.in_game = true
	settings.menu = self
	difficulty = settings.difficulty_row(col)
	add_button(col, "Quit to title", _quit_to_title)
	set_page_hooks(PAGE, resume_button, settings.refresh)
	settings.build(self)


func is_open() -> bool:
	return _active


func open() -> void:
	if _active or (map_view != null and map_view.is_open()):
		return
	_active = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	_dim.visible = true
	go_root(PAGE)
	opened.emit()


func resume() -> void:
	if not _active:
		return
	_active = false
	hide_pages()
	_dim.visible = false
	get_tree().paused = _was_paused
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var pause_press := _is_pause_press(event)
	if not _active:
		if pause_press:
			get_viewport().set_input_as_handled()
			open()
		return
	if pause_press or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not back():
			resume()


func _is_pause_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)
	return event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START


func _on_map_opened() -> void:
	if _active:
		hide_pages()
		_dim.visible = false


func _on_map_closed() -> void:
	if _active:
		_dim.visible = true
		reshow()


func _quit_to_title() -> void:
	if keeper != null:
		keeper.save_now()
	resume()
	SaveSlots.selected = 0
	quit_to_title.emit()
	if auto_change:
		get_tree().change_scene_to_file(Title.SCENE)
