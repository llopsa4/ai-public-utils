extends SceneTree
## P22: music. Data first: every track exists, loads, loops and has a length. Then the rules: the
## right track per situation (title, outskirts, boss while the Warden fights, back to the outskirts
## when it is defeated or the hero dies), a crossfade that ends with exactly one track audible, and
## Music volume 0 muting it. Then the hooks in the real scenes (Main, Title).

const DT := 1.0 / 60.0
const SETTINGS_FILE := "user://music_test_settings.json"
const TRACKS := ["title", "outskirts", "gate_warden"]

var failures: PackedStringArray = []
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Settings.settings_path = SETTINGS_FILE
	Settings.forget()
	Settings.ensure()
	_data()
	await _rules()
	await _scenes()
	if FileAccess.file_exists(SETTINGS_FILE):
		DirAccess.remove_absolute(SETTINGS_FILE)
	for failure in failures:
		printerr("FAIL: ", failure)
	print("Music tests: %s (%d checks)" % ["PASS" if failures.is_empty() else "%d failed" % failures.size(), checks])
	quit(0 if failures.is_empty() else 1)


func _data() -> void:
	var cfg: Dictionary = Sfx.data()["music"]
	_check(AudioServer.get_bus_index(cfg["bus"]) != -1, "the Music bus exists")
	for track: String in TRACKS:
		_check(cfg["tracks"].has(track), "audio.json has the track %s" % track)
		var path := String(cfg["folder"]) + String(cfg["tracks"][track]["file"]) + ".ogg"
		var stream := load(path) as AudioStreamOggVorbis
		_check(stream != null and stream.get_length() > 5.0, "%s loads and has a length" % path)
		_check(stream != null and stream.loop, "%s loops" % path)
		_check(float(cfg["tracks"][track]["fade"]) > 0.0, "%s has a fade time" % track)
	_check(cfg["tracks"].size() == TRACKS.size(), "no unknown tracks")
	var dir := DirAccess.open(cfg["folder"])
	var on_disk := 0
	for f in dir.get_files():
		if f.ends_with(".ogg"):
			on_disk += 1
	_check(on_disk == TRACKS.size(), "every music file is a track (%d on disk)" % on_disk)


func _fade(music: Music, seconds: float) -> void:
	for i in int(ceil(seconds / DT)):
		music.step(DT)


func _only(music: Music, track: String) -> bool:
	var a := music.audible()
	return a.size() == 1 and a[0] == track


func _rules() -> void:
	var music := Music.new()
	root.add_child(music)
	await process_frame
	_check(music.audible().is_empty(), "nothing plays before a scene asks")
	music.scene_track = "title"
	_fade(music, 0.2)
	_check(music.audible() == ["title"], "the title track starts")
	_check(music.level("title") > 0.0 and music.level("title") < 1.0, "it fades in rather than starting loud")
	_fade(music, 3.0)
	_check(_only(music, "title") and is_equal_approx(music.level("title"), 1.0), "the title track is at full level")
	var p: AudioStreamPlayer = music._players["title"]
	_check(p.bus == &"Music", "music plays on the Music bus")

	# Title -> outskirts: both play during the fade, one when it ends.
	music.scene_track = "outskirts"
	_fade(music, 1.0)
	_check(music.audible().size() == 2, "both tracks play while crossfading")
	_check(music.level("title") > 0.0 and music.level("outskirts") > 0.0, "one fades out as the other fades in")
	_fade(music, 3.0)
	_check(_only(music, "outskirts"), "the crossfade ends with one track audible")
	_check(not (music._players["title"] as AudioStreamPlayer).playing, "the old track is stopped")

	# A boss that fights takes over; defeat or a reset brings the outskirts back.
	var warden := GateWarden.new(Vector2.ZERO)
	var bat := Enemy.new("hollow_soldier", Vector2.ZERO)
	music.bosses = [bat, warden]
	_fade(music, 1.0)
	_check(_only(music, "outskirts"), "a sleeping Warden does not start the boss track")
	warden.engaged = true
	_check(music.wanted() == "gate_warden", "an awake Warden wants the boss track")
	_fade(music, 0.3)
	_check(music.level("gate_warden") > 0.3, "the boss track comes in quickly (%.2f)" % music.level("gate_warden"))
	_fade(music, 3.0)
	_check(_only(music, "gate_warden"), "the boss track plays alone after its fade")
	warden.reset()
	_check(not warden.fighting() and music.wanted() == "outskirts", "the hero dying (enemies reset) ends the boss track")
	_fade(music, 4.0)
	_check(_only(music, "outskirts"), "the outskirts return")
	warden.engaged = true
	_fade(music, 3.0)
	_check(_only(music, "gate_warden"), "a second fight brings the boss track back")
	warden.set_down()
	_check(not warden.fighting() and music.wanted() == "outskirts", "defeating the Warden ends the boss track")
	_fade(music, 4.0)
	_check(_only(music, "outskirts"), "the outskirts return after the victory")
	warden.free()
	bat.free()
	_check(music.wanted() == "outskirts", "a freed boss is ignored")
	_fade(music, 0.1)

	# Interrupted fade: asking for the title while the boss track is still coming in never leaves
	# more than the faded tracks playing, and ends clean.
	music.scene_track = "title"
	_fade(music, 0.5)
	music.scene_track = "outskirts"
	_fade(music, 6.0)
	_check(_only(music, "outskirts"), "changing your mind mid-fade still ends with one track")

	# Volume setting.
	var before := Settings.volume("music")
	Settings.set_value(Settings.AUDIO, "music", 0.0, false)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Music volume 0 mutes the bus")
	_check(music.is_muted() and music.audible().is_empty(), "with Music at 0 nothing is audible")
	Settings.set_value(Settings.AUDIO, "music", before, false)
	_check(_only(music, "outskirts"), "music returns when the volume does (%.2f)" % before)
	music.free()
	await process_frame


func _scenes() -> void:
	# The title asks for its track.
	var title: Node = (load("res://src/ui/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await process_frame
	await process_frame
	var music := root.get_node_or_null(Music.NODE_NAME) as Music
	_check(music != null, "the title makes the Music node")
	if music == null:
		title.queue_free()
		return
	_check(music.scene_track == "title" and music.bosses.is_empty(), "the title asks for the title track")
	_fade(music, 4.0)
	_check(_only(music, "title"), "the title track plays on the title screen")
	title.queue_free()
	await process_frame

	# The game asks for the outskirts and watches its bosses.
	var main: Node3D = (load("res://src/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_check(music.scene_track == "outskirts", "the game asks for the outskirts track")
	var warden: GateWarden
	for e: Enemy in main.room.enemies:
		if e is GateWarden:
			warden = e
	_check(warden != null and music.bosses.has(warden), "the game gives the Warden to the music")
	_fade(music, 4.0)
	_check(_only(music, "outskirts"), "the outskirts track plays in the game")
	# Waking the Warden with a blow starts the boss track.
	if warden != null:
		warden._on_struck(Vector2.RIGHT)
		_check(music.wanted() == "gate_warden", "waking the Warden asks for the boss track")
		_fade(music, 3.0)
		_check(_only(music, "gate_warden"), "the boss track plays during the fight")
		main.loop._on_hero_died()
		_fade(music, 4.0)
		_check(_only(music, "outskirts"), "dying in the fight returns to the outskirts track")
	# Scene change: music keeps the node; leaving the game for the title clears the bosses.
	main.queue_free()
	await process_frame
	var title2: Node = (load("res://src/ui/title.tscn") as PackedScene).instantiate()
	root.add_child(title2)
	await process_frame
	_check(music.scene_track == "title" and music.bosses.is_empty(), "back at the title the music asks for the title track")
	title2.queue_free()
	await process_frame
	music.free()
	await process_frame


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(description)
