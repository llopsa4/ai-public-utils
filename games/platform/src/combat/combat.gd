class_name Combat
extends RefCounted
## Hit resolution between the hero's gun and melee, things they can hit, and things that hurt the hero.
##
## A strike target (group TARGETS) offers `combat_rect() -> Rect2`, `pogo_able: bool` and
## `take_strike(direction: Vector2, damage: int, origin: Vector2) -> bool` (false: the blow was
## blocked; origin is the hero's centre). A hero hazard (group HAZARDS) offers
## `hazard_rect() -> Rect2` and `contact_damage: int`, and optionally `attack_rect() -> Rect2` with
## `attack_damage: int` (an attack's active area; empty when idle), `returns_to_safe: bool` and
## `spend()`, called when its blow lands on the hero (a round that is then used up).
## Rects are on the play plane, y up.

const TARGETS := "combat_target"
const HAZARDS := "hero_hazard"


## Applies the melee's active swing to `targets`; each target is hit at most once per swing.
## Returns {"hits": int, "blocked": int, "pogo": bool, "points": Array[Vector2],
## "blocked_points": Array[Vector2]}; pogo is true when a down strike landed on a pogo-able target.
## The points are where the blade met each target (the centre of the overlap), for effects.
static func strike(melee: Melee, center: Vector2, targets: Array) -> Dictionary:
	var out := {"hits": 0, "blocked": 0, "pogo": false, "points": [], "blocked_points": []}
	if not melee.is_active():
		return out
	var box := melee.hitbox(center)
	for t: Object in targets:
		var id := t.get_instance_id()
		if melee.has_hit(id) or not box.intersects(t.combat_rect()):
			continue
		melee.mark_hit(id)
		var contact := box.intersection(t.combat_rect()).get_center()
		if not t.take_strike(melee.strike_vector(), melee.damage, center):
			out["blocked"] += 1
			out["blocked_points"].append(contact)
			continue
		out["hits"] += 1
		out["points"].append(contact)
		if melee.dir == Melee.Dir.DOWN and t.pogo_able:
			out["pogo"] = true
	return out


## Resolves one round fired from `center`: the nearest target in its lane takes it, unless a wall
## `wall_distance` metres along the lane is closer. Returns the same keys as `strike` plus
## {"from": Vector2, "to": Vector2}, the round's path. "pogo" is true when a down shot landed on a
## pogo-able target within the gun's bounce_reach.
static func shoot(gun: Gun, center: Vector2, targets: Array, wall_distance := INF) -> Dictionary:
	var from := gun.origin(center)
	var along := gun.vector()
	var travelled := minf(gun.reach(), wall_distance)
	var lane := gun.lane(center, travelled)
	var struck: Object = null
	for t: Object in targets:
		var rect: Rect2 = t.combat_rect()
		if not lane.intersects(rect):
			continue
		var distance := _entry(from, along, rect)
		if struck == null or distance < travelled:
			struck = t
			travelled = distance
	var to := from + along * travelled
	var out := {"hits": 0, "blocked": 0, "pogo": false, "points": [], "blocked_points": [], "from": from, "to": to}
	if struck == null:
		return out
	if not struck.take_strike(along, gun.damage, center):
		out["blocked"] = 1
		out["blocked_points"].append(to)
		return out
	out["hits"] = 1
	out["points"].append(to)
	out["pogo"] = gun.dir == Melee.Dir.DOWN and struck.pogo_able and travelled <= gun.bounce_reach
	return out


## Distance along an axis-aligned `along` from `from` to where it enters `rect`; 0 when inside.
static func _entry(from: Vector2, along: Vector2, rect: Rect2) -> float:
	var near := rect.position.x - from.x if along.x > 0.0 else from.x - rect.end.x
	if along.x == 0.0:
		near = rect.position.y - from.y if along.y > 0.0 else from.y - rect.end.y
	return maxf(near, 0.0)


## The first hazard touching `hurtbox`: {"damage": int, "from_x": float, "return": bool,
## "source": Object}, or {}.
static func hazard_hit(hurtbox: Rect2, hazards: Array) -> Dictionary:
	for h: Object in hazards:
		var damage := 0
		if h.has_method("attack_rect") and hurtbox.intersects(h.attack_rect()):
			damage = h.attack_damage
		elif hurtbox.intersects(h.hazard_rect()):
			damage = h.contact_damage
		if damage > 0:
			var from_x: float = h.hazard_rect().get_center().x
			return {"damage": damage, "from_x": from_x, "return": h.get("returns_to_safe") == true, "source": h}
	return {}
