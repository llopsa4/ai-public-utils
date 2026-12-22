class_name ShieldSoldier
extends ShieldSentinel
## German shield soldier (DESIGN §12): a steel shield stops every round and blow from the front, so
## shooting him head on only throws sparks. He turns slowly (turn_delay) once the hero is behind him,
## which a dodge or a jump over him opens, and a down shot from above is not stopped. Up close he
## draws the shield back (the telegraph) and bashes. The behaviour is the sentinel's, with its own
## numbers in data/enemies.json "shield_soldier"; the sentinel's model stands in until P49.


func _init(base: Vector2 = Vector2.ZERO, extra: Dictionary = {}) -> void:
	super(base, extra, "shield_soldier")
