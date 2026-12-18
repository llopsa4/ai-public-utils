class_name Difficulty
extends RefCounted
## Difficulty presets (DESIGN §15): Story, Normal and Hard, with multipliers in
## data/difficulty.json. Kept in a static value like `Abilities`: the slot's save sets it when a
## game loads (SaveKeeper), the new-slot picker sets it before a new game, and Settings → Gameplay
## or the pause menu change it at any time. Everything that scales asks here when it needs a number,
## and the enemies listen to `events.changed` to rescale their health at once.
##
## The hero's health counts in half points (`Player.HALVES` per square), so Story's halved damage
## takes half a square.

const DATA_PATH := "res://data/difficulty.json"
const STORY := "story"
const NORMAL := "normal"
const HARD := "hard"
const PRESETS: Array[String] = [STORY, NORMAL, HARD]
## Half points per whole point of damage (the hero's health unit).
const HALVES := 2

## Static classes cannot have signals, so `events.changed` carries them.
class Events extends RefCounted:
	signal changed(preset: String)

static var events := Events.new()
static var current := NORMAL
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data


static func is_preset(preset: Variant) -> bool:
	return preset is String and PRESETS.has(preset)


## Changes the preset (unknown names are ignored); emits `events.changed` when it differs.
static func set_preset(preset: String) -> void:
	if not is_preset(preset) or preset == current:
		return
	current = preset
	events.changed.emit(current)


static func display_name(preset: String = current) -> String:
	return str(data()[preset]["name"])


static func about(preset: String = current) -> String:
	return str(data()[preset]["about"])


static func _value(key: String) -> Variant:
	return data()[current][key]


## Half points the hero loses to a blow of `amount` whole points (never less than half a square).
static func hero_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	return maxi(1, roundi(amount * HALVES * float(_value("damage_taken"))))


## An enemy's or boss's health for this preset, rounded up.
static func enemy_health(base: int) -> int:
	return maxi(1, ceili(base * float(_value("enemy_health")) - 0.0001))


## A windup (telegraph) length for this preset.
static func windup(seconds: Variant) -> float:
	return float(seconds) * float(_value("windup"))


## Story: dying keeps the carried currency instead of dropping Remains.
static func keeps_currency() -> bool:
	return bool(_value("keeps_currency"))
