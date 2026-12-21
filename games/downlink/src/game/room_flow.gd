extends Node
## One room of the Canyons run (DESIGN §18). The RunState autoload says which room this is, and
## data/rooms.json sets its cover layout and its waves (enemy mix, entry sides and fixed spots for
## turrets). The room replaces
## the canyon scene's own fighters with the first wave and brings in the leader's hull from the last
## room; the leader's charge bar starts full. When a wave is down the next one arrives after a short
## break. When the last wave is down, the exit beacon lights up, and flying into it fades to the next
## room. The final room ends in "Canyons clear" and a lost link ends the run as "Link lost". Both show
## the run report with Return to base (D40); the base's Launch pad starts the next run at room 1. The
## briefing plays only in the first room of a run, and in full only on a save's first launch: later
## launches play one short line instead (D43).
## From room 4 a clear lights one beacon per route reward (D28, data/rewards.json): Repair restores
## hull on the way out, Upgrade pauses for a pick-one-of-three panel before the fade, and New weapon
## (from run 2, D29) adds the autocannon, and Salvage pays a lump (D38). Every enemy kill pays its
## kind's Salvage (D38). The run's weapons and upgrades are applied to the leader
## when each room opens.
## Ines's run lines (D31, data/dialogue/<id>.json) play in the briefing box, each once per session:
## the autocannon in the first room the leader carries it, each enemy kind's debut when its first wave
## arrives, the first route choice when two beacons light, and "Canyons clear" before its end screen.
## A line waits until the room is visible and running and the box is free, so it never talks over the
## briefing, the fade or an ending; lines due at the same moment play as one dialogue.

signal wave_spawned(index: int)
signal beacon_lit(beacon: Node3D)
signal route_taken(reward: String)

const Hull := preload("res://src/combat/hull.gd")
const Fx := preload("res://src/fx/fx.gd")
const RoomLayout := preload("res://src/level/room_layout.gd")
const ExitBeacon := preload("res://src/game/exit_beacon.tscn")
const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const LINES_PATH := "res://data/dialogue/%s.json"
## Enemy kinds that have a debut line, keyed by kind; the value is the line id.
const DEBUT_LINES := {"turret": "turret", "interceptor": "interceptor", "gunship": "gunship"}

## ENDING: the outcome is decided and its last explosion (and the link-lost static) plays out before
## the beacon or the end screen. The delays are in data/fx.json "endings". CHOOSING: the Upgrade
## panel is open.
enum Stage { BRIEFING, FIGHT, WAVE_BREAK, ENDING, BEACON, CHOOSING, LEAVING, RESOLVED }

var room: Dictionary
var wave_index := -1
## The first lit exit beacon, or null.
var beacon: Node3D
## Every lit exit beacon, one per route.
var beacons: Array[Node3D] = []

var _stage := Stage.BRIEFING
var _link_lost := false
## Bumped when the link is lost, so a pending wave, beacon or clear never fires after it.
var _timeline := 0
## Run line ids waiting for the box, in order.
var _line_queue: Array[String] = []
## The box is showing a dialogue or has not yet released the room after closing one.
var _box_busy := false

@onready var _run: Node = get_node("/root/RunState")
@onready var _briefing: Control = $"../Briefing"
@onready var _result: Control = $"../Result"
@onready var _rewards: Control = $"../RewardPanel"
@onready var _pause: Control = $"../PauseMenu"
@onready var _room: Node3D = $"../RoomViewport/CanyonRoom"
@onready var _enemies: Node3D = _room.get_node("Enemies")
@onready var _leader: Node3D = _room.get_node("Leader")
@onready var _leader_hull: Node = Hull.of(_leader)


func _ready() -> void:
	_run.begin_room()
	room = _run.current_room()
	RoomLayout.apply_cover(_room, _run.layout(room["layout"]))
	_run.apply_upgrades(_leader)
	_carry_hull()
	_leader_hull.repair(_run.field_repair_amount(_leader_hull.max_hull))  # Fabricator: Field repair (D42)
	_leader_hull.destroyed.connect(_on_destroyed)
	_pause.setup(true, can_pause)
	_pause.abandon_requested.connect(abandon)
	_play_launch_line()
	_box_busy = _briefing.is_open()
	_briefing.finished.connect(_on_box_finished)
	if not _run.weapons_taken.is_empty():
		_say("autocannon")
	for enemy in _enemies.get_children():
		enemy.free()
	_spawn_wave(0)
	if _run.room_index > 0:
		_briefing.skip()
	if _briefing.is_open():
		_briefing.finished.connect(_start_fight, CONNECT_ONE_SHOT)
	else:
		_start_fight(false)


func stage() -> int:
	return _stage


func wave_count() -> int:
	return room["waves"].size()


## Esc may pause only while the room runs: not in a briefing, at the Upgrade panel, in an ending or
## while leaving. (The pause menu also refuses while anything else has already paused the tree.)
func can_pause() -> bool:
	return not _link_lost and _stage in [Stage.FIGHT, Stage.WAVE_BREAK, Stage.BEACON]


## Abandon run (D41): the run ends at once as Link lost, with the Salvage and rooms cleared kept.
func abandon() -> void:
	if _link_lost or _stage in [Stage.LEAVING, Stage.RESOLVED]:
		return
	_link_lost = true
	_timeline += 1
	_finish("Link lost")


## The leader keeps its hull from the last room. Re-applying the stage thresholds sets the matching
## damage stage, so its speed, smoke and cockpit warning match the hull it arrives with.
func _carry_hull() -> void:
	if _run.carried_hull < 0.0:
		return
	_leader_hull.hull = clampf(_run.carried_hull, 0.0, _leader_hull.max_hull)
	_leader_hull.configure_stages(_leader.settings["damage_stages"])


func _spawn_wave(index: int) -> void:
	wave_index = index
	var wave: Dictionary = room["waves"][index]
	# Kinds listed in the wave's "spots" (the turret) stand at those [u, v] spots; the rest enter
	# from the wave's sides.
	var fixed: Dictionary = wave.get("spots", {})
	var count := 0
	for kind: String in wave["enemies"]:
		if not fixed.has(kind):
			count += int(wave["enemies"][kind])
	var spots := RoomLayout.entry_spots(_run.data["spawn_edges"], wave["sides"], count)
	var spot_index := 0
	for kind: String in wave["enemies"]:
		var scene: PackedScene = load(_run.data["enemy_scenes"][kind])
		for number in range(int(wave["enemies"][kind])):
			var enemy: Node3D = scene.instantiate()
			enemy.name = "Wave%d%s%d" % [index + 1, kind.capitalize(), number + 1]
			var spot: Vector3
			if fixed.has(kind):
				spot = RoomLayout.to_world(fixed[kind][number])
				enemy.set_meta("fixed_spot", fixed[kind][number])
			else:
				spot = spots[spot_index]
				spot_index += 1
			enemy.position = spot
			enemy.set_meta("kind", kind)
			enemy.rotation.y = atan2(spot.x, spot.z)  # nose toward the room centre
			_enemies.add_child(enemy)
			Hull.of(enemy).destroyed.connect(_on_enemy_destroyed.bind(kind))
		if DEBUT_LINES.has(kind):
			_say(DEBUT_LINES[kind])
	wave_spawned.emit(index)


func _start_fight(_skipped: bool) -> void:
	_stage = Stage.FIGHT
	_check_ending()


## An enemy kill pays its kind's Salvage (D38) as it happens, then resolves like any loss.
func _on_enemy_destroyed(damage: RefCounted, kind: String) -> void:
	_run.record_kill(kind)
	_on_destroyed(damage)


func _on_destroyed(_damage: RefCounted) -> void:
	# Resolve after the damage event so simultaneous losses take precedence over a clear.
	_check_ending.call_deferred()


func _check_ending() -> void:
	if _stage in [Stage.BRIEFING, Stage.CHOOSING, Stage.LEAVING, Stage.RESOLVED] or _link_lost:
		return
	var endings: Dictionary = Fx.settings()["endings"]
	if not is_instance_valid(_leader_hull) or not _leader_hull.is_alive():
		_link_lost = true
		_timeline += 1
		_stage = Stage.ENDING
		_after(float(endings["link_lost_delay"]), _finish.bind("Link lost"))
		return
	if _stage != Stage.FIGHT or not Hull.hostiles_of(get_tree(), _leader_hull.team).is_empty():
		return
	if wave_index + 1 < wave_count():
		_stage = Stage.WAVE_BREAK
		_after(float(_run.data["wave_delay_seconds"]), _next_wave)
		return
	_stage = Stage.ENDING
	_run.room_cleared()
	var delay := float(endings["room_clear_delay"])
	if _run.is_final_room():
		_after(delay, _finish.bind("Canyons clear"))
	else:
		_after(delay, _light_beacon)


func _next_wave() -> void:
	_spawn_wave(wave_index + 1)
	_stage = Stage.FIGHT


func _light_beacon() -> void:
	_stage = Stage.BEACON
	var settings: Dictionary = _run.data["exit_beacon"]
	var routes: Array[String] = _run.route_rewards()
	var spots: Array = [settings["spot"]] if routes.size() == 1 else _run.rewards["route_spots"]
	for index in range(routes.size()):
		var lit: Node3D = ExitBeacon.instantiate()
		lit.name = "ExitBeacon%d" % (index + 1)
		lit.position = RoomLayout.to_world(spots[index])
		lit.radius = float(settings["radius"])
		lit.ship = _leader
		var reward: String = routes[index]
		if reward != "":
			lit.reward = reward
			lit.reward_name = _run.reward_name(reward)
			lit.icon_shape = _run.rewards["rewards"][reward]["icon"]
		_room.add_child(lit)
		lit.entered.connect(_on_beacon_entered.bind(lit))
		beacons.append(lit)
	beacon = beacons[0]
	for lit in beacons:
		beacon_lit.emit(lit)
	if beacons.size() > 1:
		_say("route_choice")


func _on_beacon_entered(taken: Node3D) -> void:
	if _stage != Stage.BEACON or _link_lost:
		return
	route_taken.emit(taken.reward)
	match taken.reward:
		"repair":
			_leader_hull.repair(_run.repair_amount(_leader_hull.max_hull))
		"weapon":
			_run.take_weapon(_leader)
		"salvage":
			_run.add_salvage(_run.route_salvage())
		"upgrade":
			_stage = Stage.CHOOSING
			get_tree().paused = true
			var offers := []
			for id in _run.draw_upgrades():
				var entry: Dictionary = _run.upgrade(id)
				offers.append({"id": id, "name": entry["name"], "text": entry["text"]})
			_rewards.open(offers)
			var picked: String = await _rewards.chosen
			_run.take_upgrade(picked, _leader)
	_stage = Stage.LEAVING
	_run.enter_next_room(_leader_hull.hull)


## Calls `action` after `delay` seconds of unpaused time, unless the link is lost first.
func _after(delay: float, action: Callable) -> void:
	var timeline := _timeline
	var run := func() -> void:
		if timeline == _timeline:
			action.call()
	if delay <= 0.0:
		run.call()
	else:
		get_tree().create_timer(delay, false).timeout.connect(run)


func _finish(headline: String) -> void:
	_stage = Stage.RESOLVED
	_run.end_run()
	_line_queue.clear()
	get_tree().paused = true
	if headline == "Canyons clear":
		if not _box_busy and _run.hear_line("canyons_clear") and _play_lines(["canyons_clear"]):
			await _briefing.finished
	_result.show_result(headline)


# --- Ines's run lines (D31) ------------------------------------------------------------------------

## Queues run line `id` unless it has played this session or is already waiting.
func _say(id: String) -> void:
	if not _run.lines_heard.has(id) and not _line_queue.has(id):
		_line_queue.append(id)


func _process(_delta: float) -> void:
	if not _line_queue.is_empty() and _can_speak():
		var ids := _line_queue.duplicate()
		_line_queue.clear()
		for id in ids:
			_run.hear_line(id)
		_play_lines(ids)


## Lines play only in a visible, running room with the outcome open or a beacon lit.
func _can_speak() -> bool:
	return not _box_busy and not _link_lost and _stage in [Stage.FIGHT, Stage.WAVE_BREAK, Stage.BEACON] \
		and not _run.is_transitioning() and _run.fade_alpha() == 0.0


## Opens the box on the lines of every listed run line, in order. False if none could be loaded.
func _play_lines(ids: Array) -> bool:
	var dialogue := {}
	for id: String in ids:
		var part := DialogueData.load_file(LINES_PATH % id)
		if part.is_empty():
			continue
		if dialogue.is_empty():
			dialogue = part.duplicate(true)
		else:
			dialogue["speakers"].merge(part["speakers"])
			dialogue["lines"].append_array(part["lines"])
	if dialogue.is_empty() or not _briefing.play(dialogue):
		return false
	_box_busy = true
	return true


## The launch line of room 1 (D43): the full opening briefing on the first launch of a save, and after
## that one short line from the pool, never the same twice in a row. The scene's box starts empty.
func _play_launch_line() -> void:
	if _run.room_index != 0 or _briefing.is_open():
		return
	if _run.hear_line("opening"):
		_briefing.play_file(LINES_PATH % "opening")
	else:
		_briefing.play_file(LINES_PATH % _run.pick_launch_line())


func _on_box_finished(_skipped: bool) -> void:
	_box_busy = false
