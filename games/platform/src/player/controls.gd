class_name Controls
extends RefCounted
## Input actions for the hero, registered at start so project.godot stays free of event blobs.
## Keyboard: A/D or arrows to move, W/S or up/down to aim, Space to jump, Shift to dodge, J or X to strike, E to rest at a shrine.
## Gamepad: stick/d-pad to move and aim, A jump, B dodge, X strike, Y rest.

const MOVE_LEFT := "move_left"
const MOVE_RIGHT := "move_right"
const JUMP := "jump"
const DODGE := "dodge"
const ATTACK := "attack"
const AIM_UP := "aim_up"
const AIM_DOWN := "aim_down"
const INTERACT := "interact"


static func ensure() -> void:
	_action(MOVE_LEFT, [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_action(MOVE_RIGHT, [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_action(JUMP, [KEY_SPACE], [JOY_BUTTON_A])
	_action(DODGE, [KEY_SHIFT], [JOY_BUTTON_B])
	_action(ATTACK, [KEY_J, KEY_X], [JOY_BUTTON_X])
	_action(AIM_UP, [KEY_W, KEY_UP], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0, 0.5)
	_action(AIM_DOWN, [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0, 0.5)
	_action(INTERACT, [KEY_E], [JOY_BUTTON_Y])


static func _action(name: String, keys: Array, buttons: Array, axis := -1, axis_value := 0.0, deadzone := 0.3) -> void:
	if InputMap.has_action(name):
		return
	InputMap.add_action(name, deadzone)
	for key: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = key
		InputMap.action_add_event(name, e)
	for button: JoyButton in buttons:
		var b := InputEventJoypadButton.new()
		b.button_index = button
		InputMap.action_add_event(name, b)
	if axis >= 0:
		var m := InputEventJoypadMotion.new()
		m.axis = axis
		m.axis_value = axis_value
		InputMap.action_add_event(name, m)
