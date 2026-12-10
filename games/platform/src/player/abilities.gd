class_name Abilities
extends RefCounted
## Moves unlocked this session (DESIGN §7). Kept in a static set so they survive death, respawn and
## later room changes; they are lost when the game closes (saving is not designed yet).

const WALL_JUMP := "wall_jump"

static var _owned := {}


static func has(ability: String) -> bool:
	return _owned.has(ability)


static func grant(ability: String) -> void:
	_owned[ability] = true


## Tests start from a fresh hero.
static func clear() -> void:
	_owned.clear()
