extends Node

const Hull := preload("res://src/combat/hull.gd")
const Fighter := preload("res://src/enemies/fighter.gd")

enum Stage { BRIEFING, FIGHT, RESOLVED }

var _stage := Stage.BRIEFING

@onready var _briefing: Control = $"../Briefing"
@onready var _result: Control = $"../Result"
@onready var _leader_hull: Node = Hull.of($"../RoomViewport/CanyonRoom/Leader")


func _ready() -> void:
	_leader_hull.destroyed.connect(_on_destroyed)
	for fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		Hull.of(fighter).destroyed.connect(_on_destroyed)
	if _briefing.is_open():
		_briefing.finished.connect(_start_fight, CONNECT_ONE_SHOT)
	else:
		_start_fight(false)


func _start_fight(_skipped: bool) -> void:
	_stage = Stage.FIGHT
	_check_ending()


func _on_destroyed(_damage: RefCounted) -> void:
	# Resolve after the damage event so simultaneous losses take precedence over a clear.
	_check_ending.call_deferred()


func _check_ending() -> void:
	if _stage != Stage.FIGHT:
		return
	if not is_instance_valid(_leader_hull) or not _leader_hull.is_alive():
		_finish("Link lost")
		return
	for fighter in get_tree().get_nodes_in_group(Fighter.GROUP):
		if Hull.of(fighter).is_alive():
			return
	_finish("Room clear")


func _finish(headline: String) -> void:
	_stage = Stage.RESOLVED
	get_tree().paused = true
	_result.show_result(headline)
