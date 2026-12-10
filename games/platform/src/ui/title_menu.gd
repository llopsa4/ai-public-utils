class_name TitleMenu
extends MenuScreen
## The title screen's pages (P16, DESIGN §13): Start (the three save slots; a used slot can be
## deleted after a confirmation), Settings (`SettingsPages`) and Quit. Choosing a slot sets
## `SaveSlots.selected` and loads the game; the slot's save is then loaded by the game's `SaveKeeper`.
## `auto_change` false keeps the scene changes and the quit out (headless tests listen to the
## signals instead).

signal game_requested(slot: int)
signal quit_requested

const GAME_SCENE := "res://src/level/outskirts.tscn"
const MAIN_PAGE := "title"
const SLOTS_PAGE := "slots"
const CONFIRM_PAGE := "confirm_delete"
const SLOT_WIDTH := 600.0

var auto_change := true
var settings: SettingsPages
## One button per slot, to start or continue it, and one to delete it.
var slot_buttons: Array[Button] = []
var delete_buttons: Array[Button] = []

var _confirm_label: Label
var _cancel_button: Button
var _pending := 0


func _ready() -> void:
	super()
	_build_main()
	_build_slots()
	_build_confirm()
	settings = SettingsPages.new()
	settings.build(self)
	go_root(MAIN_PAGE)


## "1:05:09" for 3,909 seconds; hours are not padded.
static func format_time(seconds: float) -> String:
	var total := int(seconds)
	return "%d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]


## What a slot's button says: empty, unreadable, or area, play time and currency.
static func describe(slot: int) -> String:
	if not FileAccess.file_exists(SaveSlots.path(slot)):
		return "Slot %d     New game" % slot
	var save := SaveSlots.load_slot(slot)
	if save == null:
		return "Slot %d     Unreadable save: a new game keeps the file aside" % slot
	return "Slot %d     %s  ·  %s  ·  %d currency" % [slot, save.area, format_time(save.play_time), save.currency]


func _build_main() -> void:
	var col := make_page(MAIN_PAGE, "Platform", Place.LEFT, 360.0)
	var start := add_button(col, "Start", go.bind(SLOTS_PAGE))
	add_button(col, "Settings", go.bind(SettingsPages.PAGE))
	add_button(col, "Quit", _quit)
	set_page_hooks(MAIN_PAGE, start)


func _build_slots() -> void:
	var col := make_page(SLOTS_PAGE, "Choose a slot", Place.CENTER, SLOT_WIDTH)
	for n in range(1, SaveSlots.COUNT + 1):
		var row := HBoxContainer.new()
		col.add_child(row)
		var slot := add_button(row, "", _begin.bind(n))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var delete := add_button(row, "Delete", _ask_delete.bind(n))
		slot_buttons.append(slot)
		delete_buttons.append(delete)
	add_note(col, "Progress is saved automatically.")
	add_button(col, "Back", back)
	set_page_hooks(SLOTS_PAGE, slot_buttons[0], _refresh_slots)


func _build_confirm() -> void:
	var col := make_page(CONFIRM_PAGE, "Delete this save?", Place.CENTER, 480.0)
	_confirm_label = add_note(col, "", 22)
	_cancel_button = add_button(col, "Cancel", back)
	add_button(col, "Delete", _delete_pending)
	set_page_hooks(CONFIRM_PAGE, _cancel_button)


func _refresh_slots() -> void:
	for i in SaveSlots.COUNT:
		slot_buttons[i].text = describe(i + 1)
		delete_buttons[i].disabled = not FileAccess.file_exists(SaveSlots.path(i + 1))


func _begin(slot: int) -> void:
	SaveSlots.selected = slot
	game_requested.emit(slot)
	if auto_change:
		get_tree().change_scene_to_file(GAME_SCENE)


func _ask_delete(slot: int) -> void:
	_pending = slot
	_confirm_label.text = "Slot %d will be erased for good.\n%s" % [slot, describe(slot).get_slice("     ", 1)]
	go(CONFIRM_PAGE)


func _delete_pending() -> void:
	var slot := _pending
	_pending = 0
	SaveSlots.delete(slot)
	back()
	if slot >= 1 and slot <= slot_buttons.size():
		slot_buttons[slot - 1].grab_focus.call_deferred()


func _quit() -> void:
	quit_requested.emit()
	if auto_change:
		get_tree().quit()
