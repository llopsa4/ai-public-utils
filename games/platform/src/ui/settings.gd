class_name Settings
extends RefCounted
## The player's settings (P12, DESIGN §13), kept in `user://settings.json` (%APPDATA%/Platform in the
## export) apart from the save slots. Defaults come from `data/settings.json`.
##
## Sections: "video" (fullscreen, resolution, vsync, antialiasing, model_detail), "audio" (master, music, effects volume 0..1)
## and "gameplay" (screen_shake, hitstop). The "controls" section belongs to `Controls`; both writers
## read the file, replace only their own section and keep the rest. A section or value that is
## missing, of the wrong type or not on offer falls back to its default, so a hand-edited file
## never breaks the game.
##
## `ensure()` loads the file once and applies it. Every `set_value` validates, applies that
## section's effect immediately and saves. Fullscreen uses the desktop size; the resolution list
## applies to the window. A resolution or fullscreen flag on the command line (`--resolution`,
## `--fullscreen`, `--windowed`) wins over the file at startup.

const DATA_PATH := "res://data/settings.json"
const VIDEO := "video"
const AUDIO := "audio"
const GAMEPLAY := "gameplay"
const SECTIONS: Array[String] = [VIDEO, AUDIO, GAMEPLAY]
## Audio key -> bus name. Music and Effects come from `default_bus_layout.tres`.
const BUSES := {"master": "Master", "music": "Music", "effects": "Effects"}
const MUTED_DB := -80.0
const VIDEO_ARGS: Array[String] = ["--resolution", "--fullscreen", "--windowed", "-f", "-w"]
## Anti-aliasing choices (video "antialiasing") -> MSAA level on the root viewport. Godot's
## Compatibility renderer has no FXAA or TAA, so multisampling is all there is.
const ANTIALIASING := {
	"off": Viewport.MSAA_DISABLED,
	"msaa2": Viewport.MSAA_2X,
	"msaa4": Viewport.MSAA_4X,
}

## The settings file; tests point it elsewhere.
static var settings_path := "user://settings.json"
## section -> {key: value}, always complete once loaded.
static var values := {}
## What the last apply_video asked of the window: fullscreen, size, vsync. Tests read it because the
## headless display cannot report window state.
static var last_video := {}
## The anti-aliasing choice the last apply_antialiasing used.
static var last_antialiasing := ""
static var _loaded := false


## Loads the file once and applies everything; later calls do nothing.
static func ensure() -> void:
	if _loaded:
		return
	_loaded = true
	values = defaults()
	load_settings()
	apply_all(true)


## Forgets everything in memory, as if the game had just started (tests use it for "restart").
static func forget() -> void:
	_loaded = false
	values = {}


## The shipped defaults: the three sections, with the resolution as whole numbers.
static func defaults() -> Dictionary:
	var raw := _raw()
	var out := {}
	for s in SECTIONS:
		out[s] = raw.get(s, {}).duplicate(true)
	var r: Array = out[VIDEO]["resolution"]
	out[VIDEO]["resolution"] = [int(r[0]), int(r[1])]
	return out


## Resolutions on offer, as Vector2i, smallest first.
static func resolutions() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for r: Variant in _raw().get("resolutions", []):
		out.append(Vector2i(int(r[0]), int(r[1])))
	return out


static func _raw() -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(DATA_PATH)) == OK and typeof(json.data) == TYPE_DICTIONARY:
		return json.data
	return {}


static func get_value(section: String, key: String) -> Variant:
	ensure()
	return values.get(section, {}).get(key)


## Validates and stores one value, applies its section and saves. False (nothing changed) when the
## section or key is unknown or the value is not allowed.
static func set_value(section: String, key: String, value: Variant, persist := true) -> bool:
	ensure()
	if not values.has(section) or not values[section].has(key):
		return false
	var clean: Variant = _clean(section, key, value)
	if clean == null:
		return false
	values[section][key] = clean
	_apply_section(section)
	if persist:
		save_settings()
	return true


## Back to the defaults for one section, or for all three when `section` is empty.
static func reset(section := "", persist := true) -> void:
	ensure()
	var fresh := defaults()
	for s in SECTIONS:
		if section == "" or section == s:
			values[s] = fresh[s]
			_apply_section(s)
	if persist:
		save_settings()


static func is_default(section := "") -> bool:
	ensure()
	var fresh := defaults()
	for s in SECTIONS:
		if (section == "" or section == s) and values[s] != fresh[s]:
			return false
	return true


# --- Typed reads -------------------------------------------------------------------------------

static func fullscreen() -> bool:
	return get_value(VIDEO, "fullscreen")


static func resolution() -> Vector2i:
	var r: Array = get_value(VIDEO, "resolution")
	return Vector2i(int(r[0]), int(r[1]))


static func vsync() -> bool:
	return get_value(VIDEO, "vsync")


## "off", "msaa2" or "msaa4".
static func antialiasing() -> String:
	return get_value(VIDEO, "antialiasing")


## "standard" or "high"; `ModelDetail` picks the model files from it.
static func model_detail() -> String:
	return get_value(VIDEO, "model_detail")


## Linear volume 0..1 for "master", "music" or "effects".
static func volume(key: String) -> float:
	return float(get_value(AUDIO, key))


static func hitstop_enabled() -> bool:
	return get_value(GAMEPLAY, "hitstop")


## Read by `ScreenShake` (src/fx/): off means the camera never moves.
static func screen_shake_enabled() -> bool:
	return get_value(GAMEPLAY, "screen_shake")


# --- Applying ----------------------------------------------------------------------------------

## Applies video and audio. At startup a video flag on the command line keeps the window as launched.
static func apply_all(startup := false) -> void:
	apply_audio()
	apply_antialiasing()
	if not (startup and _video_on_command_line()):
		apply_video()


static func apply_video() -> void:
	ensure()
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen() else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	var size := resolution()
	last_video = {"fullscreen": fullscreen(), "size": size, "vsync": vsync()}
	# A window the player has moved stays put unless its size really changes.
	if mode == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_size() != size:
		DisplayServer.window_set_size(size)
		var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		DisplayServer.window_set_position(area.position + (area.size - size) / 2)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync() else DisplayServer.VSYNC_DISABLED)


## Sets multisampling on the root viewport. Unlike the window, a command-line flag never overrides it.
static func apply_antialiasing() -> void:
	ensure()
	last_antialiasing = antialiasing()
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.msaa_3d = ANTIALIASING[last_antialiasing]


static func apply_audio() -> void:
	ensure()
	_ensure_buses()
	for key: String in BUSES:
		var index := AudioServer.get_bus_index(BUSES[key])
		var v := volume(key)
		AudioServer.set_bus_mute(index, v <= 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(v) if v > 0.0 else MUTED_DB)


# --- File --------------------------------------------------------------------------------------

## The three sections as they go into the file.
static func to_dict() -> Dictionary:
	ensure()
	var out := {}
	for s in SECTIONS:
		out[s] = values[s].duplicate(true)
	return out


## Applies the file's sections over the defaults, value by value.
static func from_dict(data: Variant) -> void:
	values = defaults()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for s in SECTIONS:
		var part: Variant = data.get(s)
		if typeof(part) != TYPE_DICTIONARY:
			continue
		for key: String in values[s]:
			if part.has(key):
				var clean: Variant = _clean(s, key, part[key])
				if clean != null:
					values[s][key] = clean


static func load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(settings_path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	from_dict(json.data)


## Writes the three sections into the settings file, keeping every other section (the controls).
static func save_settings() -> bool:
	var all := {}
	if FileAccess.file_exists(settings_path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(settings_path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			all = json.data
	all.merge(to_dict(), true)
	DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())
	var temp := settings_path + ".tmp"
	var f := FileAccess.open(temp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(all, "\t"))
	f.close()
	return DirAccess.rename_absolute(temp, settings_path) == OK


# --- Internals ---------------------------------------------------------------------------------

## The normalised value, or null when it is not allowed for that key.
static func _clean(section: String, key: String, value: Variant) -> Variant:
	match section:
		VIDEO:
			match key:
				"fullscreen", "vsync":
					return value if typeof(value) == TYPE_BOOL else null
				"resolution":
					return _clean_resolution(value)
				"antialiasing":
					return value if typeof(value) == TYPE_STRING and ANTIALIASING.has(value) else null
				"model_detail":
					return value if typeof(value) == TYPE_STRING and value in ModelDetail.CHOICES else null
		AUDIO:
			if typeof(value) in [TYPE_INT, TYPE_FLOAT]:
				return clampf(float(value), 0.0, 1.0)
		GAMEPLAY:
			return value if typeof(value) == TYPE_BOOL else null
	return null


static func _clean_resolution(value: Variant) -> Variant:
	var size := Vector2i.ZERO
	if typeof(value) == TYPE_VECTOR2I:
		size = value
	elif typeof(value) == TYPE_ARRAY and value.size() == 2 \
			and typeof(value[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(value[1]) in [TYPE_INT, TYPE_FLOAT]:
		size = Vector2i(int(value[0]), int(value[1]))
	else:
		return null
	return [size.x, size.y] if size in resolutions() else null


static func _apply_section(section: String) -> void:
	match section:
		VIDEO:
			apply_video()
			apply_antialiasing()
			# Not in apply_all: a model being built may be what loads the settings.
			ModelDetail.refresh()
		AUDIO:
			apply_audio()


static func _video_on_command_line() -> bool:
	for arg in OS.get_cmdline_args():
		if arg in VIDEO_ARGS:
			return true
	# Godot consumes these flags itself, so they never show up in the list above: judge by the window
	# it opened. A window that is not a plain window of the project's size was asked for on the command line.
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return true
	var base := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	return DisplayServer.get_name() != "headless" and DisplayServer.window_get_size() != base


static func _ensure_buses() -> void:
	for name: String in BUSES.values():
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, name)
			AudioServer.set_bus_send(index, "Master")
