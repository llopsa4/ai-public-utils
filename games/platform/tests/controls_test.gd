extends SceneTree
## P14: key rebinding. A rebind changes the action; it survives a restart through the settings file
## (other settings sections kept); a used key or button swaps; reset restores the defaults; keyboard
## and pad are kept apart; Escape and Start are reserved; a broken file falls back to defaults.
## Uses user://test_settings.json, never the player's real settings.

const PATH := "user://test_settings.json"

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Controls.settings_path = PATH
	_clean()
	Controls.forget()
	Controls.ensure()
	_rebind_changes_action()
	_survives_restart()
	_conflicts_swap()
	_reset()
	_play_with_stick()
	_kinds_apart()
	_reserved_and_bad_files()
	_clean()
	Controls.forget()
	Controls.settings_path = "user://settings.json"
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Controls tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for suffix: String in ["", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _key(code: Key, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = pressed
	return e


func _button(index: JoyButton, pressed := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = pressed
	return e


func _restart() -> void:
	Controls.forget()
	Controls.ensure()


func _rebind_changes_action() -> void:
	var r := Rebinder.new()
	root.add_child(r)
	r.start(Controls.JUMP, Controls.Kind.KEYBOARD, 0)
	_check(r.is_listening(), "the rebinder listens after start")
	_check(r.feed(_key(KEY_K, false)), "a key release is swallowed while listening")
	_check(r.is_listening(), "a key release does not bind")
	_check(r.feed(_key(KEY_K)), "the key press is swallowed")
	_check(not r.is_listening(), "the rebinder stops after a capture")
	_check(InputMap.action_has_event(Controls.JUMP, _key(KEY_K)), "K now jumps")
	_check(not InputMap.action_has_event(Controls.JUMP, _key(KEY_SPACE)), "Space no longer jumps")
	_check(Controls.key_label(Controls.JUMP, 0) != "", "the new key has a label")
	r.start(Controls.DODGE, Controls.Kind.PAD)
	r.feed(_button(JOY_BUTTON_RIGHT_SHOULDER))
	_check(InputMap.action_has_event(Controls.DODGE, _button(JOY_BUTTON_RIGHT_SHOULDER)), "RB now dodges")
	_check(not InputMap.action_has_event(Controls.DODGE, _button(JOY_BUTTON_B)), "B no longer dodges")
	_check(Controls.button_label(Controls.DODGE) == "RB", "the pad button is labelled RB")
	_check(not r.feed(_key(KEY_L)), "an idle rebinder lets input through")
	r.free()


func _survives_restart() -> void:
	# Another section written by the P12 settings store must survive a controls save.
	var f := FileAccess.open(PATH, FileAccess.READ)
	var all: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	all["video"] = {"vsync": false}
	f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f.close()
	Controls.bind_key(Controls.ATTACK, 1, KEY_L)
	_restart()
	_check(InputMap.action_has_event(Controls.JUMP, _key(KEY_K)), "K still jumps after a restart")
	_check(InputMap.action_has_event(Controls.DODGE, _button(JOY_BUTTON_RIGHT_SHOULDER)), "RB still dodges after a restart")
	_check(InputMap.action_has_event(Controls.ATTACK, _key(KEY_L)), "L still strikes after a restart")
	f = FileAccess.open(PATH, FileAccess.READ)
	all = JSON.parse_string(f.get_as_text())
	f.close()
	_check(all.get("video", {}).get("vsync", true) == false, "saving controls keeps other settings sections")
	_check(not FileAccess.file_exists(PATH + ".tmp"), "no temporary settings file is left behind")


func _conflicts_swap() -> void:
	# E rests (interact); binding E to jump swaps: interact takes jump's old key K.
	var result := Controls.bind_key(Controls.JUMP, 0, KEY_E)
	_check(result == Controls.Result.SWAPPED, "binding a used key reports a swap")
	_check(InputMap.action_has_event(Controls.JUMP, _key(KEY_E)), "E jumps after the swap")
	_check(not InputMap.action_has_event(Controls.INTERACT, _key(KEY_E)), "E no longer rests")
	_check(InputMap.action_has_event(Controls.INTERACT, _key(KEY_K)), "rest took jump's old key")
	# Pad: binding Y (rest) to jump hands jump's old button to rest.
	var old_jump: int = Controls.buttons[Controls.JUMP]
	_check(Controls.bind_button(Controls.JUMP, JOY_BUTTON_Y) == Controls.Result.SWAPPED, "binding a used button reports a swap")
	_check(Controls.buttons[Controls.INTERACT] == old_jump, "rest took jump's old button")
	# An empty second slot taking an action's only key would leave it keyless: refused.
	_check(Controls.keys[Controls.DODGE][1] == Controls.NO_KEY, "dodge has an empty second slot")
	var before: Dictionary = Controls.to_dict()
	_check(Controls.bind_key(Controls.DODGE, 1, KEY_K) == Controls.Result.REFUSED, "stealing an action's only key is refused")
	_check(Controls.to_dict() == before, "a refused bind changes nothing")
	# Taking one of two keys from another action into an empty slot is fine.
	_check(Controls.bind_key(Controls.DODGE, 1, KEY_LEFT) == Controls.Result.SWAPPED, "taking a spare key works")
	_check(Controls.keys[Controls.MOVE_LEFT] == [KEY_A, Controls.NO_KEY], "move left keeps its other key")
	_check(Controls.bind_key(Controls.DODGE, 1, KEY_LEFT) == Controls.Result.UNCHANGED, "binding the same key again changes nothing")
	_check(Controls.clear_key(Controls.MOVE_LEFT, 0) == Controls.Result.REFUSED, "an action's last key cannot be cleared")
	_check(Controls.clear_key(Controls.DODGE, 1) == Controls.Result.BOUND, "a spare key can be cleared")
	# No key or button is ever on two actions.
	var seen := {}
	var dup := false
	for action in Controls.ACTIONS:
		for k: int in Controls.keys[action]:
			if k != Controls.NO_KEY:
				dup = dup or seen.has(k)
				seen[k] = true
	_check(not dup, "no key sits on two actions")
	_check(Controls.buttons.values().size() == Controls._unique(Controls.buttons.values()).size(), "no button sits on two actions")


func _reset() -> void:
	_check(not Controls.is_default(), "the bindings differ from the defaults before reset")
	Controls.reset(true, false)
	_check(InputMap.action_has_event(Controls.JUMP, _key(KEY_SPACE)), "keyboard reset restores Space for jump")
	_check(Controls.buttons[Controls.JUMP] == JOY_BUTTON_Y, "a keyboard reset leaves the pad alone")
	Controls.reset(false, true)
	_check(Controls.is_default(), "pad reset completes the defaults")
	_check(InputMap.action_has_event(Controls.JUMP, _button(JOY_BUTTON_A)), "A jumps again")
	_restart()
	_check(Controls.is_default(), "the reset is saved")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	_check(InputMap.action_has_event(Controls.MOVE_LEFT, stick), "the stick still moves left")


func _kinds_apart() -> void:
	var r := Rebinder.new()
	root.add_child(r)
	r.start(Controls.ATTACK, Controls.Kind.KEYBOARD, 0)
	_check(r.feed(_button(JOY_BUTTON_LEFT_SHOULDER)), "a pad button is swallowed during a keyboard capture")
	_check(r.is_listening(), "a pad button does not end a keyboard capture")
	_check(Controls.buttons[Controls.ATTACK] == JOY_BUTTON_X, "a pad button does not bind during a keyboard capture")
	r.feed(_key(KEY_ESCAPE))
	_check(not r.is_listening(), "Escape cancels a capture")
	_check(Controls.is_default(), "a cancelled capture changes nothing")
	r.start(Controls.ATTACK, Controls.Kind.PAD)
	r.feed(_key(KEY_Q))
	_check(r.is_listening(), "a key does not end a pad capture")
	_check(not InputMap.action_has_event(Controls.ATTACK, _key(KEY_Q)), "a key does not bind during a pad capture")
	r.feed(_button(JOY_BUTTON_START))
	_check(not r.is_listening(), "Start cancels a pad capture")
	# The keyboard taking a key that matches nothing on the pad never touches the pad.
	Controls.bind_key(Controls.ATTACK, 0, KEY_Q)
	_check(Controls.buttons == Controls._defaults_dict()["pad"], "a key rebind leaves every button alone")
	Controls.reset()
	r.free()


func _play_with_stick() -> void:
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = 0.1
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	_check(is_zero_approx(Input.get_axis(Controls.MOVE_LEFT, Controls.MOVE_RIGHT)), "small stick movement stays in the deadzone")
	axis = axis.duplicate()
	axis.axis_value = 1.0
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	_check(Input.get_axis(Controls.MOVE_LEFT, Controls.MOVE_RIGHT) > 0.0, "stick right moves right")
	axis = axis.duplicate()
	axis.axis_value = -1.0
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	_check(Input.get_axis(Controls.MOVE_LEFT, Controls.MOVE_RIGHT) < 0.0, "stick left moves left")
	axis = axis.duplicate()
	axis.axis_value = 0.0
	Input.parse_input_event(axis)
	Input.flush_buffered_events()
	_check(is_zero_approx(Input.get_axis(Controls.MOVE_LEFT, Controls.MOVE_RIGHT)), "centering the stick releases movement")


func _reserved_and_bad_files() -> void:
	_check(Controls.bind_key(Controls.JUMP, 0, KEY_ESCAPE) == Controls.Result.RESERVED, "Escape cannot be bound")
	_check(Controls.bind_button(Controls.JUMP, JOY_BUTTON_START) == Controls.Result.RESERVED, "Start cannot be bound")
	var cases := {
		"broken JSON": "{\"controls\": ",
		"duplicate keys": JSON.stringify({"controls": {"keys": {"jump": ["E", ""]}}}),
		"reserved key": JSON.stringify({"controls": {"keys": {"jump": ["Escape", ""]}}}),
		"unknown key name": JSON.stringify({"controls": {"keys": {"jump": ["NotAKey", ""]}}}),
		"duplicate buttons": JSON.stringify({"controls": {"pad": {"jump": 1}}}),
		"wrong types": JSON.stringify({"controls": {"keys": 5, "pad": {"jump": "A"}}}),
	}
	for what: String in cases:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		f.store_string(cases[what])
		f.close()
		_restart()
		_check(Controls.is_default(), "a settings file with %s falls back to the defaults" % what)
	# A good partial file applies only what it names.
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"controls": {"keys": {"jump": ["K", ""]}, "pad": {"dodge": JOY_BUTTON_RIGHT_SHOULDER}}}))
	f.close()
	_restart()
	_check(InputMap.action_has_event(Controls.JUMP, _key(KEY_K)), "a partial file rebinds what it names")
	_check(InputMap.action_has_event(Controls.ATTACK, _key(KEY_J)), "a partial file keeps the other defaults")
	_check(Controls.buttons[Controls.DODGE] == JOY_BUTTON_RIGHT_SHOULDER, "a partial file rebinds a button")
