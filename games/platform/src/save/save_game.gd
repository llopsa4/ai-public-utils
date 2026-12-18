class_name SaveGame
extends RefCounted
## What one slot holds (DESIGN §13): unlocked abilities, defeated bosses, the last shrine rested at,
## carried currency, the dropped remains (place and amount), the map rooms revealed and play time.
## Not saved: ordinary enemies, health, the hero's exact position. `from_dict` refuses anything that
## is this format version or a known older one, so a broken file never half-loads. Format 2 added
## the difficulty preset (DESIGN §15); a format 1 save loads as Normal.

const FORMAT_VERSION := 2
## Older formats that still load, upgraded on the next save.
const OLDER_FORMATS: Array[int] = [1]

## Shown on the slot select.
var area := ""
var abilities: Array[String] = []
## Ids of the bosses beaten (Enemy.save_id()).
var bosses: Array[String] = []
## Id of the shrine last rested at (Shrine.id), "" before the first rest.
var shrine := ""
var currency := 0
## Remains lying in the world: centre on the play plane and amount; amount 0 means none.
var remains_at := Vector2.ZERO
var remains_amount := 0
## Camera room names revealed on the map (filled by P15).
var rooms: Array[String] = []
## Seconds played, counted only while the game runs unpaused.
var play_time := 0.0
## Difficulty preset (Difficulty.PRESETS).
var difficulty := Difficulty.NORMAL


func to_dict() -> Dictionary:
	var d := {
		"format": FORMAT_VERSION,
		"area": area,
		"abilities": abilities.duplicate(),
		"bosses": bosses.duplicate(),
		"shrine": shrine,
		"currency": currency,
		"remains": null,
		"rooms": rooms.duplicate(),
		"play_time": play_time,
		"difficulty": difficulty,
	}
	if remains_amount > 0:
		d["remains"] = {"x": remains_at.x, "y": remains_at.y, "amount": remains_amount}
	return d


## A SaveGame from parsed JSON, or null when the data is not this format version or is malformed.
static func from_dict(d: Variant) -> SaveGame:
	if not d is Dictionary:
		return null
	var src: Dictionary = d
	if not _is_number(src.get("format")):
		return null
	var format := int(src["format"])
	if format != FORMAT_VERSION and not OLDER_FORMATS.has(format):
		return null
	if format >= 2 and not Difficulty.is_preset(src.get("difficulty")):
		return null
	for key: String in ["area", "shrine"]:
		if not src.get(key) is String:
			return null
	for key: String in ["currency", "play_time"]:
		if not _is_number(src.get(key)) or float(src[key]) < 0.0:
			return null
	var s := SaveGame.new()
	s.area = src["area"]
	s.shrine = src["shrine"]
	s.currency = int(src["currency"])
	s.play_time = float(src["play_time"])
	s.difficulty = src["difficulty"] if format >= 2 else Difficulty.NORMAL
	for key: String in ["abilities", "bosses", "rooms"]:
		var list: Variant = src.get(key)
		if not list is Array:
			return null
		var out: Array[String] = s.get(key)
		for item: Variant in list:
			if not item is String:
				return null
			out.append(item)
	var r: Variant = src.get("remains")
	if r != null:
		if not r is Dictionary:
			return null
		var rd: Dictionary = r
		if not (_is_number(rd.get("x")) and _is_number(rd.get("y")) and _is_number(rd.get("amount"))):
			return null
		if int(rd["amount"]) > 0:
			s.remains_at = Vector2(rd["x"], rd["y"])
			s.remains_amount = int(rd["amount"])
	return s


static func _is_number(v: Variant) -> bool:
	return v is float or v is int
