extends "res://src/game/menu.gd"
## The title (D39, DESIGN §19 *Saving*). With a save it offers Continue, New game (which asks before it
## erases the save) and Quit. With none, the primary button is New game and starts at once. Continue
## loads the save and lands at the base once a run has ended, or starts run 1 if none has. Pressing
## either turns saving on.

const SaveGame := preload("res://src/game/save_game.gd")

var _has_save := false

@onready var _run: Node = get_node("/root/RunState")
@onready var _actions: Control = $Center/Panel/Stack/Actions
@onready var _new_game: Button = %NewGame
@onready var _confirm: Control = %Confirm
@onready var _erase: Button = %Erase
@onready var _cancel: Button = %Cancel


func _ready() -> void:
	super()
	# Reading also sets an unreadable save aside as .bak, so the title then offers a fresh start.
	_has_save = not SaveGame.read().is_empty()
	primary.text = "Continue" if _has_save else "New game"
	_new_game.visible = _has_save
	_new_game.pressed.connect(_ask_erase)
	_erase.pressed.connect(_start_new_game)
	_cancel.pressed.connect(_cancel_erase)
	if _has_save:
		_chain_focus([primary, _new_game, quit_button])
	primary.grab_focus()


func _on_primary() -> void:
	if _has_save:
		_run.autosave = true
		_run.load_save()
		# A run has ended once the save holds one: Continue lands at the base, else it starts run 1.
		if _run.run_count >= 1:
			primary_scene = _run.BASE_PATH
		_open_scene()
	else:
		_start_new_game()


func _start_new_game() -> void:
	_run.new_game()
	_run.autosave = true
	_open_scene()


func _ask_erase() -> void:
	_actions.hide()
	_confirm.show()
	_cancel.grab_focus()


func _cancel_erase() -> void:
	_confirm.hide()
	_actions.show()
	_new_game.grab_focus()


## Left and Right, Tab and Shift+Tab walk `buttons` in order and wrap.
func _chain_focus(buttons: Array[Button]) -> void:
	for index in buttons.size():
		var next := buttons[(index + 1) % buttons.size()]
		var previous := buttons[(index - 1 + buttons.size()) % buttons.size()]
		var button := buttons[index]
		button.focus_neighbor_right = button.get_path_to(next)
		button.focus_next = button.get_path_to(next)
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_previous = button.get_path_to(previous)
