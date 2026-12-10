class_name Abilities
extends RefCounted
## Moves unlocked (DESIGN §7). Kept in a static set so they survive death, respawn and room changes;
## a saved game (SaveKeeper) loads them from its slot and autosaves when one is gained.

const WALL_JUMP := "wall_jump"

## Static classes cannot have signals, so `events.granted` carries them.
class Events extends RefCounted:
	signal granted(ability: String)

static var events := Events.new()
static var _owned := {}


static func has(ability: String) -> bool:
	return _owned.has(ability)


static func grant(ability: String) -> void:
	if _owned.has(ability):
		return
	_owned[ability] = true
	events.granted.emit(ability)


static func owned() -> Array[String]:
	var out: Array[String] = []
	for a: String in _owned:
		out.append(a)
	out.sort()
	return out


## Replaces the set with a saved one (no `granted` signals).
static func restore(list: Array[String]) -> void:
	_owned.clear()
	for a in list:
		_owned[a] = true


## Tests and new games start from a fresh hero.
static func clear() -> void:
	_owned.clear()
