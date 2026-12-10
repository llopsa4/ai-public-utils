class_name Rebinder
extends Node
## Captures the next key or pad button for one action slot (P14). The settings screen (P16) adds
## one Rebinder, calls `start()` when a binding row is confirmed, shows "Press a key…" while
## `is_listening()`, and refreshes the row on `finished`.
##
## While listening it swallows input so the menu does not move. A keyboard capture ignores pad
## events and a pad capture ignores keys. Escape (keyboard) or Start (pad) cancels. Runs while the
## game is paused, since settings open from the pause menu.

signal finished(action: String, kind: Controls.Kind, result: Controls.Result)
signal cancelled(action: String, kind: Controls.Kind)

var _action := ""
var _kind := Controls.Kind.KEYBOARD
var _slot := 0
var _listening := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Starts listening for `action`; `slot` is the keyboard slot (0 or 1), ignored for the pad.
func start(action: String, kind: Controls.Kind, slot := 0) -> void:
	_action = action
	_kind = kind
	_slot = slot
	_listening = true


func stop() -> void:
	_listening = false


func is_listening() -> bool:
	return _listening


func _input(event: InputEvent) -> void:
	if feed(event):
		get_viewport().set_input_as_handled()


## Handles one event; true when the event was swallowed (headless tests call this directly).
func feed(event: InputEvent) -> bool:
	if not _listening:
		return false
	if event is InputEventKey:
		if _kind != Controls.Kind.KEYBOARD:
			return true
		if not event.pressed or event.echo:
			return true
		if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
			_cancel()
			return true
		var key: int = event.physical_keycode
		if key == KEY_NONE:
			return true
		_finish(Controls.bind_key(_action, _slot, key))
		return true
	if event is InputEventJoypadButton:
		if _kind != Controls.Kind.PAD:
			return true
		if not event.pressed:
			return true
		if event.button_index == JOY_BUTTON_START:
			_cancel()
			return true
		_finish(Controls.bind_button(_action, event.button_index))
		return true
	# Mouse, stick and trigger motion neither bind nor reach the menu while listening.
	return true


func _finish(result: Controls.Result) -> void:
	_listening = false
	finished.emit(_action, _kind, result)


func _cancel() -> void:
	_listening = false
	cancelled.emit(_action, _kind)
