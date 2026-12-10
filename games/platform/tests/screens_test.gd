extends SceneTree
## P16: the screens. Walks the front end with scripted input: title → Start → slot → game → pause →
## Map → Settings → Quit to title (which autosaves), plus slot delete with confirmation, the
## settings pages (rows, rebinding, reset) and a reachability sweep of every page. Keyboard and pad
## share Godot's `ui_*` actions, so the test checks both are mapped and drives through the actions.
## Saves and settings go to user://test_*, never to the player's own.

const DIR := "user://test_saves"
const SETTINGS := "user://test_screens_settings.json"
const FRAMES := 3

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveSlots.directory = DIR
	Settings.settings_path = SETTINGS
	Controls.settings_path = SETTINGS
	_clean()
	Settings.forget()
	Controls.forget()
	Abilities.clear()
	_helpers()
	await _front_end()
	await _in_game()
	_clean()
	DirAccess.remove_absolute(DIR)
	Settings.forget()
	Controls.forget()
	Settings.settings_path = "user://settings.json"
	Controls.settings_path = "user://settings.json"
	SaveSlots.directory = "user://saves"
	SaveSlots.selected = 0
	Abilities.clear()
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Screens tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for n in range(1, SaveSlots.COUNT + 1):
		for suffix: String in ["", ".bad", ".tmp"]:
			if FileAccess.file_exists(SaveSlots.path(n) + suffix):
				DirAccess.remove_absolute(SaveSlots.path(n) + suffix)
	for suffix: String in ["", ".tmp"]:
		if FileAccess.file_exists(SETTINGS + suffix):
			DirAccess.remove_absolute(SETTINGS + suffix)


# --- Input helpers -------------------------------------------------------------------------------

func _frames(n := FRAMES) -> void:
	for i in n:
		await process_frame


## One press and release of an action (a `ui_*` navigation action, or a game action).
func _action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		root.push_input(e)
	await _frames()


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		root.push_input(e)
	await _frames()


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		root.push_input(e)
	await _frames()


func _focused_text(menu: MenuScreen) -> String:
	var f := menu.focused()
	return f.text if f is Button else ""


# --- Plain functions -----------------------------------------------------------------------------

func _helpers() -> void:
	_check(TitleMenu.format_time(3909.0) == "1:05:09", "play time reads h:mm:ss (%s)" % TitleMenu.format_time(3909.0))
	_check(TitleMenu.format_time(0.0) == "0:00:00", "no play time reads 0:00:00")
	_check(TitleMenu.describe(1) == "Slot 1     New game", "an empty slot reads New game (%s)" % TitleMenu.describe(1))
	var save := SaveGame.new()
	save.area = "Castle outskirts"
	save.play_time = 3909.0
	save.currency = 120
	SaveSlots.write(2, save)
	_check(TitleMenu.describe(2) == "Slot 2     Castle outskirts  ·  1:05:09  ·  120 currency", "a used slot shows area, time and currency (%s)" % TitleMenu.describe(2))
	var f := FileAccess.open(SaveSlots.path(3), FileAccess.WRITE)
	f.store_string("not json")
	f.close()
	_check(TitleMenu.describe(3).contains("Unreadable"), "a broken slot says so")
	DirAccess.remove_absolute(SaveSlots.path(3))


func _pad_mapped() -> void:
	Controls.ensure()
	var need := {
		"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B,
		"ui_up": JOY_BUTTON_DPAD_UP, "ui_down": JOY_BUTTON_DPAD_DOWN,
		"ui_left": JOY_BUTTON_DPAD_LEFT, "ui_right": JOY_BUTTON_DPAD_RIGHT,
	}
	for action: String in need:
		var found := false
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and e.button_index == need[action]:
				found = true
		_check(found, "%s is on the pad (button %d)" % [action, need[action]])


# --- The title and its pages ---------------------------------------------------------------------

func _front_end() -> void:
	var title: Title = (load(Title.SCENE) as PackedScene).instantiate()
	root.add_child(title)
	current_scene = title
	await _frames()
	var menu := title.menu
	_check(menu != null and title.camera != null, "the title builds its menu and a camera over the outskirts")
	if menu == null:
		return
	_pad_mapped()
	menu.auto_change = false
	var started: Array[int] = []
	menu.game_requested.connect(func(slot: int) -> void: started.append(slot))
	var quits: Array[bool] = []
	menu.quit_requested.connect(func() -> void: quits.append(true))

	_check(menu.current == "title" and _focused_text(menu) == "Start", "the title opens on Start (%s)" % _focused_text(menu))
	await _action("ui_down")
	_check(_focused_text(menu) == "Settings", "down moves to Settings")
	await _action("ui_down")
	_check(_focused_text(menu) == "Quit", "down moves to Quit")
	await _action("ui_accept")
	_check(quits.size() == 1, "Quit asks the game to quit")
	await _action("ui_up")
	await _action("ui_up")
	_check(_focused_text(menu) == "Start", "up returns to Start")

	# Slots: the used slot 2 shows its save and can be deleted after a confirmation.
	await _action("ui_accept")
	_check(menu.current == "slots", "Start opens the slots")
	_check(menu.slot_buttons[0].text.contains("New game") and menu.slot_buttons[1].text.contains("1:05:09"), "slots show their saves")
	_check(menu.delete_buttons[0].disabled and not menu.delete_buttons[1].disabled, "only a used slot can be deleted")
	await _action("ui_down")
	await _action("ui_right")
	_check(menu.focused() == menu.delete_buttons[1], "right from a used slot reaches its Delete")
	await _action("ui_accept")
	_check(menu.current == "confirm_delete" and _focused_text(menu) == "Cancel", "Delete asks first, Cancel is focused")
	await _action("ui_accept")
	_check(menu.current == "slots" and FileAccess.file_exists(SaveSlots.path(2)), "Cancel keeps the save")
	await _action("ui_accept")
	_check(menu.current == "confirm_delete", "Delete asks again")
	await _action("ui_cancel")
	_check(menu.current == "slots" and FileAccess.file_exists(SaveSlots.path(2)), "Back from the question keeps the save")
	menu.delete_buttons[1].grab_focus()
	await _action("ui_accept")
	await _action("ui_down")
	_check(_focused_text(menu) == "Delete", "down reaches the confirming Delete")
	await _action("ui_accept")
	_check(menu.current == "slots" and not FileAccess.file_exists(SaveSlots.path(2)), "confirming deletes the save")
	_check(menu.slot_buttons[1].text.contains("New game") and menu.delete_buttons[1].disabled, "the deleted slot reads New game")
	_check(menu.focused() == menu.slot_buttons[1], "focus returns to the slot")
	await _action("ui_cancel")
	_check(menu.current == "title", "Back leaves the slots")

	await _settings_pages(menu)
	_check(await _sweep(menu), "every control of every page can be reached by moving focus")

	menu.go_root("title")
	await _frames()
	await _action("ui_accept")
	menu.slot_buttons[2].grab_focus()
	await _frames()
	await _action("ui_accept")
	_check(started == [3] and SaveSlots.selected == 3, "choosing a slot starts the game with it")
	# The real scene change: a saved game 3 to continue in the slice.
	var save := SaveGame.new()
	save.area = "Castle outskirts"
	save.play_time = 3909.0
	save.currency = 120
	SaveSlots.write(3, save)
	menu.auto_change = true
	menu.slot_buttons[2].grab_focus()
	await _frames()
	await _action("ui_accept")
	for i in 40:
		await process_frame
		if current_scene != null and current_scene.get("pause_menu") != null:
			break
	await _frames()


# --- Settings ----------------------------------------------------------------------------------

func _settings_pages(menu: TitleMenu) -> void:
	menu.go_root("title")
	await _frames()
	await _action("ui_down")
	await _action("ui_accept")
	_check(menu.current == "settings" and _focused_text(menu) == "Video", "Settings opens its list on Video")
	await _action("ui_accept")
	_check(menu.current == "settings_video", "Video page")
	# Fullscreen: right turns it on, left off; Enter toggles; the window size steps and clamps.
	await _action("ui_right")
	_check(Settings.fullscreen(), "right turns fullscreen on")
	await _action("ui_left")
	_check(not Settings.fullscreen(), "left turns it off")
	await _action("ui_accept")
	_check(Settings.fullscreen(), "Enter flips a toggle")
	await _action("ui_accept")
	await _action("ui_down")
	await _action("ui_right")
	_check(Settings.resolution() == Vector2i(1366, 768), "right steps the window size to 1366 × 768 (%s)" % str(Settings.resolution()))
	await _action("ui_left")
	await _action("ui_left")
	_check(Settings.resolution() == Vector2i(1280, 720), "the size list stops at its ends")
	await _action("ui_down")
	await _action("ui_accept")
	_check(not Settings.vsync(), "Enter flips vsync")
	await _action("ui_down")
	await _action("ui_accept")
	_check(Settings.is_default(Settings.VIDEO), "Reset to defaults restores the video section")
	_check(menu.panel("settings_video").find_children("*", "ChoiceRow", true, false)[2].current_choice() == "On", "the row shows the restored vsync")
	await _action("ui_cancel")
	_check(menu.current == "settings", "Back from a page returns to the list")

	await _action("ui_down")
	await _action("ui_accept")
	_check(menu.current == "settings_audio", "Audio page")
	await _action("ui_left")
	await _action("ui_left")
	_check(is_equal_approx(Settings.volume("master"), 0.8), "left lowers master volume by 10% steps")
	await _action("ui_down")
	await _action("ui_right")
	await _action("ui_right")
	await _action("ui_right")
	_check(is_equal_approx(Settings.volume("music"), 1.0), "right raises music to the top and stops")
	await _action("ui_cancel")

	await _action("ui_down")
	await _action("ui_down")
	await _action("ui_accept")
	_check(menu.current == "settings_gameplay", "Gameplay page")
	await _action("ui_down")
	await _action("ui_accept")
	_check(not Settings.hitstop_enabled(), "Enter turns hitstop off")
	await _action("ui_cancel")

	await _action("ui_up")
	await _action("ui_accept")
	_check(menu.current == "settings_controls", "Controls page")
	await _controls(menu)
	await _action("ui_cancel")
	await _action("ui_cancel")
	_check(menu.current == "title", "Back twice returns to the title")


func _controls(menu: TitleMenu) -> void:
	var cell := menu.focused() as Button
	_check(cell != null and cell.text == Controls.key_label(Controls.MOVE_LEFT, 0), "the controls page starts on the first binding")
	await _action("ui_accept")
	_check(cell.text.begins_with("Press") and menu.settings.rebinder.is_listening(), "Enter starts listening for a key")
	await _action("ui_down")
	_check(menu.focused() == cell, "while listening, navigation is swallowed")
	await _key(KEY_Q)
	_check(Controls.keys[Controls.MOVE_LEFT][0] == KEY_Q and cell.text == "Q", "the next key is bound and shown")
	_check(FileAccess.file_exists(SETTINGS) and "Q" in FileAccess.get_file_as_string(SETTINGS), "the binding is saved")

	await _action("ui_accept")
	await _key(KEY_ESCAPE)
	_check(not menu.settings.rebinder.is_listening() and Controls.keys[Controls.MOVE_LEFT][0] == KEY_Q, "Esc cancels a rebind")
	_check(menu.current == "settings_controls", "Esc while listening does not leave the page")

	await _action("ui_right")
	_check(menu.focused() != cell, "right reaches the second key")
	await _key(KEY_DELETE)
	_check(Controls.keys[Controls.MOVE_LEFT][1] == Controls.NO_KEY, "Delete clears a second key")
	await _action("ui_right")
	var pad_cell := menu.focused() as Button
	_check(pad_cell != null and pad_cell.text == "D-pad left", "the pad cell shows the pad button (%s)" % pad_cell.text)
	await _action("ui_accept")
	await _pad(JOY_BUTTON_Y)
	_check(Controls.buttons[Controls.MOVE_LEFT] == JOY_BUTTON_Y and Controls.buttons[Controls.INTERACT] == JOY_BUTTON_DPAD_LEFT, "a pad button is bound and swaps with the action that had it")
	await _action("ui_accept")
	await _pad(JOY_BUTTON_START)
	_check(not menu.settings.rebinder.is_listening() and Controls.buttons[Controls.MOVE_LEFT] == JOY_BUTTON_Y, "pad Start cancels a pad rebind")

	for button: Button in menu.panel("settings_controls").find_children("*", "Button", true, false):
		if button.text == "Reset keyboard":
			button.pressed.emit()
	_check(Controls.keys[Controls.MOVE_LEFT] == [KEY_A, KEY_LEFT], "Reset keyboard restores the keys")
	_check(Controls.buttons[Controls.MOVE_LEFT] == JOY_BUTTON_Y, "Reset keyboard leaves the pad alone")
	for button: Button in menu.panel("settings_controls").find_children("*", "Button", true, false):
		if button.text == "Reset gamepad":
			button.pressed.emit()
	_check(Controls.is_default(), "Reset gamepad completes the defaults")
	_check(menu.panel("settings_controls").find_children("*", "Button", true, false)[0].text == "A", "the page shows the restored key")


## True when focus, moving by the four directions from each page's first control, reaches every
## enabled control of that page.
func _sweep(menu: MenuScreen) -> bool:
	var ok := true
	for page: String in menu.pages:
		menu.go_root(page)
		await _frames()
		var wanted: Array[Control] = []
		_focusables(menu.panel(page), wanted)
		var start := menu.focused()
		if start == null:
			failures.append("page %s has no focus on opening" % page)
			ok = false
			continue
		var seen := {start: true}
		var queue: Array[Control] = [start]
		while not queue.is_empty():
			var c: Control = queue.pop_back()
			for side: Side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
				var n := c.find_valid_focus_neighbor(side)
				if n != null and not seen.has(n):
					seen[n] = true
					queue.append(n)
		for c in wanted:
			if not seen.has(c):
				failures.append("page %s: %s cannot be reached" % [page, c.get("text") if c is Button else c.name])
				ok = false
	return ok


func _focusables(node: Node, out: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control and child.visible:
			if child.focus_mode == Control.FOCUS_ALL and not (child is BaseButton and child.disabled):
				out.append(child)
			_focusables(child, out)


# --- In the game: pause --------------------------------------------------------------------------

func _in_game() -> void:
	var main: Node = current_scene
	_check(main != null and main.get("pause_menu") is PauseMenu, "choosing a slot loads the slice with a pause menu")
	if main == null or not main.get("pause_menu") is PauseMenu:
		return
	var pause: PauseMenu = main.pause_menu
	pause.auto_change = false
	var keeper: SaveKeeper = main.keeper
	_check(keeper != null and keeper.slot == 3 and keeper.game.currency == 120, "the slot's save is loaded (currency %d)" % (keeper.game.currency if keeper else -1))
	_check(main.map_view != null, "the slice has a map")
	await _frames()
	_check(not paused and not pause.is_open(), "the game starts unpaused")

	await _key(KEY_ESCAPE)
	_check(pause.is_open() and paused, "Esc pauses and opens the menu")
	_check(_focused_text(pause) == "Resume", "the pause menu opens on Resume")
	await _action("ui_down")
	_check(_focused_text(pause) == "Map", "the pause menu offers Map")
	await _action("ui_accept")
	_check(main.map_view.is_open() and not pause.panel("pause").visible, "Map opens the map over a hidden menu")
	await _key(KEY_ESCAPE)
	_check(not main.map_view.is_open() and pause.is_open() and pause.panel("pause").visible and paused, "closing the map returns to the pause menu")
	_check(_focused_text(pause) == "Map", "focus is back on Map")
	await _action("ui_down")
	await _action("ui_accept")
	_check(pause.current == "settings", "Settings opens from the pause menu")
	await _pad(JOY_BUTTON_START)
	_check(pause.current == "pause" and pause.is_open(), "pad Start goes back a page")
	await _pad(JOY_BUTTON_START)
	_check(not pause.is_open() and not paused, "pad Start on the first page resumes")
	await _pad(JOY_BUTTON_START)
	_check(pause.is_open() and paused, "pad Start pauses")
	await _action("ui_cancel")
	_check(not pause.is_open() and not paused, "Back (Esc, pad B) on the first page resumes")

	await _key(KEY_TAB)
	_check(main.map_view.is_open() and not pause.is_open(), "Tab opens the map without the menu")
	await _key(KEY_ESCAPE)
	_check(not main.map_view.is_open() and not pause.is_open() and not paused, "Esc closes the map and does not also pause")

	# Quit to title saves first: the play time grows and the file is rewritten.
	var before := SaveSlots.load_slot(3).play_time
	var quits: Array[bool] = []
	pause.quit_to_title.connect(func() -> void: quits.append(true))
	await _key(KEY_ESCAPE)
	await _action("ui_down")
	await _action("ui_down")
	await _action("ui_down")
	_check(_focused_text(pause) == "Quit to title", "Quit to title is the last entry")
	pause.auto_change = true
	await _action("ui_accept")
	for i in 40:
		await process_frame
		if current_scene is Title:
			break
	_check(quits.size() == 1 and not paused, "Quit to title leaves the game unpaused")
	_check(SaveSlots.load_slot(3).play_time > before, "Quit to title saved the slot (play time %.2f → %.2f)" % [before, SaveSlots.load_slot(3).play_time])
	_check(current_scene is Title and SaveSlots.selected == 0, "back on the title with no slot chosen")
	await _frames()
	_check(current_scene is Title and current_scene.menu != null and current_scene.menu.current == "title", "the title shows its menu again")
