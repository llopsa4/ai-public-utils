class_name Wallet
extends RefCounted
## The currency the hero carries. Currency is dropped on death (see Remains) and recovered by
## reaching the spot. The currency's name is a deferred DESIGN decision, so it is just a number here.

signal changed(amount: int)

var carried := 0


func add(amount: int) -> void:
	if amount <= 0:
		return
	carried += amount
	changed.emit(carried)


## Empties the wallet and returns what it held.
func take_all() -> int:
	var amount := carried
	carried = 0
	if amount > 0:
		changed.emit(carried)
	return amount
