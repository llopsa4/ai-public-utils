class_name Controls
extends RefCounted
## Input actions for the hero, registered at start so project.godot stays free of event blobs.
## Keyboard: A/D or arrows to move, W/S or up/down to aim, Space to jump, Shift to dodge, J or X to fire, K or C to strike, R to reload, E to rest at an aid station, Tab for the map.
## Gamepad: stick/d-pad to move and aim, A jump, B dodge, X fire, RB strike, LB reload, Y rest, Back for the map.
##
## Rebinding (P14, DESIGN §13): each action has KEY_SLOTS keyboard keys (0 = empty) and one pad
## button. The left stick stays on move and aim and is not rebindable. Keyboard and pad are kept
## apart: a key only ever conflicts with keys, a button with buttons. Binding something already used
## by another slot swaps the two slots. Overrides live in the "controls" section of the settings file
## (`user://settings.json`, shared with the P12 settings store, which must keep this section).
## Escape and pad Start are reserved (pause and cancel) and can never be bound.

const MOVE_LEFT := "move_left"
const MOVE_RIGHT := "move_right"
const JUMP := "jump"
const DODGE := "dodge"
const FIRE := "fire"
const MELEE := "melee"
const RELOAD := "reload"
const AIM_UP := "aim_up"
const AIM_DOWN := "aim_down"
const INTERACT := "interact"
const MAP := "map"

## Rebindable actions, in the order the settings screen lists them.
const ACTIONS: Array[String] = [MOVE_LEFT, MOVE_RIGHT, AIM_UP, AIM_DOWN, JUMP, DODGE, FIRE, MELEE, RELOAD, INTERACT, MAP]
const KEY_SLOTS := 2
const NO_KEY := 0
const RESERVED_KEYS: Array[int] = [KEY_ESCAPE]
const RESERVED_BUTTONS: Array[int] = [JOY_BUTTON_START]
const SECTION := "controls"

enum Kind { KEYBOARD, PAD }
enum Result { BOUND, SWAPPED, UNCHANGED, RESERVED, REFUSED }

const DEFAULT_KEYS := {
	MOVE_LEFT: [KEY_A, KEY_LEFT],
	MOVE_RIGHT: [KEY_D, KEY_RIGHT],
	AIM_UP: [KEY_W, KEY_UP],
	AIM_DOWN: [KEY_S, KEY_DOWN],
	JUMP: [KEY_SPACE, NO_KEY],
	DODGE: [KEY_SHIFT, NO_KEY],
	FIRE: [KEY_J, KEY_X],
	MELEE: [KEY_K, KEY_C],
	RELOAD: [KEY_R, NO_KEY],
	INTERACT: [KEY_E, NO_KEY],
	MAP: [KEY_TAB, NO_KEY],
}
const DEFAULT_BUTTONS := {
	MOVE_LEFT: JOY_BUTTON_DPAD_LEFT,
	MOVE_RIGHT: JOY_BUTTON_DPAD_RIGHT,
	AIM_UP: JOY_BUTTON_DPAD_UP,
	AIM_DOWN: JOY_BUTTON_DPAD_DOWN,
	JUMP: JOY_BUTTON_A,
	DODGE: JOY_BUTTON_B,
	FIRE: JOY_BUTTON_X,
	MELEE: JOY_BUTTON_RIGHT_SHOULDER,
	RELOAD: JOY_BUTTON_LEFT_SHOULDER,
	INTERACT: JOY_BUTTON_Y,
	MAP: JOY_BUTTON_BACK,
}
## action -> [axis, value, deadzone]; fixed, never rebound.
const STICK := {
	MOVE_LEFT: [JOY_AXIS_LEFT_X, -1.0, 0.3],
	MOVE_RIGHT: [JOY_AXIS_LEFT_X, 1.0, 0.3],
	AIM_UP: [JOY_AXIS_LEFT_Y, -1.0, 0.5],
	AIM_DOWN: [JOY_AXIS_LEFT_Y, 1.0, 0.5],
}
const BUTTON_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share", JOY_BUTTON_TOUCHPAD: "Touchpad",
}

## The settings file; tests point it elsewhere.
static var settings_path := "user://settings.json"
## action -> Array of KEY_SLOTS physical keycodes.
static var keys := {}
## action -> pad button index.
static var buttons := {}
static var _loaded := false


## Registers the actions; the first call also loads any overrides from the settings file.
static func ensure() -> void:
	if not _loaded:
		_loaded = true
		_set_defaults(true, true)
		load_settings()
	for action in ACTIONS:
		if not InputMap.has_action(action):
			var stick: Array = STICK.get(action, [-1, 0.0, 0.3])
			InputMap.add_action(action, stick[2])
	apply()


## Forgets everything in memory, as if the game had just started (tests use it for "restart").
static func forget() -> void:
	_loaded = false
	keys = {}
	buttons = {}
	for action in ACTIONS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)


## Rebuilds every action's InputMap events from the current bindings.
static func apply() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			continue
		InputMap.action_erase_events(action)
		for key: int in keys[action]:
			if key != NO_KEY:
				var e := InputEventKey.new()
				e.device = -1
				e.physical_keycode = key as Key
				InputMap.action_add_event(action, e)
		var b := InputEventJoypadButton.new()
		b.device = -1
		b.button_index = buttons[action] as JoyButton
		InputMap.action_add_event(action, b)
		if STICK.has(action):
			var m := InputEventJoypadMotion.new()
			m.device = -1
			m.axis = STICK[action][0] as JoyAxis
			m.axis_value = STICK[action][1]
			InputMap.action_add_event(action, m)


## Binds a physical key to one keyboard slot of an action. A key used elsewhere swaps places with
## this slot's old key; refused when that would leave the other action with no key at all.
static func bind_key(action: String, slot: int, key: int, persist := true) -> Result:
	_ready_check()
	if not keys.has(action) or slot < 0 or slot >= KEY_SLOTS or key == NO_KEY:
		return Result.REFUSED
	if key in RESERVED_KEYS:
		return Result.RESERVED
	var old: int = keys[action][slot]
	if old == key:
		return Result.UNCHANGED
	var holder := _key_holder(key)
	var result := Result.BOUND
	if not holder.is_empty():
		var other: String = holder[0]
		var other_slot: int = holder[1]
		if old == NO_KEY and other != action and _key_count(other) == 1:
			return Result.REFUSED
		keys[other][other_slot] = old
		result = Result.SWAPPED
	keys[action][slot] = key
	_changed(persist)
	return result


## Binds a pad button to an action. A button used elsewhere swaps with this action's old button.
static func bind_button(action: String, button: int, persist := true) -> Result:
	_ready_check()
	if not buttons.has(action) or button < 0 or button >= JOY_BUTTON_SDL_MAX:
		return Result.REFUSED
	if button in RESERVED_BUTTONS:
		return Result.RESERVED
	var old: int = buttons[action]
	if old == button:
		return Result.UNCHANGED
	var result := Result.BOUND
	for other in ACTIONS:
		if other != action and buttons[other] == button:
			buttons[other] = old
			result = Result.SWAPPED
	buttons[action] = button
	_changed(persist)
	return result


## Clears a keyboard slot; refused when it is the action's last key.
static func clear_key(action: String, slot: int, persist := true) -> Result:
	_ready_check()
	if not keys.has(action) or slot < 0 or slot >= KEY_SLOTS or keys[action][slot] == NO_KEY:
		return Result.UNCHANGED if keys.has(action) else Result.REFUSED
	if _key_count(action) == 1:
		return Result.REFUSED
	keys[action][slot] = NO_KEY
	_changed(persist)
	return Result.BOUND


## Restores the defaults: both kinds, or only the keyboard or only the pad.
static func reset(keyboard := true, pad := true, persist := true) -> void:
	_ready_check()
	_set_defaults(keyboard, pad)
	_changed(persist)


static func is_default() -> bool:
	_ready_check()
	return to_dict() == _defaults_dict()


## The "controls" section of the settings file: key names by action, button indexes by action.
static func to_dict() -> Dictionary:
	var k := {}
	var p := {}
	for action in ACTIONS:
		var names: Array = []
		for key: int in keys[action]:
			names.append("" if key == NO_KEY else OS.get_keycode_string(key))
		k[action] = names
		p[action] = buttons[action]
	return {"keys": k, "pad": p}


## Applies a "controls" section. Anything unknown, reserved, duplicated or malformed keeps its
## default, so a hand-edited file never leaves an action without a key.
static func from_dict(data: Variant) -> void:
	_set_defaults(true, true)
	if typeof(data) != TYPE_DICTIONARY:
		return
	var k: Variant = data.get("keys")
	if typeof(k) == TYPE_DICTIONARY:
		var wanted := {}
		var used := {}
		for action in ACTIONS:
			var list: Variant = k.get(action)
			if typeof(list) != TYPE_ARRAY or list.size() != KEY_SLOTS:
				continue
			var parsed: Array = []
			for name: Variant in list:
				var code := NO_KEY
				if typeof(name) == TYPE_STRING and name != "":
					code = OS.find_keycode_from_string(name)
					if code == KEY_NONE or code in RESERVED_KEYS:
						parsed = []
						break
				parsed.append(code)
			if parsed.is_empty() or parsed.count(NO_KEY) == KEY_SLOTS:
				continue
			wanted[action] = parsed
		for action: String in wanted:
			for code: int in wanted[action]:
				if code != NO_KEY:
					used[code] = used.get(code, 0) + 1
		var clean := true
		for code: int in used:
			if used[code] > 1:
				clean = false
		if clean:
			for action: String in wanted:
				keys[action] = wanted[action].duplicate()
			if not _keys_unique():
				_set_defaults(true, false)
	var p: Variant = data.get("pad")
	if typeof(p) == TYPE_DICTIONARY:
		var chosen := buttons.duplicate()
		for action in ACTIONS:
			var b: Variant = p.get(action)
			if typeof(b) in [TYPE_INT, TYPE_FLOAT] and int(b) >= 0 and int(b) < JOY_BUTTON_SDL_MAX \
					and not int(b) in RESERVED_BUTTONS:
				chosen[action] = int(b)
		if chosen.values().size() == _unique(chosen.values()).size():
			buttons = chosen


## Reads the "controls" section of the settings file, if there is one.
static func load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(settings_path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	from_dict(json.data.get(SECTION))


## Writes the "controls" section into the settings file, keeping every other section.
static func save_settings() -> bool:
	var all := {}
	if FileAccess.file_exists(settings_path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(settings_path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			all = json.data
	all[SECTION] = to_dict()
	DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())
	var temp := settings_path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(all, "\t"))
	f.close()
	return DirAccess.rename_absolute(temp, settings_path) == OK


## Text for a keyboard slot on the current layout, "" when empty.
static func key_label(action: String, slot: int) -> String:
	_ready_check()
	if not keys.has(action) or slot < 0 or slot >= KEY_SLOTS:
		return ""
	var key: int = keys[action][slot]
	if key == NO_KEY:
		return ""
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(key)
	var shown := DisplayServer.keyboard_get_keycode_from_physical(key as Key)
	return OS.get_keycode_string(shown if shown != KEY_NONE else key)


static func button_label(action: String) -> String:
	_ready_check()
	if not buttons.has(action):
		return ""
	var b: int = buttons[action]
	return BUTTON_NAMES.get(b, "Button %d" % b)


## A compact prompt with one usable keyboard binding and the gameplay button.
static func binding_hint(action: String) -> String:
	var key := key_label(action, 0)
	if key.is_empty():
		key = key_label(action, 1)
	return "%s / %s" % [key, button_label(action)]


static func _ready_check() -> void:
	if not _loaded:
		ensure()


static func _changed(persist: bool) -> void:
	apply()
	if persist:
		save_settings()


static func _set_defaults(keyboard: bool, pad: bool) -> void:
	for action in ACTIONS:
		if keyboard:
			keys[action] = DEFAULT_KEYS[action].duplicate()
		if pad:
			buttons[action] = DEFAULT_BUTTONS[action]


static func _defaults_dict() -> Dictionary:
	var k := keys
	var p := buttons
	keys = {}
	buttons = {}
	_set_defaults(true, true)
	var d := to_dict()
	keys = k
	buttons = p
	return d


## [action, slot] holding the key, or [] when free.
static func _key_holder(key: int) -> Array:
	for action in ACTIONS:
		var slot: int = keys[action].find(key)
		if slot >= 0:
			return [action, slot]
	return []


static func _key_count(action: String) -> int:
	return KEY_SLOTS - keys[action].count(NO_KEY)


static func _keys_unique() -> bool:
	var all: Array = []
	for action in ACTIONS:
		for key: int in keys[action]:
			if key != NO_KEY:
				all.append(key)
	return all.size() == _unique(all).size()


static func _unique(values: Array) -> Array:
	var out: Array = []
	for v: Variant in values:
		if not v in out:
			out.append(v)
	return out
