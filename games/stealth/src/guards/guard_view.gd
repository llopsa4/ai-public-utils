extends "res://src/player/character_view.gd"
## A guard's body (S6): picks the guerrilla clip for the guard's state and speed. Visual only.

const TYPES_PATH := "res://data/guards.json"

var guard: CharacterBody3D

var _move_epsilon: float = 0.1
var _run_above: float = 2.0


## The clip for a guard. Pure, so the headless test can check every case. A knocked-out or
## dead guard (S8) lies in his fall clip; a guard getting up plays the wake-up clip.
static func clip_for(state: String, speed: float, move_epsilon: float, run_above: float,
		condition: String = "active", recovering: bool = false) -> StringName:
	if condition == "knocked_out":
		return &"knocked_out"
	if condition == "dead":
		return &"death"
	if recovering:
		return &"wake_up"
	if speed > move_epsilon:
		return &"run" if speed >= run_above else &"walk"
	return &"aim" if state == "alert" else &"idle"


func _ready() -> void:
	super._ready()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TYPES_PATH))
	if parsed is Dictionary:
		var settings: Dictionary = (parsed as Dictionary)["view"]
		_move_epsilon = float(settings["move_epsilon"])
		_run_above = float(settings["run_above_speed"])


func _process(_delta: float) -> void:
	update_from_guard()


func update_from_guard() -> void:
	if guard == null or guard.get("brain") == null or config.is_empty():
		return
	var speed := Vector3(guard.velocity.x, 0.0, guard.velocity.z).length()
	var clip := clip_for(str(guard.call("state")), speed, _move_epsilon, _run_above,
		str(guard.get("condition")), float(guard.get("recovering_left")) > 0.0)
	play(clip, speed_scale_for(clip, speed))
