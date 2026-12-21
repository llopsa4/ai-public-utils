extends RefCounted
## One ability a role module offers (DESIGN §6): its cost in charge segments, its own cooldown and
## the effect it runs, built from an entry in data/abilities.json. An effect is a script with a
## static activate(user, ability, aim_point, role); add new ones to EFFECTS.

const EFFECTS := {
	"missile": preload("res://src/combat/missile.gd"),
	"bolt": preload("res://src/enemies/bolt.gd"),
	"autocannon": preload("res://src/combat/autocannon_round.gd"),
	"spread": preload("res://src/enemies/gunship_spread.gd"),
}

var id: String
var display_name: String
var cost := 0
var cooldown := 0.0
var effect: String
## Effect tuning, read by the effect script.
var params: Dictionary
var cooldown_left := 0.0
## A held weapon fires while its button is held (the autocannon).
var hold := false
## Charge segments a held weapon takes per use, instead of `cost`.
var drain := 0.0
## Seconds the charge bar waits to refill after each drained use.
var refill_pause := 0.0
## Full segments a drained weapon needs before it fires again after running dry.
var restart_segments := 1
## True once the weapon could not pay a round, until restart_segments are full again.
var ran_dry := false


func _init(ability_id: String, data: Dictionary) -> void:
	id = ability_id
	display_name = data.get("name", ability_id)
	cost = int(data.get("cost", 0))
	cooldown = float(data.get("cooldown", 0.0))
	effect = data["effect"]
	params = data.get("params", {})
	hold = bool(data.get("hold", false))
	drain = float(data.get("drain", 0.0))
	refill_pause = float(data.get("refill_pause", 0.0))
	restart_segments = int(data.get("restart_segments", 1))
	if not EFFECTS.has(effect):
		push_error("Ability %s has an unknown effect: %s" % [id, effect])


func is_ready() -> bool:
	return cooldown_left <= 0.0


func tick(delta: float) -> void:
	cooldown_left = maxf(cooldown_left - delta, 0.0)


## Runs the effect from `user` toward `aim_point` (a Vector3, or null for straight ahead).
func activate(user: Node3D, aim_point: Variant, role: String) -> void:
	cooldown_left = cooldown
	EFFECTS[effect].activate(user, self, aim_point, role)
