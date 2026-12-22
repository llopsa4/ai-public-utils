extends Control
## The Fabricator's glass panel (DESIGN §19, D42), in the reward panel's style. It opens when the drone
## enters the Fabricator's zone and pauses the base, which holds the drone still. Per track it shows the
## name, the effect, three rank pips, the next rank's cost and a Buy button, greyed when the Salvage is
## short and reading MAX once the track is full. Each purchase goes through RunState.buy_rank, which
## saves. Esc or Close shuts it (it takes Esc in `_input`, so the pause menu never sees the key); the
## owner (BaseFlow) then nudges the drone out of the zone. The keys 1-4 buy the tracks in order.

signal closed
signal bought(track_id: String)

const Console := preload("res://art/ui/console.gd")
const PIP_SIZE := Vector2(9, 9)
const BUY_SIZE := Vector2(76, 24)
const COST_WIDTH := 30
const KEY_WIDTH := 10

## Per track id: {"row", "buy", "cost", "pips"}.
var rows := {}

@onready var _tracks: VBoxContainer = %Tracks
@onready var _salvage: Label = %Salvage
@onready var _close: Button = %Close
@onready var _hint: Label = %Hint
@onready var _run: Node = get_node("/root/RunState")


func _ready() -> void:
	hide()
	_close.pressed.connect(close)
	var index := 0
	for id: String in _run.fabricator_tracks():
		index += 1
		_add_row(index, id)
	_hint.text = "Permanent.  Click, or press 1-%d to buy.  Esc closes." % index
	_run.salvage_changed.connect(_on_salvage_changed)


func is_open() -> bool:
	return visible


## Shows the panel and pauses the game behind it. False when it is already open.
func open() -> bool:
	if visible:
		return false
	refresh()
	show()
	get_tree().paused = true
	_focus_best()
	return true


## Hides the panel and lets the base run again.
func close() -> void:
	if not visible:
		return
	hide()
	get_tree().paused = false
	closed.emit()


## Buys the next rank of a track. True when it was bought.
func buy(id: String) -> bool:
	if not visible or not _run.buy_rank(id):
		return false
	refresh()
	_focus_best()
	bought.emit(id)
	return true


## Redraws the Salvage line and every track from the run state.
func refresh() -> void:
	_salvage.text = "Salvage %d" % _run.salvage
	for id: String in rows:
		var row: Dictionary = rows[id]
		var rank: int = _run.fabricator_rank(id)
		var cost: int = _run.fabricator_cost(id)
		var buy_button: Button = row["buy"]
		buy_button.text = "MAX" if cost < 0 else "Buy rank %d" % (rank + 1)
		buy_button.disabled = not _run.can_buy_rank(id)
		(row["cost"] as Label).text = "" if cost < 0 else str(cost)
		var pips: Array = row["pips"]
		for pip_index in pips.size():
			(pips[pip_index] as ColorRect).color = Console.TEAL if pip_index < rank else Console.RULE


## The Salvage line as shown.
func salvage_text() -> String:
	return _salvage.text


## The Buy button of a track, for tests and focus.
func buy_button(id: String) -> Button:
	return rows[id]["buy"]


func close_button() -> Button:
	return _close


func _input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
		return
	if event is InputEventKey:
		var number: int = (event as InputEventKey).physical_keycode - KEY_1
		var ids: Array[String] = _run.fabricator_tracks()
		if number >= 0 and number < ids.size():
			get_viewport().set_input_as_handled()
			buy(ids[number])


func _on_salvage_changed(_total: int, _gained: int) -> void:
	if visible:
		refresh()


## Focus the first Buy button that can be pressed, else Close, so the keyboard always has a target.
func _focus_best() -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and not (focused as Button).disabled and is_ancestor_of(focused):
		return
	for id: String in rows:
		var button: Button = rows[id]["buy"]
		if not button.disabled:
			button.grab_focus()
			return
	_close.grab_focus()


func _add_row(index: int, id: String) -> void:
	var track: Dictionary = _run.fabricator_track(id)
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	_tracks.add_child(row)

	var key := Label.new()
	key.name = "Key"
	key.text = str(index)
	key.theme_type_variation = &"GlassDetail"
	key.custom_minimum_size = Vector2(KEY_WIDTH, 0)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(key)

	var text_stack := VBoxContainer.new()
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_stack.add_theme_constant_override("separation", 1)
	row.add_child(text_stack)
	var title := Label.new()
	title.name = "Name"
	title.text = track["name"]
	title.theme_type_variation = &"GlassHeading"
	text_stack.add_child(title)
	var detail := Label.new()
	detail.name = "Text"
	detail.text = "Per rank · %s" % track["text"]
	detail.theme_type_variation = &"GlassDetail"
	text_stack.add_child(detail)

	var pip_row := HBoxContainer.new()
	pip_row.name = "Pips"
	pip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_row.add_theme_constant_override("separation", 3)
	row.add_child(pip_row)
	var pips := []
	for pip_index in _run.fabricator_max_rank():
		var pip := ColorRect.new()
		pip.name = "Pip%d" % (pip_index + 1)
		pip.custom_minimum_size = PIP_SIZE
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_row.add_child(pip)
		pips.append(pip)

	var cost := Label.new()
	cost.name = "Cost"
	cost.custom_minimum_size = Vector2(COST_WIDTH, 0)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.theme_type_variation = &"GlassDetail"
	row.add_child(cost)

	var buy_button := Button.new()
	buy_button.name = "Buy"
	buy_button.custom_minimum_size = BUY_SIZE
	buy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy_button.pressed.connect(buy.bind(id))
	row.add_child(buy_button)
	rows[id] = {"row": row, "buy": buy_button, "cost": cost, "pips": pips}
	for label: Label in [key, title, detail, cost]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
