class_name Music
extends Node
## Music (P22, DESIGN §14): one looping track at a time on the Music bus, crossfaded. One `Music` node
## lives under the scene root, so it survives scene changes and keeps playing while the game is paused.
## A scene says what it wants with `Music.set_scene(self, "outskirts", room.enemies)`: the title asks
## for "title", the game for "outskirts". The boss track takes over while any of the bosses given
## is fighting (`Enemy.fighting()`: from waking until it is defeated or the hero dies and the enemies
## reset) and the scene's track fades back in afterwards. Tracks, levels and fade times:
## data/audio.json "music". A fade runs at the speed of the track fading in, so the boss track cuts
## in quickly and the calm tracks come back slowly. The Music volume setting acts on the bus.

const NODE_NAME := "Music"
## Below this level (0..1) a track counts as silent and is stopped.
const SILENT := 0.001

static var _instance: Music

## The track the scene asked for, and the bosses that can override it.
var scene_track := ""
var bosses: Array = []

var _players := {}
## Fade level per track, 0 silent .. 1 full.
var _levels := {}
var _spec := {}


## The Music node, made on first use (it joins the scene root a moment later; what is asked of it
## before then is kept). Null when `anchor` is not in a tree.
static func of(anchor: Node) -> Music:
	if anchor == null or not anchor.is_inside_tree():
		return null
	if is_instance_valid(_instance):
		return _instance
	var found := anchor.get_tree().root.get_node_or_null(NODE_NAME) as Music
	if found == null:
		found = Music.new()
		anchor.get_tree().root.add_child.call_deferred(found)
	_instance = found
	return found


## For hooks in game code: `track` is what this scene plays; `boss_list` are enemies that can start
## the boss track. A scene that is not the game passes none.
static func set_scene(anchor: Node, track: String, boss_list: Array = []) -> Music:
	var music := of(anchor)
	if music != null:
		music.scene_track = track
		music.bosses = boss_list
	return music


func _init() -> void:
	name = NODE_NAME
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _ready() -> void:
	var cfg: Dictionary = Sfx.data()["music"]
	_spec = cfg["tracks"]
	if AudioServer.get_bus_index(String(cfg["bus"])) == -1:
		Settings.apply_audio()
	for track: String in _spec:
		var player := AudioStreamPlayer.new()
		player.bus = String(cfg["bus"])
		player.stream = load(String(cfg["folder"]) + String(_spec[track]["file"]) + ".ogg")
		player.volume_db = -80.0
		add_child(player)
		_players[track] = player
		_levels[track] = 0.0


func _process(delta: float) -> void:
	step(delta)


## The track that should be playing now: the boss track while a boss fights, else the scene's.
func wanted() -> String:
	for b in bosses:
		if is_instance_valid(b) and b.fighting():
			return String(b.data.get("music", b.kind))
	return scene_track


## One fade step. Every track moves toward full (the wanted one) or silent (the others) at the
## speed of the wanted track's fade time.
func step(delta: float) -> void:
	var want := wanted()
	var seconds := 1.0
	if _spec.has(want):
		seconds = maxf(float(_spec[want]["fade"]), 0.01)
	for track: String in _players:
		var goal := 1.0 if track == want else 0.0
		var level: float = move_toward(_levels[track], goal, delta / seconds)
		_levels[track] = level
		var player: AudioStreamPlayer = _players[track]
		if level <= SILENT:
			if player.playing:
				player.stop()
			continue
		player.volume_db = float(_spec[track]["db"]) + linear_to_db(sin(level * PI * 0.5))
		if not player.playing:
			player.play()


func is_muted() -> bool:
	var index := AudioServer.get_bus_index(String(Sfx.data()["music"]["bus"]))
	return index == -1 or AudioServer.is_bus_mute(index)


## Tracks making sound now: playing and not silent. Empty while the Music bus is muted.
func audible() -> Array[String]:
	var out: Array[String] = []
	if is_muted():
		return out
	for track: String in _players:
		if (_players[track] as AudioStreamPlayer).playing:
			out.append(track)
	return out


## Fade level 0..1 of a track (tests read it).
func level(track: String) -> float:
	return float(_levels.get(track, 0.0))
