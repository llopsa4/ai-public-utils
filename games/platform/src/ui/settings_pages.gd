class_name SettingsPages
extends RefCounted
## The settings screens (P16, DESIGN §13), added to a MenuScreen by `build`: a list page (`PAGE`)
## with Video, Audio, Controls and Gameplay pages under it. Rows read and write `Settings` (P12) and
## `Controls` (P14) directly, and every change saves itself. The controls page lists
## `Controls.ACTIONS` with two keyboard slots and one pad button each; Enter on a cell starts the
## `Rebinder` (Esc or pad Start cancels), Delete clears a keyboard slot. With `in_game` (the pause
## menu's copy) the Gameplay page also changes the difficulty of the game being played (DESIGN §15);
## on the title it only says where difficulty is chosen, since it belongs to a save slot.

const PAGE := "settings"
const VIDEO_PAGE := "settings_video"
const AUDIO_PAGE := "settings_audio"
const CONTROLS_PAGE := "settings_controls"
const GAMEPLAY_PAGE := "settings_gameplay"

const ACTION_NAMES := {
	Controls.MOVE_LEFT: "Move left",
	Controls.MOVE_RIGHT: "Move right",
	Controls.AIM_UP: "Aim up",
	Controls.AIM_DOWN: "Aim down",
	Controls.JUMP: "Jump",
	Controls.DODGE: "Dodge",
	Controls.FIRE: "Fire",
	Controls.MELEE: "Melee",
	Controls.RELOAD: "Reload",
	Controls.INTERACT: "Rest at an aid station",
	Controls.MAP: "Map",
}
const CELL_WIDTH := 150.0
const NAME_WIDTH := 200.0
const ROW_FONT := 20
const EMPTY_KEY := "—"

var menu: MenuScreen
var rebinder: Rebinder
## Set before `build`: a game is being played, so its difficulty can be changed here.
var in_game := false
## The Gameplay page's difficulty row (null on the title).
var difficulty: ChoiceRow

var _refreshers: Array[Callable] = []
var _cells := {}  # Button -> [action, Controls.Kind, slot]
var _status: Label


func build(screen: MenuScreen) -> void:
	menu = screen
	_build_list()
	_build_video()
	_build_audio()
	_build_controls()
	_build_gameplay()


## Names of every page this adds, list first.
static func page_names() -> Array[String]:
	return [PAGE, VIDEO_PAGE, AUDIO_PAGE, CONTROLS_PAGE, GAMEPLAY_PAGE]


func _build_list() -> void:
	var col := menu.make_page(PAGE, "Settings")
	var video := menu.add_button(col, "Video", menu.go.bind(VIDEO_PAGE))
	menu.add_button(col, "Audio", menu.go.bind(AUDIO_PAGE))
	menu.add_button(col, "Controls", menu.go.bind(CONTROLS_PAGE))
	menu.add_button(col, "Gameplay", menu.go.bind(GAMEPLAY_PAGE))
	menu.add_button(col, "Back", menu.back)
	menu.set_page_hooks(PAGE, video)


func _build_video() -> void:
	var col := menu.make_page(VIDEO_PAGE, "Video")
	var fullscreen := _toggle(col, "Fullscreen", Settings.VIDEO, "fullscreen")
	var sizes: Array[String] = []
	for r in Settings.resolutions():
		sizes.append("%d × %d" % [r.x, r.y])
	var size_row := ChoiceRow.new().setup("Window size", sizes)
	col.add_child(size_row)
	size_row.changed.connect(func(i: int) -> void:
		var r := Settings.resolutions()[i]
		Settings.set_value(Settings.VIDEO, "resolution", [r.x, r.y]))
	_refreshers.append(func() -> void: size_row.set_index(Settings.resolutions().find(Settings.resolution()), false))
	_toggle(col, "Vertical sync", Settings.VIDEO, "vsync")
	var aa_keys: Array = Settings.ANTIALIASING.keys()
	var aa_row := ChoiceRow.new().setup("Edge smoothing", ["Off", "2×", "4×"])
	col.add_child(aa_row)
	aa_row.changed.connect(func(i: int) -> void: Settings.set_value(Settings.VIDEO, "antialiasing", aa_keys[i]))
	_refreshers.append(func() -> void: aa_row.set_index(aa_keys.find(Settings.antialiasing()), false))
	var detail_row := ChoiceRow.new().setup("Model detail", ["Standard", "High"])
	col.add_child(detail_row)
	detail_row.changed.connect(func(i: int) -> void:
		Settings.set_value(Settings.VIDEO, "model_detail", ModelDetail.CHOICES[i]))
	_refreshers.append(func() -> void:
		detail_row.set_index(ModelDetail.CHOICES.find(Settings.model_detail()), false))
	menu.add_note(col, "Fullscreen uses the desktop's size; the window size applies when windowed. Edge smoothing removes jagged outlines; lower it, or the model detail, if the game stutters.")
	_reset_and_back(col, Settings.VIDEO)
	menu.set_page_hooks(VIDEO_PAGE, fullscreen, refresh)


func _build_audio() -> void:
	var col := menu.make_page(AUDIO_PAGE, "Audio")
	var master := _volume(col, "Master volume", "master")
	_volume(col, "Music volume", "music")
	_volume(col, "Effects volume", "effects")
	menu.add_note(col, "There is no sound in the game yet; these are ready for it.")
	_reset_and_back(col, Settings.AUDIO)
	menu.set_page_hooks(AUDIO_PAGE, master, refresh)


func _build_gameplay() -> void:
	var col := menu.make_page(GAMEPLAY_PAGE, "Gameplay")
	if in_game:
		difficulty = difficulty_row(col)
	var shake := _toggle(col, "Screen shake", Settings.GAMEPLAY, "screen_shake")
	_toggle(col, "Hitstop", Settings.GAMEPLAY, "hitstop")
	menu.add_note(col, "Hitstop is the brief freeze when a shot or strike lands. Screen shake nudges the picture when you hit or are hurt.")
	if not in_game:
		menu.add_note(col, "Difficulty belongs to each save slot: pick it when a new game starts, and change it from the pause menu or its Settings.")
	_reset_and_back(col, Settings.GAMEPLAY)
	menu.set_page_hooks(GAMEPLAY_PAGE, difficulty if difficulty != null else shake, refresh)


## A Story / Normal / Hard row that changes `Difficulty` at once, with a note describing the choice.
## The pause menu uses it too.
func difficulty_row(col: Control) -> ChoiceRow:
	var names: Array[String] = []
	for p in Difficulty.PRESETS:
		names.append(Difficulty.display_name(p))
	var row := ChoiceRow.new().setup("Difficulty", names, Difficulty.PRESETS.find(Difficulty.current))
	col.add_child(row)
	var note := menu.add_note(col, Difficulty.about())
	row.changed.connect(func(i: int) -> void:
		Difficulty.set_preset(Difficulty.PRESETS[i])
		note.text = Difficulty.about())
	_refreshers.append(func() -> void:
		row.set_index(Difficulty.PRESETS.find(Difficulty.current), false)
		note.text = Difficulty.about())
	return row


func _build_controls() -> void:
	var col := menu.make_page(CONTROLS_PAGE, "Controls", MenuScreen.Place.CENTER, 700.0)
	# Eleven rows must fit in 720 lines with the panel edges showing.
	col.add_theme_constant_override("separation", 2)
	rebinder = Rebinder.new()
	rebinder.finished.connect(_on_bound)
	rebinder.cancelled.connect(_on_cancelled)
	menu.add_child(rebinder)

	var head := HBoxContainer.new()
	col.add_child(head)
	for title: String in ["", "Key", "Second key", "Gamepad"]:
		var label := Label.new()
		label.text = title
		label.custom_minimum_size.x = NAME_WIDTH if title == "" else CELL_WIDTH
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", ROW_FONT)
		label.add_theme_color_override("font_color", Color(0.62, 0.61, 0.58))
		head.add_child(label)
	var first: Button
	for action in Controls.ACTIONS:
		var row := HBoxContainer.new()
		col.add_child(row)
		var name_label := Label.new()
		name_label.text = ACTION_NAMES[action]
		name_label.custom_minimum_size.x = NAME_WIDTH
		name_label.add_theme_font_size_override("font_size", ROW_FONT)
		row.add_child(name_label)
		for slot in Controls.KEY_SLOTS:
			var cell := _cell(row, action, Controls.Kind.KEYBOARD, slot)
			first = first if first != null else cell
		_cell(row, action, Controls.Kind.PAD, 0)
	_status = menu.add_note(col, "Enter changes a binding · Delete clears a key · Esc cancels", ROW_FONT - 2)
	var buttons := HBoxContainer.new()
	col.add_child(buttons)
	menu.add_button(buttons, "Reset keyboard", func() -> void:
		Controls.reset(true, false)
		_set_status("Keyboard bindings reset.")
		refresh())
	menu.add_button(buttons, "Reset gamepad", func() -> void:
		Controls.reset(false, true)
		_set_status("Gamepad bindings reset.")
		refresh())
	menu.add_button(buttons, "Back", menu.back)
	menu.set_page_hooks(CONTROLS_PAGE, first, refresh)


## Re-reads every row from the stored settings and bindings.
func refresh() -> void:
	for r in _refreshers:
		r.call()
	for cell: Button in _cells:
		_refresh_cell(cell)


# --- Rows --------------------------------------------------------------------------------------

func _toggle(col: Control, label: String, section: String, key: String) -> ChoiceRow:
	var row := ChoiceRow.new().setup(label, ["Off", "On"])
	col.add_child(row)
	row.changed.connect(func(i: int) -> void: Settings.set_value(section, key, i == 1))
	_refreshers.append(func() -> void: row.set_index(1 if Settings.get_value(section, key) else 0, false))
	return row


func _volume(col: Control, label: String, key: String) -> ChoiceRow:
	var steps: Array[String] = []
	for i in 11:
		steps.append("%d%%" % (i * 10))
	var row := ChoiceRow.new().setup(label, steps)
	col.add_child(row)
	row.changed.connect(func(i: int) -> void: Settings.set_value(Settings.AUDIO, key, i / 10.0))
	_refreshers.append(func() -> void: row.set_index(roundi(Settings.volume(key) * 10.0), false))
	return row


func _reset_and_back(col: Control, section: String) -> void:
	menu.add_button(col, "Reset to defaults", func() -> void:
		Settings.reset(section)
		refresh())
	menu.add_button(col, "Back", menu.back)


func _cell(row: Control, action: String, kind: Controls.Kind, slot: int) -> Button:
	var cell := Button.new()
	cell.custom_minimum_size.x = CELL_WIDTH
	cell.add_theme_font_size_override("font_size", ROW_FONT)
	cell.pressed.connect(_listen.bind(cell))
	cell.gui_input.connect(_cell_input.bind(cell))
	row.add_child(cell)
	_cells[cell] = [action, kind, slot]
	_refresh_cell(cell)
	return cell


func _refresh_cell(cell: Button) -> void:
	var info: Array = _cells[cell]
	var text: String
	if info[1] == Controls.Kind.KEYBOARD:
		text = Controls.key_label(info[0], info[2])
	else:
		text = Controls.button_label(info[0])
	cell.text = text if text != "" else EMPTY_KEY


func _listen(cell: Button) -> void:
	if rebinder.is_listening():
		return
	var info: Array = _cells[cell]
	cell.text = "Press a key…" if info[1] == Controls.Kind.KEYBOARD else "Press a button…"
	_set_status("Binding “%s”. Esc or Start cancels." % ACTION_NAMES[info[0]])
	rebinder.start(info[0], info[1], info[2])


func _cell_input(event: InputEvent, cell: Button) -> void:
	if rebinder.is_listening() or not event is InputEventKey or not event.pressed or event.echo:
		return
	var info: Array = _cells[cell]
	if info[1] != Controls.Kind.KEYBOARD or not event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		return
	cell.accept_event()
	match Controls.clear_key(info[0], info[2]):
		Controls.Result.BOUND:
			_set_status("Key cleared.")
		Controls.Result.REFUSED:
			_set_status("An action keeps at least one key.")
	_refresh_cell(cell)


func _on_bound(_action: String, _kind: Controls.Kind, result: Controls.Result) -> void:
	match result:
		Controls.Result.BOUND:
			_set_status("Bound.")
		Controls.Result.SWAPPED:
			_set_status("Swapped with the action that had it.")
		Controls.Result.REFUSED:
			_set_status("That would leave another action without a key.")
		Controls.Result.RESERVED:
			_set_status("Esc and Start are reserved.")
		_:
			_set_status("Unchanged.")
	refresh()


func _on_cancelled(_action: String, _kind: Controls.Kind) -> void:
	_set_status("Cancelled.")
	refresh()


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text
