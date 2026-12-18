extends RefCounted
## One hit (DESIGN §6). Everything that hurts a hull passes one of these, so later systems (Stagger,
## role bonuses, shields) read what hit, from whom and through which role without new plumbing.

var amount: float
## The ship that caused it. It may be freed later: check is_instance_valid() before use.
var source: Node
## What kind of hit: "missile_hit", "missile_splash", ...
var kind: String
## The role module that fired it ("striker"), or "" for none. Stagger reads this (DESIGN §6).
var role: String
var position: Vector3


func _init(p_amount := 0.0, p_source: Node = null, p_kind := "", p_role := "",
		p_position := Vector3.ZERO) -> void:
	amount = p_amount
	source = p_source
	kind = p_kind
	role = p_role
	position = p_position
