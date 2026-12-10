extends "res://src/player/character_view.gd"
## Khai's body (S4): picks the clip for the player's S3 state each frame. Visual only.

const MOVE_EPSILON := 0.1

## Set by a later unit (takedown, death) to hold a one-shot clip instead of the state clip.
var action_clip: StringName = &""

@onready var _player: CharacterBody3D = owner


## The clip for a movement state. Pure, so the headless test can check every combination.
static func clip_for(stance: String, moving: bool, quiet: bool, wall_pressed: bool) -> StringName:
	if wall_pressed:
		return &"wall_press"
	match stance:
		"crawl":
			return &"crawl" if moving else &"crawl_idle"
		"crouch":
			return &"crouch" if moving else &"crouch_idle"
	if not moving:
		return &"idle"
	return &"quiet_walk" if quiet else &"run"


func _process(_delta: float) -> void:
	update_from_player()


func update_from_player() -> void:
	if _player == null or config.is_empty():
		return
	if action_clip != &"":
		play(action_clip)
		return
	var speed := Vector3(_player.velocity.x, 0.0, _player.velocity.z).length()
	var clip := clip_for(_player.stance, speed > MOVE_EPSILON, _player.quiet, _player.wall_pressed)
	play(clip, speed_scale_for(clip, speed))
	position.z = float(config["wall_press_offset"]) if _player.wall_pressed else 0.0
