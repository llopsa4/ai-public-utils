extends RefCounted
## Named input actions (DESIGN §7). Every input goes through these names, so rebinding and a later
## gamepad mapping only touch this file and the player's saved overrides.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "bindings"

## Action name -> default keyboard and mouse events.
static func defaults() -> Dictionary:
	return {
		"move_up": [_key(KEY_W)],
		"move_down": [_key(KEY_S)],
		"move_left": [_key(KEY_A)],
		"move_right": [_key(KEY_D)],
		"dash": [_key(KEY_SPACE)],
		"fire_primary": [_mouse(MOUSE_BUTTON_LEFT)],
		"role_ability": [_mouse(MOUSE_BUTTON_RIGHT)],
		"paradigm_next": [_key(KEY_TAB), _mouse(MOUSE_BUTTON_WHEEL_DOWN)],
		"paradigm_previous": [_mouse(MOUSE_BUTTON_WHEEL_UP)],
		"dialogue_advance": [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _mouse(MOUSE_BUTTON_LEFT)],
		"dialogue_skip": [_key(KEY_ESCAPE)],
		# Shares Esc with dialogue_skip: an open dialogue box handles the key first (its _input), so
		# the pause menu, which listens in _unhandled_input, only sees it when no box is open.
		"pause": [_key(KEY_ESCAPE)],
	}


## Adds every action with its defaults, then applies the player's saved overrides. Safe to call more
## than once.
static func install(path: String = SAVE_PATH) -> void:
	var table := defaults()
	for action: String in table:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		_set_events(action, table[action])
	var saved := ConfigFile.new()
	if saved.load(path) != OK:
		return
	for action: String in table:
		var events = saved.get_value(SECTION, action, null)
		if events is Array and not events.is_empty():
			_set_events(action, events)


## Replaces an action's events and saves every action's current binding.
static func rebind(action: String, events: Array, path: String = SAVE_PATH) -> Error:
	if not defaults().has(action):
		return ERR_DOES_NOT_EXIST
	_set_events(action, events)
	var saved := ConfigFile.new()
	for name: String in defaults():
		saved.set_value(SECTION, name, InputMap.action_get_events(name))
	return saved.save(path)


## Restores every default and removes the saved overrides.
static func reset(path: String = SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	install(path)


static func _set_events(action: String, events: Array) -> void:
	InputMap.action_erase_events(action)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


static func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	return event


static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	return event
