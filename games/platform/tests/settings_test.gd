extends SceneTree
## P12: the settings store. Values round-trip through the file (the controls section is kept); video
## and audio values are applied; bad or hand-edited values fall back to defaults; with hitstop off
## the hero's melee hit does not freeze it. Uses user://test_settings.json, never the real file.

const PATH := "user://test_settings.json"

var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Settings.settings_path = PATH
	Controls.settings_path = PATH
	_clean()
	Settings.forget()
	_defaults()
	_round_trip()
	_applied()
	_validation()
	_bad_files()
	_reset()
	await _hitstop_flag()
	_clean()
	Settings.forget()
	Controls.forget()
	Settings.settings_path = "user://settings.json"
	Controls.settings_path = "user://settings.json"
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Settings tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _clean() -> void:
	for suffix: String in ["", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _write(text: String) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _read() -> Dictionary:
	var json := JSON.new()
	json.parse(FileAccess.get_file_as_string(PATH))
	return json.data


func _restart() -> void:
	Settings.forget()
	Settings.ensure()


func _defaults() -> void:
	Settings.ensure()
	_check(not Settings.fullscreen(), "default is windowed")
	_check(Settings.resolution() == Vector2i(1280, 720), "default resolution 1280x720")
	_check(Settings.vsync(), "default vsync on")
	_check(Settings.antialiasing() == "msaa2", "default anti-aliasing is 2x")
	_check(root.msaa_3d == Viewport.MSAA_2X and Settings.last_antialiasing == "msaa2", "the default is applied to the viewport")
	_check(Settings.model_detail() == "standard", "default model detail is Standard")
	_check(is_equal_approx(Settings.volume("master"), 1.0), "default master volume 1")
	_check(Settings.hitstop_enabled() and Settings.screen_shake_enabled(), "default gameplay flags on")
	_check(Vector2i(1280, 720) in Settings.resolutions() and Vector2i(1920, 1080) in Settings.resolutions(),
		"the resolution list offers 1280x720 and 1920x1080")
	_check(Settings.is_default(), "fresh settings are the defaults")
	_check(not FileAccess.file_exists(PATH), "loading the defaults writes no file")


func _round_trip() -> void:
	_check(Settings.set_value("video", "fullscreen", true), "fullscreen accepted")
	_check(Settings.set_value("video", "resolution", [1920, 1080]), "1920x1080 accepted")
	_check(Settings.set_value("video", "vsync", false), "vsync accepted")
	_check(Settings.set_value("video", "antialiasing", "msaa2"), "2x anti-aliasing accepted")
	_check(Settings.set_value("video", "model_detail", "high"), "high model detail accepted")
	_check(Settings.set_value("audio", "music", 0.25), "music volume accepted")
	_check(Settings.set_value("audio", "effects", 0), "integer volume accepted")
	_check(Settings.set_value("gameplay", "hitstop", false), "hitstop flag accepted")
	_check(Settings.set_value("gameplay", "screen_shake", false), "screen shake flag accepted")
	Controls.forget()
	Controls.ensure()
	Controls.bind_key(Controls.JUMP, 1, KEY_Z)
	_check(Settings.set_value("video", "vsync", false), "a later save still works")
	_restart()
	_check(Settings.fullscreen(), "fullscreen survives a restart")
	_check(Settings.resolution() == Vector2i(1920, 1080), "resolution survives a restart")
	_check(not Settings.vsync(), "vsync survives a restart")
	_check(Settings.antialiasing() == "msaa2" and root.msaa_3d == Viewport.MSAA_2X, "anti-aliasing survives a restart and is applied")
	_check(Settings.model_detail() == "high", "model detail survives a restart")
	_check(is_equal_approx(Settings.volume("music"), 0.25), "music volume survives a restart")
	_check(is_equal_approx(Settings.volume("effects"), 0.0), "effects volume survives a restart")
	_check(not Settings.hitstop_enabled() and not Settings.screen_shake_enabled(), "gameplay flags survive a restart")
	Controls.forget()
	Controls.ensure()
	_check(Controls.keys[Controls.JUMP][1] == KEY_Z, "saving settings keeps the controls section")
	Settings.set_value("gameplay", "hitstop", true)
	var all := _read()
	_check(all.has("controls") and all.has("video") and all.has("audio") and all.has("gameplay"),
		"the file holds all four sections")


func _applied() -> void:
	_check(Settings.set_value("audio", "master", 0.5), "master volume set")
	_check(Settings.set_value("audio", "music", 0.0), "music silenced")
	_check(Settings.set_value("audio", "effects", 1.0), "effects volume set")
	var master := AudioServer.get_bus_index("Master")
	var music := AudioServer.get_bus_index("Music")
	var effects := AudioServer.get_bus_index("Effects")
	_check(music >= 0 and effects >= 0, "Music and Effects buses exist")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(0.5)), "master bus volume applied")
	_check(AudioServer.is_bus_mute(music), "zero volume mutes the music bus")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(effects), 0.0) and not AudioServer.is_bus_mute(effects),
		"full volume applied to the effects bus")
	_check(AudioServer.get_bus_send(music) == &"Master" and AudioServer.get_bus_send(effects) == &"Master",
		"Music and Effects feed Master")
	Settings.set_value("video", "vsync", false)
	_check(Settings.last_video["vsync"] == false, "vsync off applied")
	Settings.set_value("video", "vsync", true)
	_check(Settings.last_video["vsync"] == true, "vsync on applied")
	Settings.set_value("video", "fullscreen", true)
	_check(Settings.last_video["fullscreen"] == true, "fullscreen applied")
	Settings.set_value("video", "fullscreen", false)
	_check(Settings.last_video["fullscreen"] == false, "windowed applied")
	Settings.set_value("video", "resolution", [1366, 768])
	_check(Settings.last_video["size"] == Vector2i(1366, 768), "resolution applied to the window")
	Settings.set_value("video", "antialiasing", "off")
	_check(root.msaa_3d == Viewport.MSAA_DISABLED, "anti-aliasing off applied")
	Settings.set_value("video", "antialiasing", "msaa4")
	_check(root.msaa_3d == Viewport.MSAA_4X, "anti-aliasing 4x applied")


func _validation() -> void:
	var before := Settings.to_dict()
	_check(not Settings.set_value("video", "resolution", [1000, 500]), "a resolution not on offer is refused")
	_check(not Settings.set_value("video", "resolution", "big"), "a non-array resolution is refused")
	_check(not Settings.set_value("video", "fullscreen", "yes"), "a non-bool flag is refused")
	_check(not Settings.set_value("video", "antialiasing", "msaa16"), "an unknown anti-aliasing mode is refused")
	_check(not Settings.set_value("video", "antialiasing", 4), "a non-string anti-aliasing value is refused")
	_check(not Settings.set_value("video", "model_detail", "ultra"), "an unknown model detail is refused")
	_check(not Settings.set_value("video", "model_detail", true), "a non-string model detail is refused")
	_check(not Settings.set_value("audio", "master", "loud"), "a non-number volume is refused")
	_check(not Settings.set_value("audio", "treble", 0.5), "an unknown key is refused")
	_check(not Settings.set_value("cheats", "god", true), "an unknown section is refused")
	_check(Settings.to_dict() == before, "refused values change nothing")
	Settings.set_value("audio", "master", 7.0)
	_check(is_equal_approx(Settings.volume("master"), 1.0), "a volume above 1 is clamped")
	Settings.set_value("audio", "master", -3)
	_check(is_equal_approx(Settings.volume("master"), 0.0), "a volume below 0 is clamped")


func _bad_files() -> void:
	_write("{ not json")
	_restart()
	_check(Settings.is_default(), "a broken file gives the defaults")
	_write('{"video": {"fullscreen": "yes", "resolution": [1,1], "vsync": false}, "audio": 5, '
		+ '"gameplay": {"hitstop": false, "extra": 1}}')
	_restart()
	_check(not Settings.fullscreen(), "a bad flag falls back to its default")
	_check(Settings.resolution() == Vector2i(1280, 720), "a bad resolution falls back to its default")
	_check(not Settings.vsync(), "a good value next to bad ones is kept")
	_check(Settings.antialiasing() == "msaa2", "a missing anti-aliasing value gets its default")
	_check(Settings.model_detail() == "standard", "a missing model detail gets its default")
	_check(is_equal_approx(Settings.volume("music"), 0.8), "a non-section audio value gives the defaults")
	_check(not Settings.hitstop_enabled(), "a good gameplay value is kept")
	_check(not Settings.to_dict()["gameplay"].has("extra"), "unknown keys are dropped")
	_write("[1, 2]")
	_restart()
	_check(Settings.is_default(), "a file that is not an object gives the defaults")


func _reset() -> void:
	Settings.set_value("video", "vsync", false)
	Settings.set_value("audio", "music", 0.1)
	Settings.set_value("gameplay", "hitstop", false)
	Settings.reset("audio")
	_check(is_equal_approx(Settings.volume("music"), 0.8), "resetting audio restores its defaults")
	_check(not Settings.vsync() and not Settings.hitstop_enabled(), "resetting one section leaves the others")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.8)),
		"reset is applied")
	Settings.reset()
	_check(Settings.is_default(), "resetting everything restores the defaults")
	_restart()
	_check(Settings.is_default(), "a reset is saved")


## With hitstop off a melee hit must not freeze the hero; with it on it must.
func _hitstop_flag() -> void:
	for enabled: bool in [true, false]:
		Settings.set_value("gameplay", "hitstop", enabled)
		var level: Node = (load("res://src/main.tscn") as PackedScene).instantiate()
		root.add_child(level)
		await physics_frame
		var hero: Player = level.hero
		var dummy: Node = _first_dummy(level)
		if dummy == null:
			failures.append("no training dummy in the test room")
			level.queue_free()
			return
		hero.position = Vector3(dummy.position.x - 1.0, dummy.position.y, 0.0)
		hero.facing = 1
		hero.velocity = Vector3.ZERO
		hero.melee.press()
		var froze := false
		for i in 90:
			await physics_frame
			if hero._hitstop > 0.0:
				froze = true
				break
		_check(froze == enabled, "hitstop %s: a landed strike %s the hero" % [
			"on" if enabled else "off", "freezes" if enabled else "does not freeze"])
		level.queue_free()
		await process_frame


func _first_dummy(level: Node) -> Node:
	for n in get_nodes_in_group(Combat.TARGETS):
		return n
	return null
