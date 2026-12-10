extends RefCounted
## Input actions with default bindings, rebinding and saving (DESIGN §8).
##
## Keys use physical key codes so WASD stays in place on any keyboard layout.

const SAVE_PATH := "user://controls.cfg"
const SECTION := "bindings"

## action -> binding. A binding is {"key": physical keycode} or {"mouse": button index}.
const DEFAULTS := {
	"move_forward": {"key": KEY_W},
	"move_back": {"key": KEY_S},
	"move_left": {"key": KEY_A},
	"move_right": {"key": KEY_D},
	"quiet_walk": {"key": KEY_SHIFT},
	"cycle_stance": {"key": KEY_CTRL},
	"toggle_first_person": {"key": KEY_F},
}


## Adds every action that is missing, using its default binding. Existing actions are kept.
static func register_defaults() -> void:
	for action: String in DEFAULTS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
			InputMap.action_add_event(action, event_from_binding(DEFAULTS[action]))


## Replaces all bindings of an action with one binding.
static func rebind(action: String, binding: Dictionary) -> bool:
	if not DEFAULTS.has(action) or event_from_binding(binding) == null:
		return false
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event_from_binding(binding))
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
