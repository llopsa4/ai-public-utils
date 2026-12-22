extends Node
## The surface base (DESIGN §19, D40) reuses the larger Canyons room
## for its floor, cliffs and rocks, clears the fighters, lays the rocks along the edges (data/base.json),
## puts the new drone at full hull on the arrival spot with its weapons locked, and raises the five
## building stand-ins. A name tag appears near a building: its name, or SEALED. Hovering on the Launch pad
## fills a 1.5 s ring and flying off cancels it; a full ring fades to room 1 of a new run. Entering an
## open building's zone is announced. The Fabricator's zone opens its glass panel (D42), which pauses the
## base and so holds the drone; closing it nudges the drone back out of the zone. Ines (D43) speaks in the
## Briefing box, each line once per save: on the first arrival (the Link lost or Canyons clear version,
## once the fade is over), and before the Fabricator's panel opens for the first time. The panel then
## opens when the line is done, so Esc never reaches both.

signal zone_entered(building_id: String)
signal zone_left(building_id: String)
signal launched

const Building := preload("res://src/base/building.gd")
const DialogueData := preload("res://src/dialogue/dialogue_data.gd")
const LINES_PATH := "res://data/dialogue/%s.json"
const RoomLayout := preload("res://src/level/room_layout.gd")

## The pad's ring progress from 0 to 1.
var ring := 0.0
## The ring filled and the fade to room 1 has begun.
var is_launching := false
## How far past the edge of a zone the drone is set when a panel closes, in world units.
const NUDGE_MARGIN := 0.6

## True on the first arrival at the base (the Fabricator opened with it).
var first_arrival := false
var data: Dictionary
var buildings := {}

var _inside := {}
## The arrival line is due, and waits for the fade to end.
var _arrival_due := ""
## The Fabricator's panel waits for its first line to finish.
var _panel_after_line := false

@onready var _run: Node = get_node("/root/RunState")
@onready var _room: Node3D = $"../RoomViewport/CanyonRoom"
@onready var _leader: Node3D = _room.get_node("Leader")
@onready var _pause: Control = $"../PauseMenu"
@onready var _fabricator: Control = $"../FabricatorPanel"
@onready var _briefing: Control = $"../Briefing"


func _ready() -> void:
	_pause.setup(false, can_pause)
	_pause.setup_debug("Surface base")
	_fabricator.closed.connect(_nudge_out.bind("fabricator"))
	zone_entered.connect(_on_zone_entered)
	data = _run.base
	first_arrival = _run.arrive_at_base()
	if first_arrival:
		_arrival_due = _run.arrival_line()
	_briefing.finished.connect(_on_line_finished)
	for enemy in _room.get_node("Enemies").get_children():
		enemy.free()
	var arrival := RoomLayout.to_world(data["arrival"], _leader.position.y)
	_leader.position = arrival
	get_parent().enable_large_arena(_room, _leader)
	RoomLayout.apply_cover(_room, data["cover"], RoomLayout.ARENA_SCALE)
	_leader.get_node("Abilities").locked = true
	var made: Node3D = _room.get_node_or_null("Base")
	if made == null:
		made = Node3D.new()
		made.name = "Base"
		_room.add_child(made)
	for id: String in data["buildings"]:
		var building := Building.new()
		made.add_child(building)
		building.setup(id, data["buildings"][id], _run.building_open(id), int(data["pad_ring_segments"]))
		buildings[id] = building
		if id == "pad" or (id == "fabricator" and building.open):
			$"../EnemyBars".add_waypoint(building, building.display_name)


## Esc may pause until the Launch pad's ring is full, and not over a building's panel. The Fabricator's
## panel takes Esc itself in `_input`, so the key never reaches the pause menu.
func can_pause() -> bool:
	return not is_launching and not _fabricator.is_open()


## Entering an open building's zone opens its panel (only the Fabricator has one in Phase 5). The first
## time, Ines's line plays first and the panel opens when it ends.
func _on_zone_entered(id: String) -> void:
	if id == "fabricator" and not is_launching and not _run.is_transitioning():
		_leader.move_input = Vector2.ZERO
		_leader.velocity = Vector3.ZERO
		if _briefing.is_open():
			_panel_after_line = true
		elif _run.hear_line("fabricator_first") and _play("fabricator_first"):
			_panel_after_line = true
			_run.save()
		else:
			_fabricator.open()


## Plays a line file in the box. False if it could not be loaded.
func _play(id: String) -> bool:
	return _briefing.play(DialogueData.load_file(LINES_PATH % id))


func _on_line_finished(_skipped: bool) -> void:
	if _panel_after_line:
		_panel_after_line = false
		if not _fabricator.is_open() and not is_launching:
			_fabricator.open()


## Sets the drone just outside a building's zone, on the line from the zone's centre toward the arrival
## spot (open floor), at rest.
func _nudge_out(id: String) -> void:
	var zone: Array = data["buildings"][id]["zone"]
	var centre := Vector2(float(zone[0]), float(zone[1]))
	var toward := Vector2(float(data["arrival"][0]), float(data["arrival"][1])) - centre
	var spot := centre + toward.normalized() * (float(zone[2]) + NUDGE_MARGIN)
	_leader.global_position = RoomLayout.to_world([spot.x, spot.y], _leader.global_position.y)
	_leader.velocity = Vector3.ZERO
	_leader.move_input = Vector2.ZERO


func _process(_delta: float) -> void:
	if _arrival_due != "" and not _briefing.is_open() and not _run.is_transitioning() \
			and _run.fade_alpha() == 0.0 and not get_tree().paused:
		var id := _arrival_due
		_arrival_due = ""
		if _run.hear_line(id):
			_play(id)
			_run.save()


func _physics_process(delta: float) -> void:
	var at := _leader.global_position
	_update_tags(at)
	_update_zones(at)
	_update_ring(at, delta)


## The Launch pad's ring fills while the drone hovers on the pad and resets when it leaves.
func _update_ring(at: Vector3, delta: float) -> void:
	if is_launching:
		return
	var pad: Node3D = buildings["pad"]
	if pad.zone_contains(at):
		ring = minf(ring + delta / float(data["pad_ring_seconds"]), 1.0)
	else:
		ring = 0.0
	pad.set_ring(ring)
	if ring >= 1.0:
		_launch()


func _launch() -> void:
	is_launching = true
	# The drone settles while the screen fades; the run's own briefing and pauses start in room 1.
	var pilot := _leader.get_node_or_null("Pilot")
	if pilot != null:
		pilot.set_physics_process(false)
	_leader.move_input = Vector2.ZERO
	launched.emit()
	_run.launch()


func _update_tags(at: Vector3) -> void:
	for id: String in buildings:
		var building: Node3D = buildings[id]
		building.show_tag(building.distance_to_building(at) <= float(data["tag_radius"]))


## Announces the drone entering or leaving the zone of an open building (not the pad: its ring is above).
func _update_zones(at: Vector3) -> void:
	for id: String in buildings:
		var building: Node3D = buildings[id]
		if id == "pad" or not building.open:
			continue
		var inside: bool = building.zone_contains(at)
		if inside == _inside.get(id, false):
			continue
		_inside[id] = inside
		if inside:
			zone_entered.emit(id)
		else:
			zone_left.emit(id)
