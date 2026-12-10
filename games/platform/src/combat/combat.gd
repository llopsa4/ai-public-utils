class_name Combat
extends RefCounted
## Hit resolution between the hero's sword, things it can strike, and things that hurt the hero.
##
## A strike target (group TARGETS) offers `combat_rect() -> Rect2`, `pogo_able: bool` and
## `take_strike(direction: Vector2, damage: int, origin: Vector2) -> bool` (false: the blow was
## blocked; origin is the hero's centre). A hero hazard (group HAZARDS) offers
## `hazard_rect() -> Rect2` and `contact_damage: int`, and optionally `attack_rect() -> Rect2` with
## `attack_damage: int` (an attack's active area; empty when idle) and `returns_to_safe: bool`.
## Rects are on the play plane, y up.

const TARGETS := "combat_target"
const HAZARDS := "hero_hazard"


## Applies the sword's active swing to `targets`; each target is hit at most once per swing.
## Returns {"hits": int, "blocked": int, "pogo": bool, "points": Array[Vector2],
## "blocked_points": Array[Vector2]}; pogo is true when a down strike landed on a pogo-able target.
## The points are where the blade met each target (the centre of the overlap), for effects.
static func strike(sword: Sword, center: Vector2, targets: Array) -> Dictionary:
	var out := {"hits": 0, "blocked": 0, "pogo": false, "points": [], "blocked_points": []}
	if not sword.is_active():
		return out
	var box := sword.hitbox(center)
	for t: Object in targets:
		var id := t.get_instance_id()
		if sword.has_hit(id) or not box.intersects(t.combat_rect()):
			continue
		sword.mark_hit(id)
		var contact := box.intersection(t.combat_rect()).get_center()
		if not t.take_strike(sword.strike_vector(), sword.damage, center):
			out["blocked"] += 1
			out["blocked_points"].append(contact)
			continue
		out["hits"] += 1
		out["points"].append(contact)
		if sword.dir == Sword.Dir.DOWN and t.pogo_able:
			out["pogo"] = true
	return out


## The first hazard touching `hurtbox`: {"damage": int, "from_x": float, "return": bool}, or {}.
static func hazard_hit(hurtbox: Rect2, hazards: Array) -> Dictionary:
	for h: Object in hazards:
		var damage := 0
		if h.has_method("attack_rect") and hurtbox.intersects(h.attack_rect()):
			damage = h.attack_damage
		elif hurtbox.intersects(h.hazard_rect()):
			damage = h.contact_damage
		if damage > 0:
			var from_x: float = h.hazard_rect().get_center().x
			return {"damage": damage, "from_x": from_x, "return": h.get("returns_to_safe") == true}
	return {}
