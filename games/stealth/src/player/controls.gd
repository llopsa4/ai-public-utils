extends RefCounted
## Input actions with default bindings, rebinding and saving (DESIGN §8).
##
## Keys use physical key codes so WASD stays in place on any keyboard layout.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "bindings"
const PAD_AIM := &"pad_aim"
const SENSOR_TOGGLE := &"sensor_toggle"
const PAUSE := &"pause"

## action -> binding. A binding is {"key": physical keycode} or {"mouse": button index}.
const DEFAULTS := {
	"move_forward": {"key": KEY_W},
	"move_back": {"key": KEY_S},
	"move_left": {"key": KEY_A},
	"move_right": {"key": KEY_D},
	"quiet_walk": {"key": KEY_SHIFT},
	"cycle_stance": {"key": KEY_CTRL},
	"toggle_first_person": {"key": KEY_F},
	"aim": {"mouse": MOUSE_BUTTON_RIGHT},
	"fire": {"mouse": MOUSE_BUTTON_LEFT},
	"interact": {"key": KEY_SPACE},
	"equip_next": {"key": KEY_E},
	"equip_previous": {"key": KEY_Q},
	"flashlight": {"key": KEY_L},
	"camera_left": {"key": KEY_LEFT},
	"camera_right": {"key": KEY_RIGHT},
}

const PAD_BUTTONS := {
	"quiet_walk": JOY_BUTTON_LEFT_SHOULDER,
	"cycle_stance": JOY_BUTTON_X,
	"toggle_first_person": JOY_BUTTON_Y,
	"interact": JOY_BUTTON_A,
	"equip_previous": JOY_BUTTON_DPAD_LEFT,
	"equip_next": JOY_BUTTON_DPAD_RIGHT,
	"flashlight": JOY_BUTTON_DPAD_DOWN,
	SENSOR_TOGGLE: JOY_BUTTON_DPAD_UP,
	PAUSE: JOY_BUTTON_START,
	"ui_accept": JOY_BUTTON_A,
	"ui_cancel": JOY_BUTTON_B,
}

const PAD_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0],
	"move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"camera_left": [JOY_AXIS_RIGHT_X, -1.0],
	"camera_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0],
	"look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0],
	"look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	PAD_AIM: [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	"ui_left": [JOY_AXIS_LEFT_X, -1.0],
	"ui_right": [JOY_AXIS_LEFT_X, 1.0],
	"ui_up": [JOY_AXIS_LEFT_Y, -1.0],
	"ui_down": [JOY_AXIS_LEFT_Y, 1.0],
}


## Adds missing defaults and registers the fixed pad events alongside desktop bindings.
static func register_defaults() -> void:
	for action: String in DEFAULTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.35 if action == "fire" else 0.2)
			InputMap.action_add_event(action, event_from_binding(DEFAULTS[action]))
	for action: String in PAD_AXES:
		var mapping: Array = PAD_AXES[action]
		var event := InputEventJoypadMotion.new()
		event.device = -1
		event.axis = mapping[0]
		event.axis_value = mapping[1]
		_add_pad_event(action, event, 0.35 if action == PAD_AIM or action == "fire" else 0.2)
	for action: String in PAD_BUTTONS:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = PAD_BUTTONS[action]
		_add_pad_event(action, event)


static func _add_pad_event(action: String, event: InputEvent, deadzone := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


## Replaces the desktop binding of an action and preserves its fixed pad events.
static func rebind(action: String, binding: Dictionary) -> bool:
	var replacement := event_from_binding(binding)
	if not DEFAULTS.has(action) or replacement == null:
		return false
	if not InputMap.has_action(action):
		register_defaults()
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			InputMap.action_erase_event(action, event)
	InputMap.action_add_event(action, replacement)
	return true


static func reset_to_defaults() -> void:
	for action: String in DEFAULTS:
		rebind(action, DEFAULTS[action])


## Returns the first binding of an action in the same form as DEFAULTS, or {} if it has none.
static func binding_of(action: String) -> Dictionary:
	if not InputMap.has_action(action):
		return {}
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return {"key": (event as InputEventKey).physical_keycode}
		if event is InputEventMouseButton:
			return {"mouse": (event as InputEventMouseButton).button_index}
	return {}


static func event_from_binding(binding: Dictionary) -> InputEvent:
	if binding.has("key"):
		var key_event := InputEventKey.new()
		key_event.physical_keycode = int(binding["key"]) as Key
		return key_event
	if binding.has("mouse"):
		var mouse_event := InputEventMouseButton.new()
		mouse_event.button_index = int(binding["mouse"]) as MouseButton
		return mouse_event
	return null


## Short label for menus and prompts, such as "W" or "Mouse 2".
static func label_of(action: String) -> String:
	var binding := binding_of(action)
	if binding.has("key"):
		return OS.get_keycode_string(int(binding["key"]) as Key)
	if binding.has("mouse"):
		return "Mouse %d" % int(binding["mouse"])
	return "Unbound"


static func interact_label() -> String:
	return "%s / A" % label_of("interact")


static func save(path: String = SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	for action: String in DEFAULTS:
		var binding := binding_of(action)
		if binding.has("key"):
			config.set_value(SECTION, action, "key:%d" % int(binding["key"]))
		elif binding.has("mouse"):
			config.set_value(SECTION, action, "mouse:%d" % int(binding["mouse"]))
	return config.save(path)


## Applies saved bindings. A missing file leaves the defaults in place and is not an error.
static func load_saved(path: String = SAVE_PATH) -> Error:
	var config := ConfigFile.new()
	var error := config.load(path)
	if error != OK:
		return OK if error == ERR_FILE_NOT_FOUND else error
	for action: String in DEFAULTS:
		var text := str(config.get_value(SECTION, action, ""))
		var parts := text.split(":")
		if parts.size() != 2 or not parts[1].is_valid_int():
			continue
		rebind(action, {parts[0]: int(parts[1])})
	return OK
