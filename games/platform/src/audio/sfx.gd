class_name Sfx
extends Node
## Sound effects (P20, DESIGN §14): plays named events on the Effects bus. One `Sfx` node lives under
## the scene root, so it survives scene changes and plays while the game is paused (menus). Game code
## calls `Sfx.emit(self, "hit")` and needs no setup; the node is made on first use. A world event can
## pass where it happened: it is then quieter with distance from the hero and silent far away.
## Events, their clips and their levels: data/audio.json (clips from art/audio/sfx/, see PROVENANCE).
## The Effects volume setting (Settings) acts on the bus; at 0 the bus is muted and nothing plays.

const DATA_PATH := "res://data/audio.json"
const NODE_NAME := "Sfx"

## Static, so the file is read once however many Sfx nodes tests make.
static var _data: Dictionary = {}

## How many times each event has played; tests read it.
var plays := {}
## The most recent event that played, "" before the first.
var last_event := ""
## The clip file of the most recent play, "" before the first.
var last_clip := ""

var _voices: Array[AudioStreamPlayer] = []
var _streams := {}
var _last_variant := {}
var _last_time := {}
var _rng := RandomNumberGenerator.new()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data


## The Sfx under the scene root, created on first use (the root is busy while a scene is being set
## up, so the node joins a moment later; an event asked for before then is dropped). Null when
## `anchor` is not in a tree.
static func of(anchor: Node) -> Sfx:
	if anchor == null or not anchor.is_inside_tree():
		return null
	var root := anchor.get_tree().root
	var found := root.get_node_or_null(NODE_NAME) as Sfx
	if found != null:
		return found
	var sfx := Sfx.new()
	root.add_child.call_deferred(sfx)
	return sfx


## `Sfx.of(anchor)` and play, for hooks in game code. `at` is where a world event happened.
static func emit(anchor: Node, event: String, at := Vector2.INF) -> bool:
	var sfx := of(anchor)
	return sfx != null and sfx.play(event, at)


## The fall speed (m/s) from which a landing makes a sound.
static func land_min_fall() -> float:
	return float(data()["land_min_fall"])


func _init() -> void:
	name = NODE_NAME
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()


func _ready() -> void:
	var cfg := data()
	if AudioServer.get_bus_index(String(cfg["bus"])) == -1:
		Settings.apply_audio()  # makes the Music and Effects buses when the layout did not load
	for i in int(cfg["voices"]):
		var voice := AudioStreamPlayer.new()
		voice.bus = String(cfg["bus"])
		add_child(voice)
		_voices.append(voice)


## Plays one clip of `event`. False when nothing played: unknown event, not in the tree yet, the
## Effects bus muted, too soon after the last of this event, or too far from the hero to hear.
func play(event: String, at := Vector2.INF) -> bool:
	var cfg := data()
	var spec: Dictionary = cfg["events"].get(event, {})
	if spec.is_empty() or _voices.is_empty() or is_muted():
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_time.get(event, -1e9)) < float(spec["cooldown"]):
		return false
	var db := float(spec["db"])
	if at != Vector2.INF:
		var heard: Variant = _heard_db(at, cfg["hearing"])
		if heard == null:
			return false
		db += float(heard)
	var voice := _free_voice()
	last_clip = _pick(event, spec["files"], cfg["folder"])
	voice.stream = _stream(last_clip)
	voice.volume_db = db
	var pitch: Array = spec["pitch"]
	voice.pitch_scale = _rng.randf_range(float(pitch[0]), float(pitch[1]))
	voice.play()
	_last_time[event] = now
	plays[event] = int(plays.get(event, 0)) + 1
	last_event = event
	return true


func is_muted() -> bool:
	var index := AudioServer.get_bus_index(String(data()["bus"]))
	return index == -1 or AudioServer.is_bus_mute(index)


## The clip file name an event would use, for every variant (tests check the files exist).
static func clip_paths(event: String) -> Array[String]:
	var out: Array[String] = []
	var cfg := data()
	for f: String in cfg["events"][event]["files"]:
		out.append(String(cfg["folder"]) + f + ".ogg")
	return out


## Extra dB for a sound at `at`: 0 within `near` of the hero, falling to `far_db` at `far`, null beyond.
func _heard_db(at: Vector2, hearing: Dictionary) -> Variant:
	var hero := get_tree().get_first_node_in_group(Player.GROUP) as Player
	if hero == null:
		return 0.0
	var distance := hero.center().distance_to(at)
	var near := float(hearing["near"])
	var far := float(hearing["far"])
	if distance >= far:
		return null
	return lerpf(0.0, float(hearing["far_db"]), clampf((distance - near) / (far - near), 0.0, 1.0))


## A clip of the event that differs from the last one played, when it has more than one.
func _pick(event: String, files: Array, folder: String) -> String:
	var choice := _rng.randi() % files.size()
	if files.size() > 1 and choice == int(_last_variant.get(event, -1)):
		choice = (choice + 1) % files.size()
	_last_variant[event] = choice
	return folder + String(files[choice]) + ".ogg"


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		_streams[path] = load(path)
	return _streams[path]


## An idle voice, else the one that has played longest.
func _free_voice() -> AudioStreamPlayer:
	for v in _voices:
		if not v.playing:
			return v
	var oldest := _voices[0]
	for v in _voices:
		if v.get_playback_position() > oldest.get_playback_position():
			oldest = v
	return oldest
