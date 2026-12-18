extends SceneTree
## P30: difficulty presets (DESIGN §15). Each preset gives the §15 numbers (Warden 9/14/21, soldier
## 2/3/5, hero damage halved and doubled in half points, windups scaled); Story death keeps the
## currency; a change mid-game rescales the enemies at once without resetting anything; the save
## keeps the preset and an older save loads as Normal; the new-slot picker and the pause menu and
## Settings → Gameplay rows work by scripted input. Saves and settings go to test paths.

const DIR := "user://test_difficulty_saves"
const SETTINGS := "user://test_difficulty_settings.json"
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
	_data()
	_numbers()
	_windups()
	await _scene_numbers()
	await _scene_story_death()
	await _scene_change_mid_game()
	_save_format()
	await _scene_keeper()
	await _scene_picker()
	await _scene_pause_and_settings()
	Difficulty.set_preset(Difficulty.NORMAL)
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
	print("Difficulty tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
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


func _frames(n := FRAMES) -> void:
	for i in n:
		await process_frame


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


func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	await _frames()
	return main


func _end(main: Node) -> void:
	paused = false
	main.queue_free()
	current_scene = null
	await process_frame


func _enemy(main: Node, type: Variant) -> Enemy:
	for e: Enemy in (main.get("room") as TestRoom).enemies:
		if is_instance_of(e, type):
			return e
	return null


## One blow of `amount` whole points with the hurt invulnerability cleared first.
func _hit(hero: Player, amount := 1) -> void:
	hero.motor.reset()
	hero.take_damage(amount, hero.position.x - 1.0)


# --- Plain functions ---------------------------------------------------------------------------

func _data() -> void:
	var d := Difficulty.data()
	for p in Difficulty.PRESETS:
		_check(d.has(p), "data/difficulty.json has %s" % p)
		for key: String in ["name", "about", "damage_taken", "enemy_health", "windup", "keeps_currency"]:
			_check(d.get(p, {}).has(key), "%s has %s" % [p, key])
	_check(Difficulty.current == Difficulty.NORMAL, "the game starts on Normal")
	_check(Difficulty.is_preset("hard") and not Difficulty.is_preset("nightmare") and not Difficulty.is_preset(3), "only the three presets are known")


func _numbers() -> void:
	var warden := Enemy.load_type("gate_warden")["health"] as int
	var soldier := Enemy.load_type("hollow_soldier")["health"] as int
	var expect := {
		Difficulty.STORY: [9, 2, 1, 2],
		Difficulty.NORMAL: [14, 3, 2, 4],
		Difficulty.HARD: [21, 5, 4, 8],
	}
	for p: String in expect:
		Difficulty.set_preset(p)
		var e: Array = expect[p]
		_check(Difficulty.enemy_health(warden) == e[0], "%s: Warden health %d (got %d)" % [p, e[0], Difficulty.enemy_health(warden)])
		_check(Difficulty.enemy_health(soldier) == e[1], "%s: soldier health %d (got %d)" % [p, e[1], Difficulty.enemy_health(soldier)])
		_check(Difficulty.hero_damage(1) == e[2], "%s: a 1-point blow takes %d halves" % [p, e[2]])
		_check(Difficulty.hero_damage(2) == e[3], "%s: a 2-point blow takes %d halves" % [p, e[3]])
		_check(Difficulty.keeps_currency() == (p == Difficulty.STORY), "%s: keeps currency only on Story" % p)
	Difficulty.set_preset(Difficulty.NORMAL)
	_check(Difficulty.hero_damage(0) == 0, "no blow, no damage")


## Each type's windup starts at the preset's length.
func _windups() -> void:
	var scale := {Difficulty.STORY: 1.5, Difficulty.NORMAL: 1.0, Difficulty.HARD: 0.8}
	for p: String in scale:
		Difficulty.set_preset(p)
		var k: float = scale[p]
		var s := HollowSoldier.new()
		s.state = HollowSoldier.State.CHASE
		s.think(0.0, s.center() + Vector2(-1.0, 0.0), false)
		_check(s.state == HollowSoldier.State.WINDUP and is_equal_approx(s._time, 0.7 * k), "%s: soldier windup %.2f s (got %.2f)" % [p, 0.7 * k, s._time])
		var b := CarrionBat.new()
		b.think(0.0, b.center() + Vector2(-1.0, 0.0))
		_check(b.is_telegraphing() and is_equal_approx(b._time, 0.5 * k), "%s: bat shriek %.2f s (got %.2f)" % [p, 0.5 * k, b._time])
		var t := ShieldSentinel.new()
		t.state = ShieldSentinel.State.ADVANCE
		t.think(0.0, t.center() + Vector2(-1.0, 0.0), false)
		_check(t.state == ShieldSentinel.State.WINDUP and is_equal_approx(t._time, 0.6 * k), "%s: sentinel windup %.2f s (got %.2f)" % [p, 0.6 * k, t._time])
		var w := GateWarden.new()
		w.state = GateWarden.State.APPROACH
		w._pause = 0.0
		w.think(0.0, w.center() + Vector2(-1.0, 0.0), false)
		var raw: float = w.spec()["windup"]
		_check(w.state == GateWarden.State.WINDUP and is_equal_approx(w._time, raw * k), "%s: Warden windup %.2f s (got %.2f)" % [p, raw * k, w._time])
		# Active and recovery times are untouched by any preset.
		_check(is_equal_approx(float(s.data["swing"]), 0.15) and is_equal_approx(float(s.data["recovery"]), 0.8), "%s: soldier swing and recovery unchanged" % p)
		for e: Node in [s, b, t, w]:
			e.free()
	Difficulty.set_preset(Difficulty.NORMAL)


# --- Scenes ------------------------------------------------------------------------------------

func _scene_numbers() -> void:
	var expect := {
		Difficulty.STORY: [9, 2, 1],
		Difficulty.NORMAL: [14, 3, 2],
		Difficulty.HARD: [21, 5, 4],
	}
	for p: String in expect:
		Difficulty.set_preset(p)
		var main := await _start()
		var e: Array = expect[p]
		var warden := _enemy(main, GateWarden)
		var soldier := _enemy(main, HollowSoldier)
		_check(warden != null and warden.health.max_points == e[0] and warden.health.points == e[0], "%s: the Warden in the room has %d health" % [p, e[0]])
		_check(soldier != null and soldier.health.max_points == e[1], "%s: a soldier in the room has %d health" % [p, e[1]])
		var hero: Player = main.hero
		_check(hero.health.max_points == 10, "%s: the hero has five squares in half points" % p)
		_hit(hero)
		_check(hero.health.points == 10 - e[2], "%s: a 1-point blow takes %d halves (left %d)" % [p, e[2], hero.health.points])
		var fills: Array[float] = hero._display.fills()
		var left: int = 10 - int(e[2])
		var whole := left / 2
		var expected_fills: Array[float] = []
		for i in 5:
			expected_fills.append(1.0 if i < whole else (0.5 if i == whole and left % 2 == 1 else 0.0))
		_check(fills == expected_fills, "%s: the HUD shows %s (got %s)" % [p, expected_fills, fills])
		await _end(main)
	Difficulty.set_preset(Difficulty.NORMAL)


func _scene_story_death() -> void:
	for p: String in [Difficulty.STORY, Difficulty.NORMAL]:
		Difficulty.set_preset(p)
		var main := await _start()
		var loop: ShrineLoop = main.loop
		var hero: Player = main.hero
		loop.wallet.add(12)
		hero.health.points = 1
		_hit(hero)
		if p == Difficulty.STORY:
			_check(loop.wallet.carried == 12 and loop.remains == null, "Story: dying keeps the currency and drops no Remains")
		else:
			_check(loop.wallet.carried == 0 and loop.remains_amount() == 12, "Normal: dying drops the currency as Remains")
		_check(hero.health.points == hero.health.max_points, "%s: the hero respawns with full health" % p)
		await _end(main)
	Difficulty.set_preset(Difficulty.NORMAL)


## Normal → Hard → Story in one session: health rescales at once, kept in proportion, nothing resets.
func _scene_change_mid_game() -> void:
	Difficulty.set_preset(Difficulty.NORMAL)
	var main := await _start()
	var warden := _enemy(main, GateWarden)
	var soldier := _enemy(main, HollowSoldier)
	var loop: ShrineLoop = main.loop
	var hero: Player = main.hero
	loop.wallet.add(7)
	for i in 7:
		warden.take_strike(Vector2(1.0, 0.0), 1, warden.center() - Vector2(1.0, 0.0))
	_check(warden.health.points == 7, "the Warden is at half health on Normal")
	var at := warden.position
	_hit(hero)
	var hero_points := hero.health.points
	Difficulty.set_preset(Difficulty.HARD)
	_check(warden.health.max_points == 21 and warden.health.points == 11, "Hard at once: Warden 11 / 21 (got %d / %d)" % [warden.health.points, warden.health.max_points])
	_check(soldier.health.max_points == 5 and soldier.health.points == 5, "an unhurt soldier goes to full Hard health")
	_check(warden.position == at and not warden.defeated, "the change resets no enemy")
	_check(loop.wallet.carried == 7 and hero.health.points == hero_points, "the change keeps currency and the hero's health")
	_hit(hero)
	_check(hero.health.points == hero_points - 4, "the next blow already hurts at Hard (two squares)")
	Difficulty.set_preset(Difficulty.STORY)
	_check(warden.health.max_points == 9 and warden.health.points == 5, "Story at once: Warden 5 / 9 (got %d / %d)" % [warden.health.points, warden.health.max_points])
	warden.health.points = 1
	Difficulty.set_preset(Difficulty.HARD)
	_check(warden.health.points >= 1 and not warden.defeated, "a change never defeats an enemy")
	_check(is_equal_approx(Difficulty.windup(0.6), 0.48), "windups are Hard after the change")
	await _end(main)
	Difficulty.set_preset(Difficulty.NORMAL)


func _save_format() -> void:
	var s := SaveGame.new()
	_check(s.difficulty == Difficulty.NORMAL, "a new save is Normal unless set")
	s.difficulty = Difficulty.HARD
	var back := SaveGame.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check(back != null and back.difficulty == Difficulty.HARD, "the preset is saved and read back")
	var old := s.to_dict()
	old["format"] = 1
	old.erase("difficulty")
	var loaded := SaveGame.from_dict(old)
	_check(loaded != null and loaded.difficulty == Difficulty.NORMAL, "a format 1 save loads as Normal")
	var bad := s.to_dict()
	bad.erase("difficulty")
	_check(SaveGame.from_dict(bad) == null, "a format 2 save without a difficulty is refused")


## The keeper sets the slot's preset on load and saves a later change.
func _scene_keeper() -> void:
	var s := SaveGame.new()
	s.area = "Test room"
	s.difficulty = Difficulty.STORY
	SaveSlots.write(1, s)
	var old := SaveGame.new().to_dict()
	old["format"] = 1
	old.erase("difficulty")
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(SaveSlots.path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()

	Difficulty.set_preset(Difficulty.HARD)
	SaveSlots.selected = 1
	var main := await _start()
	_check(Difficulty.current == Difficulty.STORY, "loading a Story slot sets Story")
	_check(_enemy(main, GateWarden).health.max_points == 9, "and its enemies are Story strength")
	Difficulty.set_preset(Difficulty.HARD)
	(main.keeper as SaveKeeper).save_now()
	_check(SaveSlots.load_slot(1).difficulty == Difficulty.HARD, "a change is kept by the next save")
	await _end(main)

	SaveSlots.selected = 2
	main = await _start()
	_check(Difficulty.current == Difficulty.NORMAL, "an older save plays as Normal")
	(main.keeper as SaveKeeper).save_now()
	_check(SaveSlots.load_slot(2).difficulty == Difficulty.NORMAL, "and saves in the new format as Normal")
	await _end(main)

	Difficulty.set_preset(Difficulty.HARD)
	SaveSlots.selected = 3
	main = await _start()
	_check(Difficulty.current == Difficulty.HARD and (main.keeper as SaveKeeper).game.difficulty == Difficulty.HARD, "a new slot takes the picked preset")
	await _end(main)
	SaveSlots.selected = 0
	Difficulty.set_preset(Difficulty.NORMAL)
	_clean()


## The title's new-slot picker: Normal preselected, Story picked by scripted input; a used slot skips it.
func _scene_picker() -> void:
	var title: Title = (load(Title.SCENE) as PackedScene).instantiate()
	root.add_child(title)
	current_scene = title
	await _frames()
	var menu := title.menu
	menu.auto_change = false
	var started: Array[int] = []
	menu.game_requested.connect(func(slot: int) -> void: started.append(slot))
	menu.go(TitleMenu.SLOTS_PAGE)
	await _frames()
	await _action("ui_accept")
	_check(menu.current == TitleMenu.DIFFICULTY_PAGE and started.is_empty(), "an empty slot opens the difficulty picker")
	_check(menu.focused() == menu.difficulty_buttons[1], "Normal is preselected")
	await _action("ui_up")
	_check(menu.focused() == menu.difficulty_buttons[0], "up reaches Story")
	await _action("ui_accept")
	_check(started == [1] and Difficulty.current == Difficulty.STORY, "picking Story starts slot 1 on Story")

	var s := SaveGame.new()
	s.difficulty = Difficulty.HARD
	SaveSlots.write(2, s)
	menu.go_root(TitleMenu.SLOTS_PAGE)
	await _frames()
	menu.slot_buttons[1].grab_focus()
	await _frames()
	await _action("ui_accept")
	_check(started == [1, 2] and menu.current == TitleMenu.SLOTS_PAGE, "a used slot continues without the picker")
	# The title's Gameplay page has no difficulty row: difficulty belongs to a slot.
	_check(menu.settings.difficulty == null, "the title's settings do not change difficulty")
	title.queue_free()
	current_scene = null
	await process_frame
	Difficulty.set_preset(Difficulty.NORMAL)
	_clean()


func _scene_pause_and_settings() -> void:
	Difficulty.set_preset(Difficulty.NORMAL)
	var main := await _start()
	var pause: PauseMenu = main.pause_menu
	pause.auto_change = false
	var warden := _enemy(main, GateWarden)
	await _key(KEY_ESCAPE)
	_check(pause.is_open(), "Esc opens the pause menu")
	_check(pause.difficulty != null and pause.difficulty.current_choice() == "Normal", "the pause menu shows the current difficulty")
	pause.difficulty.grab_focus()
	await _frames()
	await _action("ui_right")
	_check(Difficulty.current == Difficulty.HARD and warden.health.max_points == 21, "right on the pause row picks Hard and applies at once")
	pause.go(SettingsPages.PAGE)
	await _frames()
	pause.go(SettingsPages.GAMEPLAY_PAGE)
	await _frames()
	var row := pause.settings.difficulty
	_check(row != null and pause.focused() == row, "Settings → Gameplay opens on its difficulty row")
	_check(row != null and row.current_choice() == "Hard", "it shows the preset picked on the pause page")
	await _action("ui_left")
	await _action("ui_left")
	_check(Difficulty.current == Difficulty.STORY and warden.health.max_points == 9, "left twice picks Story and applies at once")
	await _action("ui_cancel")
	await _action("ui_cancel")
	_check(pause.current == PauseMenu.PAGE and pause.difficulty.current_choice() == "Story", "back on the pause page the row reads Story")
	await _key(KEY_ESCAPE)
	_check(not pause.is_open() and not paused, "Esc resumes")
	await _end(main)
	Difficulty.set_preset(Difficulty.NORMAL)
