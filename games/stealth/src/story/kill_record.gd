extends Node
## The kill record (DESIGN §6): Khai's kills counted per side, and the guards he knocked out
## and spared. Put one in the game; guards find it through the kill_record group when they
## fall. Checkpoints (S11) save snapshot() and roll back with restore().

signal changed

const SIDES: Array[String] = ["vc", "us"]

var kills: Dictionary = {"vc": 0, "us": 0}
var knockouts: Dictionary = {"vc": 0, "us": 0}


func _enter_tree() -> void:
	add_to_group("kill_record")


func record_kill(side: String) -> void:
	if not kills.has(side):
		push_error("Unknown side in the kill record: " + side)
		return
	kills[side] = int(kills[side]) + 1
	changed.emit()


## A guard knocked out for the first time. Knocking the same guard out again does not count.
func record_knockout(side: String) -> void:
	if not knockouts.has(side):
		push_error("Unknown side in the kill record: " + side)
		return
	knockouts[side] = int(knockouts[side]) + 1
	changed.emit()


func kills_of(side: String) -> int:
	return int(kills.get(side, 0))


func total_kills() -> int:
	var total := 0
	for side in SIDES:
		total += kills_of(side)
	return total


func snapshot() -> Dictionary:
	return {"kills": kills.duplicate(), "knockouts": knockouts.duplicate()}


func restore(saved: Dictionary) -> void:
	for side in SIDES:
		kills[side] = int((saved.get("kills", {}) as Dictionary).get(side, 0))
		knockouts[side] = int((saved.get("knockouts", {}) as Dictionary).get(side, 0))
	changed.emit()
