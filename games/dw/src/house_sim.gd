extends RefCounted

const AREA := Rect2i(20, 24, 26, 23)
const STEP := 0.1
const MASK := 0xffffffff
const BLOCKED := "#DTcfGsigpw"
const COVER := "cfGsigp"

var spec: Dictionary
var characters: Dictionary
var tuning: Dictionary
var house: Rect2i
var actors: Dictionary = {}
var survivors: Array[Dictionary] = []
var zombies: Array[Dictionary] = []
var crates: Dictionary = {}
var sounds: Array[Dictionary] = []
var rings: Array[Dictionary] = []
var loot := {"food": 0, "scrap": 0, "ammo": 0}
var ammo: int
var tick := 0
var status := "playing"
var roof_open := false
var lure: Variant = null
var _seed: int
var _pathfinder := AStarGrid2D.new()


static func data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/" + name + ".json"))


func _init() -> void:
	spec = data("m01")
	characters = data("characters")
	tuning = data("enemies").zombie
	var bounds: Dictionary = spec.roof
	house = Rect2i(int(bounds.x), int(bounds.y), int(bounds.w), int(bounds.h))
	_seed = int(spec.seed)
	ammo = int(characters.startAmmo)
	_pathfinder.region = AREA
	_pathfinder.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_pathfinder.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_pathfinder.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_pathfinder.update()
	for y in range(AREA.position.y, AREA.end.y):
		for x in range(AREA.position.x, AREA.end.x):
			var cell := Vector2i(x, y)
			_pathfinder.set_point_solid(cell, blocked(cell))
	for row: Dictionary in spec.survivors:
		var actor := _actor(row, "survivor")
		actor.weapon = characters[actor.kind].primary
		survivors.append(actor)
	for row: Dictionary in spec.enemies:
		if AREA.has_point(Vector2i(int(row.x), int(row.y))):
			zombies.append(_actor(row, "zombie"))
	for row: Dictionary in spec.crates:
		if AREA.has_point(Vector2i(int(row.x), int(row.y))):
			crates[row.id] = {
				"p": Vector2(row.x, row.y), "open": false, "food": int(row.get("food", 0)),
				"scrap": int(row.get("scrap", 0)), "ammo": int(row.get("ammo", 0)),
			}


func _actor(row: Dictionary, side: String) -> Dictionary:
	var position := Vector2(row.x, row.y)
	var facing: Array = row.get("facing", [0, 1])
	var actor := {
		"p": position, "prev": position, "facing": Vector2(facing[0], facing[1]).normalized(),
		"hp": int(tuning.hp if side == "zombie" else characters[row.kind].hp),
		"id": row.id, "kind": row.kind, "side": side, "stance": "walk", "order": {},
		"path": PackedVector2Array(), "cooldown": 0, "mode": "wander", "wait": 0,
		"goal": null, "prey": "", "seen_tick": 0, "repath_tick": 0,
		"gesture": "", "gesture_tick": -100, "gesture_delay": 0,
	}
	actors[row.id] = actor
	return actor


func tile(cell: Vector2i) -> String:
	return spec.map[cell.y][cell.x] if AREA.has_point(cell) else "#"


func blocked(cell: Vector2i) -> bool:
	return tile(cell) in BLOCKED


func inside(position: Vector2) -> bool:
	return house.has_point(Vector2i(position.round()))


func visible_in_world(position: Vector2) -> bool:
	return roof_open or not inside(position)


func line_clear(from: Vector2, to: Vector2, low := false) -> bool:
	var steps := ceili(from.distance_to(to) * 4.0)
	var start := Vector2i(from.round())
	var end := Vector2i(to.round())
	for index in range(1, steps):
		var cell := Vector2i(from.lerp(to, float(index) / steps).round())
		if cell == start or cell == end:
			continue
		var symbol := tile(cell)
		if symbol in "#DT" or (low and symbol in COVER):
			return false
	return true


func sees(zombie: Dictionary, survivor: Dictionary) -> bool:
	var offset: Vector2 = survivor.p - zombie.p
	var distance := offset.length()
	var low: bool = survivor.stance in ["crouch", "crawl"]
	var sight: Dictionary = tuning.sight
	if distance > float(sight.crouchRadius if low else sight.radius):
		return false
	if distance > 0.001 and offset.normalized().dot(zombie.facing) < cos(deg_to_rad(sight.angle / 2.0)):
		return false
	var hidden := low and distance > float(characters.adjacent)
	return (not hidden or tile(Vector2i(survivor.p.round())) != "b") and line_clear(zombie.p, survivor.p, hidden)


func cycle_stance(id: String) -> void:
	var actor: Dictionary = actors[id]
	var stances := ["walk", "crouch", "crawl"]
	actor.stance = stances[(stances.find(actor.stance) + 1) % stances.size()]


func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var source := Vector2i(from.round())
	var target := Vector2i(to.round())
	if blocked(source) or blocked(target):
		return PackedVector2Array()
	var result := _pathfinder.get_point_path(source, target)
	if not result.is_empty():
		result.remove_at(0)
	return result


func order_move(id: String, to: Vector2, run := false) -> bool:
	var actor: Dictionary = actors[id]
	var path := route(actor.p, to)
	if path.is_empty():
		return false
	_cancel_takedown(actor)
	actor.path = path
	actor.order = {"kind": "move", "run": run}
	return true


func order_target(id: String, kind: String, target: String, run := false) -> void:
	var actor: Dictionary = actors[id]
	_cancel_takedown(actor)
	actor.path = PackedVector2Array()
	actor.order = {"kind": kind, "target": target, "left": 0, "run": run, "repath": tick}


func throw_lure(id: String, at: Vector2) -> bool:
	var actor: Dictionary = actors[id]
	if actor.kind != "scout" or actor.hp <= 0 or actor.p.distance_to(at) > float(characters.scout.lure.range):
		return false
	for zombie in zombies:
		if lure != null and zombie.mode == "investigate" and zombie.goal == lure:
			_clear_goal(zombie)
	lure = at
	_face(actor, at)
	_gesture(actor, "throw")
	_emit(at, float(characters.scout.lure.radius))
	return true


func step() -> void:
	if status != "playing":
		return
	tick += 1
	for actor: Dictionary in actors.values():
		actor.prev = actor.p
		actor.cooldown = maxi(0, actor.cooldown - 1)
	for actor in survivors:
		if actor.hp > 0:
			_step_survivor(actor)
	if not roof_open:
		roof_open = survivors.any(func(actor: Dictionary) -> bool: return actor.hp > 0 and inside(actor.p))
	for zombie in zombies:
		if zombie.hp > 0:
			_step_zombie(zombie)
	sounds.clear()
	while not rings.is_empty() and tick - int(rings[0].tick) > 10:
		rings.pop_front()
	if survivors.any(func(actor: Dictionary) -> bool: return actor.hp <= 0):
		status = "failed"
	elif zombies.all(func(actor: Dictionary) -> bool: return actor.hp <= 0) and crates.values().all(
		func(crate: Dictionary) -> bool: return crate.open
	):
		status = "cleared"


func _step_survivor(actor: Dictionary) -> void:
	var order: Dictionary = actor.order
	if order.is_empty():
		return
	var profile: Dictionary = characters[actor.kind]
	var move_mode: String = "run" if order.run and actor.stance == "walk" else actor.stance
	var speed := float(profile.speed[move_mode])
	var radius := float(profile.get("moveNoise", {}).get(move_mode, characters.moveNoise[move_mode]))
	if order.kind == "move":
		_walk(actor, speed, radius)
		if actor.path.is_empty():
			_end_order(actor)
		return
	var target: Dictionary = crates[order.target] if order.kind == "open" else actors[order.target]
	if (order.kind == "open" and target.open) or (order.kind != "open" and target.hp <= 0):
		_cancel_takedown(actor)
		_end_order(actor)
		return
	var weapon_id: String = actor.weapon
	if weapon_id == "pistol" and ammo == 0:
		weapon_id = "club"
	var weapon: Dictionary = characters.weapons[weapon_id]
	var reach := float(weapon.range if order.kind == "attack" else characters.adjacent)
	if actor.p.distance_to(target.p) > reach or not line_clear(actor.p, target.p):
		_cancel_takedown(actor)
		order.left = 0
		if tick >= int(order.repath):
			actor.path = route(actor.p, target.p)
			order.repath = tick + 5
		_walk(actor, speed, radius)
		return
	actor.path = PackedVector2Array()
	_face(actor, target.p)
	match order.kind:
		"open":
			order.left += 1
			if int(order.left) >= roundi(float(spec.crateTime) / STEP):
				target.open = true
				for resource: String in loot:
					loot[resource] += target[resource]
				ammo += int(target.ammo)
				_end_order(actor)
		"takedown":
			if sees(target, actor):
				_cancel_takedown(actor)
				_end_order(actor)
				return
			if order.left == 0:
				# The kill lands on the last tick of the takedown time; the clip's grip is timed to it.
				_gesture(actor, "takedown", roundi(float(profile.takedown.time) / STEP) - 1)
			order.left += 1
			if int(order.left) >= roundi(float(profile.takedown.time) / STEP):
				target.hp = 0
				_end_order(actor)
		"attack":
			if actor.cooldown == 0:
				if weapon.get("ammo", false):
					ammo -= 1
				target.hp = maxi(0, int(target.hp) - int(weapon.damage))
				actor.cooldown = roundi(float(weapon.cooldown) / STEP)
				_gesture(actor, "attack")
				_emit(actor.p, float(weapon.noise))


func _step_zombie(zombie: Dictionary) -> void:
	var seen: Dictionary = {}
	var distance := INF
	for actor in survivors:
		var gap: float = actor.p.distance_to(zombie.p)
		if actor.hp > 0 and gap < distance and sees(zombie, actor):
			seen = actor
			distance = gap
	if not seen.is_empty():
		zombie.mode = "chase"
		zombie.prey = seen.id
		zombie.goal = seen.p
		zombie.seen_tick = tick
	if zombie.mode == "chase":
		if tick - int(zombie.seen_tick) > roundi(float(tuning.loseTrack) / STEP):
			_clear_goal(zombie)
		else:
			if not seen.is_empty() and distance <= float(characters.adjacent):
				_face(zombie, seen.p)
				if zombie.cooldown == 0:
					seen.hp = maxi(0, int(seen.hp) - int(tuning.bite.damage))
					zombie.cooldown = roundi(float(tuning.bite.cooldown) / STEP)
					_gesture(zombie, "attack")
					# Animation only: a bitten survivor flinches on the damage tick, unless dying
					# (the fall wins) or mid-takedown (the takedown continues).
					if seen.hp > 0 and not _takedown_running(seen):
						_gesture(seen, "hit")
				return
			if tick >= int(zombie.repath_tick):
				zombie.path = route(zombie.p, zombie.goal)
				zombie.repath_tick = tick + 5
			_walk(zombie, float(tuning.speed.chase), 0.0)
			return
	var heard: Dictionary = {}
	var volume := -INF
	for sound in sounds:
		var strength: float = sound.radius - zombie.p.distance_to(sound.at)
		if strength >= 0.0 and strength >= volume:
			heard = sound
			volume = strength
	if not heard.is_empty() and (zombie.mode != "investigate" or zombie.goal != heard.at):
		zombie.mode = "investigate"
		zombie.goal = heard.at
		zombie.path = route(zombie.p, heard.at)
	if zombie.mode == "investigate":
		_walk(zombie, float(tuning.speed.investigate), 0.0)
		if zombie.path.is_empty():
			_clear_goal(zombie)
			zombie.wait = roundi(float(tuning.wanderPause) / STEP)
		return
	if zombie.path.is_empty():
		if zombie.wait > 0:
			zombie.wait -= 1
		else:
			var radius := int(tuning.wanderRadius)
			var offset := Vector2(_random_offset(radius), _random_offset(radius))
			var goal: Vector2 = (zombie.p.round() + offset).clamp(Vector2(AREA.position), Vector2(AREA.end - Vector2i.ONE))
			zombie.path = route(zombie.p, goal)
			zombie.wait = roundi(float(tuning.wanderPause) / STEP)
	_walk(zombie, float(tuning.speed.wander), 0.0)


func _walk(actor: Dictionary, speed: float, noise_radius: float) -> void:
	var distance := speed * STEP
	var path: PackedVector2Array = actor.path
	var start: Vector2 = actor.p
	while not path.is_empty() and distance > 0.0:
		var waypoint := path[0]
		var gap: float = actor.p.distance_to(waypoint)
		_face(actor, waypoint)
		actor.p = actor.p.move_toward(waypoint, distance)
		distance -= gap
		if distance >= 0.0:
			path.remove_at(0)
	actor.path = path
	if actor.p != start:
		_emit(actor.p, noise_radius, false)


func _face(actor: Dictionary, at: Vector2) -> void:
	if not at.is_equal_approx(actor.p):
		actor.facing = (at - actor.p).normalized()


func _end_order(actor: Dictionary) -> void:
	actor.order = {}
	actor.path = PackedVector2Array()


func _clear_goal(zombie: Dictionary) -> void:
	zombie.mode = "wander"
	zombie.goal = null
	zombie.path = PackedVector2Array()


func _gesture(actor: Dictionary, name: String, delay := 0) -> void:
	actor.gesture = name
	actor.gesture_tick = tick
	actor.gesture_delay = delay


# Stop a takedown in progress (spotted, target moved off or died, new order). Animation only.
func _cancel_takedown(actor: Dictionary) -> void:
	if _takedown_running(actor):
		actor.gesture = ""
		actor.gesture_tick = -100
		actor.gesture_delay = 0


func _takedown_running(actor: Dictionary) -> bool:
	return actor.gesture == "takedown" and actor.order.get("kind") == "takedown" and int(actor.order.get("left", 0)) > 0


func _emit(at: Vector2, radius: float, show_ring := true) -> void:
	if radius <= 0.0:
		return
	var sound := {"at": at, "radius": radius, "tick": tick}
	sounds.append(sound)
	if show_ring:
		rings.append(sound)


func _random_offset(radius: int) -> int:
	_seed = (_seed + 0x6d2b79f5) & MASK
	var value := ((_seed ^ (_seed >> 15)) * (_seed | 1)) & MASK
	value ^= (value + (((value ^ (value >> 7)) * (value | 61)) & MASK)) & MASK
	var sample := float((value ^ (value >> 14)) & MASK) / 4294967296.0
	return floori(sample * (radius * 2 + 1)) - radius
