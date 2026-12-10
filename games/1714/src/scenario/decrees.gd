class_name Decrees
extends RefCounted
## City decrees (DESIGN §11): orders of the Consell de Cent and the Tres Comuns, each with a cost and
## a trade-off. Definitions live in the scenario file (data/scenarios/*.json, "decrees"). A decree is
## one of three kinds:
## - "mobilise": calls up `men` civilians over 14 (the Stockpile charges the morale).
## - "toggle": rationing; on or off, kept in the Stockpile (smaller portions, a daily morale cost).
## - "grant": pays `cost`, adds `gain`, applies the morale event `event`; `once` allows it a single
##   time, `cooldown_days` makes the player wait between uses.
## enact(id) returns "" or a refusal code from REASONS. The days a decree was used are saved.

signal enacted(id: String)

const REASONS := ["decree_unknown", "decree_used", "decree_cooling", "decree_cost", "decree_no_men"]

var defs: Array = []
var stock: Stockpile
var used: Dictionary = {}   ## id -> the day number it was last enacted


func _init(stockpile: Stockpile, definitions: Array = []) -> void:
	stock = stockpile
	defs = definitions


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for d in defs:
		out.append(d.id)
	return out


func def(id: String) -> Dictionary:
	for d in defs:
		if d.id == id:
			return d
	return {}


func reset() -> void:
	used = {}


## Why the decree cannot be enacted on `day` ("" if it can).
func can_enact(id: String, day: int) -> String:
	var d := def(id)
	if d.is_empty():
		return "decree_unknown"
	match str(d.kind):
		"mobilise":
			if stock.reserve_men <= 0:
				return "decree_no_men"
		"grant":
			if bool(d.get("once", false)) and used.has(id):
				return "decree_used"
			if used.has(id) and day - int(used[id]) < int(d.get("cooldown_days", 0)):
				return "decree_cooling"
			if not stock.can_afford(d.get("cost", {})):
				return "decree_cost"
	return ""


## Days left before a decree can be used again (0 if it can be used now or has no cooldown).
func cooldown_left(id: String, day: int) -> int:
	var d := def(id)
	if d.is_empty() or not used.has(id):
		return 0
	return maxi(0, int(d.get("cooldown_days", 0)) - (day - int(used[id])))


func enact(id: String, day: int) -> String:
	var why := can_enact(id, day)
	if why != "":
		return why
	var d := def(id)
	match str(d.kind):
		"mobilise":
			stock.mobilise(int(d.men))
		"toggle":
			stock.set_rationed(not stock.rationed)
		"grant":
			stock.spend(d.get("cost", {}))
			for r in d.get("gain", {}):
				stock.gain(r, float(d.gain[r]))
			if str(d.get("event", "")) != "":
				stock.morale_event(str(d.event))
	used[id] = day
	enacted.emit(id)
	return ""


## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for d in defs:
		keys.append("decree.%s.name" % d.id)
		keys.append("decree.%s.desc" % d.id)
		keys.append("decree.%s.done" % d.id)
		if str(d.kind) == "toggle":
			keys.append("decree.%s.off" % d.id)
		if str(d.get("event", "")) != "":
			keys.append("event." + str(d.event))
	for r in REASONS:
		keys.append("refusal." + r)
	return keys


func to_dict() -> Dictionary:
	return {"used": used.duplicate()}


## Restores a state from to_dict(). Emits no signals. Returns false and changes nothing if unusable.
func from_dict(d: Dictionary) -> bool:
	if not (d.get("used") is Dictionary):
		return false
	var clean := {}
	for id in d.used:
		if not (id is String) or def(id).is_empty() or not (d.used[id] is float or d.used[id] is int):
			return false
		clean[id] = int(d.used[id])
	used = clean
	return true
