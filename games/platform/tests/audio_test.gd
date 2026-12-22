extends SceneTree
## P20: sound effects. Data first: every event names clips that exist, load and have a length, and
## every clip file is used by some event. Then the rules: PlayerMotor reports jumps, dodges and the
## start of a cling once, `Sfx` plays on the Effects bus, varies its clips, honours a cooldown,
## fades with distance from the hero and goes silent when the Effects volume is 0. Then the hooks in
## the real room (strike, jump, dodge, land, hurt, enemy death, telegraph, rest, pickup, hero
## death) and in the menus (move, confirm, back).

const DT := 1.0 / 60.0
const SETTINGS_FILE := "user://audio_test_settings.json"
const EVENTS := [
	"shot", "empty", "reload", "blast", "strike", "hit", "block", "hurt", "dodge", "jump", "land", "wall_cling", "telegraph",
	"shrine_rest", "pickup", "death_enemy", "death_hero", "menu_move", "menu_confirm", "menu_back",
]

var failures: PackedStringArray = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Never touch the player's real settings file.
	Settings.settings_path = SETTINGS_FILE
	Settings.forget()
	Settings.ensure()
	_data()
	_motor_events()
	await _node_rules()
	await _scene_hooks()
	await _menu_hooks()
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Audio tests: %s (%d checks)" % ["PASS" if failures.is_empty() else "%d failed" % failures.size(), checks])
	quit(0 if failures.is_empty() else 1)


# --- Data ------------------------------------------------------------------------------------

func _data() -> void:
	var cfg := Sfx.data()
	var used := {}
	for event: String in EVENTS:
		_check(cfg["events"].has(event), "audio.json has the event %s" % event)
		if not cfg["events"].has(event):
			continue
		var paths := Sfx.clip_paths(event)
		_check(not paths.is_empty(), "%s names at least one clip" % event)
		for path in paths:
			used[path] = true
			var stream := load(path) as AudioStream
			_check(stream != null and stream.get_length() > 0.0, "%s loads and has a length (%s)" % [path, event])
	for event: String in cfg["events"]:
		_check(EVENTS.has(event), "%s is a known event" % event)
	var dir := DirAccess.open(cfg["folder"])
	var on_disk := 0
	for f in dir.get_files():
		if f.ends_with(".ogg"):
			on_disk += 1
			_check(used.has(String(cfg["folder"]) + f), "%s is used by an event" % f)
	_check(on_disk == used.size(), "every event clip is a file in the folder (%d on disk, %d used)" % [on_disk, used.size()])
	_check(AudioServer.get_bus_index(cfg["bus"]) != -1, "the Effects bus exists")


# --- Motor events ----------------------------------------------------------------------------

class Counter:
	var jumps := 0
	var wall_jumps := 0
	var dodges := 0
	var clings := 0

	func watch(m: PlayerMotor) -> Counter:
		m.jumped.connect(func(from_wall: bool) -> void:
			if from_wall:
				wall_jumps += 1
			else:
				jumps += 1)
		m.dodged.connect(func() -> void: dodges += 1)
		m.clung.connect(func() -> void: clings += 1)
		return self


func _motor_events() -> void:
	var m := PlayerMotor.new()
	var c := Counter.new().watch(m)
	m.step(0.0, true, true, false, true, DT)
	_check(c.jumps == 1, "a jump from the floor is reported once (%d)" % c.jumps)
	for i in 5:
		m.step(0.0, false, true, false, false, DT)
	_check(c.jumps == 1, "holding jump reports no more")
	var d := PlayerMotor.new()
	var cd := Counter.new().watch(d)
	d.step(0.0, false, false, true, true, DT)
	_check(cd.dodges == 1 and cd.jumps == 0, "a dodge is reported once")
	for i in 5:
		d.step(0.0, false, false, false, true, DT)
	_check(cd.dodges == 1, "a dodge in progress reports no more")
	# Wall: a cling begins once while sliding; a jump off the wall is a wall jump.
	var w := PlayerMotor.new()
	w.wall_jump_enabled = true
	var cw := Counter.new().watch(w)
	w.velocity = Vector2(0.0, -2.0)
	for i in 20:
		w.step(1.0, false, false, false, false, DT, 1)
	_check(w.is_clinging() and cw.clings == 1, "a long cling is reported once (%d)" % cw.clings)
	w.step(1.0, true, true, false, false, DT, 1)
	_check(cw.wall_jumps == 1 and cw.jumps == 0, "a jump off the wall is a wall jump")
	var off := PlayerMotor.new()
	var coff := Counter.new().watch(off)
	off.velocity = Vector2(0.0, -2.0)
	for i in 20:
		off.step(1.0, false, false, false, false, DT, 1)
	_check(coff.clings == 0, "without the unlock there is no cling")


# --- The node --------------------------------------------------------------------------------

func _voice_playing(sfx: Sfx, event: String) -> AudioStreamPlayer:
	var paths := Sfx.clip_paths(event)
	for v in sfx.get_children():
		if v is AudioStreamPlayer and v.playing and v.stream != null and paths.has(v.stream.resource_path):
			return v
	return null


func _node_rules() -> void:
	var sfx := Sfx.new()
	root.add_child(sfx)
	await process_frame
	for event: String in EVENTS:
		sfx._last_time.clear()
		var ok := sfx.play(event)
		var voice := _voice_playing(sfx, event)
		_check(ok and voice != null, "%s plays one of its clips" % event)
		_check(voice != null and voice.bus == &"Effects", "%s plays on the Effects bus" % event)
		for v in sfx.get_children():
			if v is AudioStreamPlayer:
				v.stop()
	_check(not sfx.play("no_such_event"), "an unknown event plays nothing")
	# Variants differ from one play to the next.
	var seen := {}
	var repeated := false
	var previous := ""
	for i in 12:
		sfx._last_time.clear()
		sfx.play("strike")
		var path := sfx.last_clip
		seen[path] = true
		repeated = repeated or path == previous
		previous = path
	_check(seen.size() > 1 and not repeated, "strike varies its clips without repeating one back to back (%d clips)" % seen.size())
	# Cooldown.
	sfx._last_time.clear()
	_check(sfx.play("wall_cling") and not sfx.play("wall_cling"), "an event inside its cooldown is skipped")
	# Muting through the setting.
	var before := Settings.volume("effects")
	sfx._last_time.clear()
	Settings.set_value(Settings.AUDIO, "effects", 0.0, false)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")), "Effects volume 0 mutes the bus")
	_check(not sfx.play("hit") and not sfx.play("menu_confirm"), "with Effects at 0 nothing plays")
	Settings.set_value(Settings.AUDIO, "effects", before, false)
	sfx._last_time.clear()
	_check(sfx.play("hit"), "sound returns when the volume does (%.2f)" % before)
	sfx.free()
	await process_frame


# --- The room --------------------------------------------------------------------------------

func _start() -> Node3D:
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	return main


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _count(event: String) -> int:
	var sfx := root.get_node_or_null(Sfx.NODE_NAME) as Sfx
	return int(sfx.plays.get(event, 0)) if sfx != null else 0


func _fresh(sfx: Sfx) -> void:
	sfx._last_time.clear()


func _silence(sfx: Sfx) -> void:
	for v in sfx.get_children():
		if v is AudioStreamPlayer:
			v.stop()


func _release() -> void:
	for a: String in [Controls.MOVE_LEFT, Controls.MOVE_RIGHT, Controls.MELEE, Controls.JUMP, Controls.DODGE]:
		Input.action_release(a)


func _scene_hooks() -> void:
	var main := _start()
	await _frames(12)
	var hero: Player = main.get_node("Hero")
	var sfx := root.get_node_or_null(Sfx.NODE_NAME) as Sfx
	_check(sfx != null, "the game makes its Sfx node")
	if sfx == null:
		return
	# Movement: dodge, jump, landing.
	_fresh(sfx)
	var dodges := _count("dodge")
	Input.action_press(Controls.DODGE)
	await _frames(2)
	Input.action_release(Controls.DODGE)
	_check(_count("dodge") == dodges + 1, "dodging plays the dodge sound")
	await _frames(40)
	_fresh(sfx)
	var jumps := _count("jump")
	var lands := _count("land")
	Input.action_press(Controls.JUMP)
	await _frames(2)
	Input.action_release(Controls.JUMP)
	_check(_count("jump") == jumps + 1, "jumping plays the jump sound")
	var frames := 0
	while not hero.is_on_floor() and frames < 120:
		await physics_frame
		frames += 1
	await _frames(1)
	_check(_count("land") == lands + 1, "landing from a jump plays the landing sound")
	_check(_count("land") == lands + 1 and not (hero.velocity.y < -Sfx.land_min_fall()), "standing still plays no more landings")
	# Strike.
	_fresh(sfx)
	var strikes := _count("strike")
	hero.melee.press()
	await _frames(3)
	_check(_count("strike") == strikes + 1, "a swing plays the strike sound")
	await _frames(40)
	# Hurt.
	_fresh(sfx)
	var hurts := _count("hurt")
	hero.take_damage(1, hero.position.x + 1.0)
	_check(_count("hurt") == hurts + 1, "a blow that hurts plays the hurt sound")
	# A strike that lands: hit on the dummy.
	var dummy: TrainingDummy = null
	for n in main.get_tree().get_nodes_in_group(Combat.TARGETS):
		if n is TrainingDummy:
			dummy = n
	_check(dummy != null, "the room has a training dummy")
	if dummy != null:
		await _frames(60)
		hero.motor.reset()
		hero.position = Vector3(dummy.position.x - 1.2, dummy.position.y, 0.0)
		hero.facing = 1
		hero.velocity = Vector3.ZERO
		_fresh(sfx)
		var hits := _count("hit")
		hero.melee.press()
		await _frames(30)
		_check(_count("hit") >= hits + 1, "a strike that lands plays the hit sound")
	# Enemy death, heard near and not heard far away.
	var ordinary: Enemy = null
	var soldier: Enemy = null
	for e: Enemy in main.room.enemies:
		if e.kind == "hollow_soldier":
			soldier = e
		elif not e.is_boss() and ordinary == null:
			ordinary = e
	_check(ordinary != null, "the room has an ordinary enemy besides the soldier")
	hero.position = ordinary.position + Vector3(3.0, 0.0, 0.0)
	_fresh(sfx)
	var deaths := _count("death_enemy")
	ordinary.defeat()
	_check(_count("death_enemy") == deaths + 1, "a slain enemy nearby is heard")
	# Distance: full level near, quieter in between, silent beyond `far`.
	var hearing: Dictionary = Sfx.data()["hearing"]
	var base_db := float(Sfx.data()["events"]["death_enemy"]["db"])
	_silence(sfx)
	_fresh(sfx)
	_check(not sfx.play("death_enemy", hero.center() + Vector2(float(hearing["far"]) + 1.0, 0.0)), "a sound beyond the far distance is not heard")
	_fresh(sfx)
	var midway := (float(hearing["near"]) + float(hearing["far"])) * 0.5
	_check(sfx.play("death_enemy", hero.center() + Vector2(midway, 0.0)), "a sound midway is heard")
	var quiet := _voice_playing(sfx, "death_enemy")
	_check(quiet != null and quiet.volume_db < base_db - 3.0 and quiet.volume_db > base_db + float(hearing["far_db"]),
		"a sound midway is quieter than one nearby (%s dB)" % (quiet.volume_db if quiet != null else "none"))
	_silence(sfx)
	_fresh(sfx)
	_check(sfx.play("death_enemy", hero.center() + Vector2(float(hearing["near"]) - 1.0, 0.0)), "a sound inside the near distance is heard")
	var loud := _voice_playing(sfx, "death_enemy")
	_check(loud != null and is_equal_approx(loud.volume_db, base_db), "a sound inside the near distance is at full level")
	# Telegraph: a hollow soldier winding up its attack next to the hero.
	_check(soldier != null and not soldier.defeated, "the room has a living hollow soldier")
	if soldier != null and not soldier.defeated:
		hero.motor.reset()
		hero.velocity = Vector3.ZERO
		hero.position = Vector3(soldier.position.x - float(soldier.data["attack_range"]) * 0.5, soldier.position.y, 0.0)
		var tells := _count("telegraph")
		frames = 0
		while _count("telegraph") == tells and frames < 400:
			hero.health.points = hero.health.max_points
			_fresh(sfx)
			await physics_frame
			frames += 1
		_check(_count("telegraph") == tells + 1, "a soldier winding up plays the telegraph sound once (%d frames)" % frames)
	# Rest, pickup, death.
	_fresh(sfx)
	var rests := _count("shrine_rest")
	main.loop.rest_at(main.room.shrines[0])
	_check(_count("shrine_rest") == rests + 1, "resting at a shrine plays the rest sound")
	hero.motor.reset()
	hero.velocity = Vector3.ZERO
	main.loop.place_remains(hero.center(), 5)
	_fresh(sfx)
	var pickups := _count("pickup")
	await _frames(3)
	_check(_count("pickup") == pickups + 1, "recovering Remains plays the pickup sound")
	hero.health.points = 1
	hero.motor.reset()
	_fresh(sfx)
	var hurts_before := _count("hurt")
	var deaths_hero := _count("death_hero")
	hero.take_damage(1, hero.position.x + 1.0)
	_check(_count("death_hero") == deaths_hero + 1, "dying plays the hero's death sound")
	_check(_count("hurt") == hurts_before, "the killing blow is a death, not a hurt")
	_release()
	main.queue_free()
	await process_frame


# --- Menus -----------------------------------------------------------------------------------

func _menu_hooks() -> void:
	var sfx := root.get_node_or_null(Sfx.NODE_NAME) as Sfx
	if sfx == null:
		_check(false, "an Sfx node exists for the menu checks")
		return
	var menu := MenuScreen.new()
	root.add_child(menu)
	var column := menu.make_page("first", "Test")
	var pressed := [0]
	var button := menu.add_button(column, "Go", func() -> void: pressed[0] += 1)
	var row := ChoiceRow.new().setup("Choice", ["A", "B", "C"])
	column.add_child(row)
	menu.go_root("first")
	await process_frame
	_fresh(sfx)
	var confirms := _count("menu_confirm")
	button.pressed.emit()
	_check(pressed[0] == 1 and _count("menu_confirm") == confirms + 1, "pressing a menu button plays the confirm sound")
	_fresh(sfx)
	var moves := _count("menu_move")
	var down := InputEventAction.new()
	down.action = "ui_down"
	down.pressed = true
	menu._input(down)
	_check(_count("menu_move") == moves + 1, "moving down a menu plays the move sound")
	_fresh(sfx)
	row.set_index(1)
	_check(_count("menu_move") == moves + 2, "stepping a choice plays the move sound")
	_fresh(sfx)
	row.set_index(1)
	_check(_count("menu_move") == moves + 2, "a choice that did not change is silent")
	_fresh(sfx)
	var backs := _count("menu_back")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	menu._unhandled_input(cancel)
	_check(_count("menu_back") == backs + 1, "going back plays the back sound")
	menu.queue_free()
	await process_frame


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
