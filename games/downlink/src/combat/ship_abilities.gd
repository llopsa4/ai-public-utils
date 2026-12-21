extends Node
## A ship's charge bar and role modules (DESIGN §5, §6). Add it as a child named "Abilities" of the
## ship body, next to its Hull. Pilots (the player now; wingman and enemy AI later) call request()
## for an input slot; the active role's ability in that slot fires if the bar holds its cost and its
## cooldown is over. A paradigm shift is set_role(). A loadout without a charge bar makes every
## ability free, so enemies can use the same system on cooldowns alone.
## The player's weapon swap (DESIGN §18) is shift(): the next role becomes active after the loadout's
## swap_seconds, and nothing fires during the swap. Roles gained in a run arrive through add_role().

signal used(ability: RefCounted, slot: String)
## reason is "empty" (not enough charge), "swapping" (a weapon swap is under way) or "none" (no
## ability in that slot).
signal blocked(slot: String, reason: String)
signal role_changed(role_id: String)
## A weapon swap toward `role_id` has begun; role_changed follows when it ends.
signal swap_started(role_id: String)

const DATA_PATH := "res://data/abilities.json"
const ChargeBar := preload("res://src/combat/charge_bar.gd")
const RoleModule := preload("res://src/combat/role_module.gd")
const Hull := preload("res://src/combat/hull.gd")

## A key in the `loadouts` table of data/abilities.json. Empty: call configure() from code.
@export var loadout := ""

## The charge bar, or null for a ship whose abilities are free.
var bar: RefCounted
var roles: Array = []
var active_role: RefCounted
## Seconds a shift() takes before the next role is active.
var swap_seconds := 0.0
## Weapons are locked (the base, DESIGN §19): every request does nothing, with no sound or flash.
var locked := false

var _input_buffer := 0.12
var _pending := {}
var _swap_to: RefCounted
var _swap_left := 0.0

@onready var ship: Node3D = get_parent()


func _ready() -> void:
	if loadout != "":
		var table := load_table()
		configure(table["loadouts"][loadout], table)


static func load_table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))


## Builds the bar and role modules from a loadout entry; also sets up the ship's Hull when the
## loadout names `hull` and `team`.
func configure(data: Dictionary, table: Dictionary = {}) -> void:
	if table.is_empty():
		table = load_table()
	_input_buffer = float(table.get("input_buffer", _input_buffer))
	swap_seconds = float(data.get("swap_seconds", 0.0))
	bar = ChargeBar.new(data["charge_bar"]) if data.has("charge_bar") else null
	roles.clear()
	for role_id: String in data.get("roles", []):
		roles.append(RoleModule.new(role_id, table["roles"][role_id], table["abilities"]))
	active_role = roles[0] if not roles.is_empty() else null
	_pending.clear()
	_swap_to = null
	var hull := Hull.of(get_parent())
	if hull != null and data.has("hull"):
		hull.setup(float(data["hull"]), data.get("team", hull.team))


func role_ids() -> Array:
	return roles.map(func(role: RefCounted) -> String: return role.id)


func has_role(role_id: String) -> bool:
	return role_ids().has(role_id)


## Adds a role module from data/abilities.json (a weapon gained in the run). The active role stays.
## Returns false if the ship already has it.
func add_role(role_id: String, table: Dictionary = {}) -> bool:
	if has_role(role_id):
		return false
	if table.is_empty():
		table = load_table()
	roles.append(RoleModule.new(role_id, table["roles"][role_id], table["abilities"]))
	if active_role == null:
		active_role = roles[0]
	return true


## Makes `role_id` the active role at once (a paradigm shift). Returns false if the ship lacks it.
func set_role(role_id: String) -> bool:
	for role: RefCounted in roles:
		if role.id == role_id:
			_swap_to = null
			if role != active_role:
				active_role = role
				_pending.clear()
				role_changed.emit(role_id)
			return true
	return false


## Starts the weapon swap to the role `step` places along (1 next, -1 previous), which becomes active
## after swap_seconds. Returns false with fewer than two roles or while a swap is under way.
func shift(step: int) -> bool:
	if roles.size() < 2 or is_swapping():
		return false
	var index := posmod(roles.find(active_role) + step, roles.size())
	_pending.clear()
	if swap_seconds <= 0.0:
		return set_role(roles[index].id)
	_swap_to = roles[index]
	_swap_left = swap_seconds
	swap_started.emit(_swap_to.id)
	return true


func is_swapping() -> bool:
	return _swap_to != null


## The role a swap under way leads to, or null.
func swap_target() -> RefCounted:
	return _swap_to


## True if the ability in `slot` would fire now if requested (charge, cooldown and swap allowing).
func can_use(slot: String) -> bool:
	var chosen := ability(slot)
	return chosen != null and not is_swapping() and chosen.is_ready() and _affordable(chosen)


## True if the bar holds the price of one use of the ability in `slot`, whatever its cooldown.
func can_afford(slot: String) -> bool:
	var chosen := ability(slot)
	return chosen != null and _affordable(chosen)


## The active role's ability in `slot`, or null.
func ability(slot: String) -> RefCounted:
	return active_role.ability(slot) if active_role != null else null


## Uses the ability in `slot` toward `aim_point` (a Vector3, or null for straight ahead). Returns
## true if it fired now. A press blocked only by the cooldown is kept for the input buffer.
func request(slot: String, aim_point: Variant = null) -> bool:
	if locked:
		_pending.clear()
		return false
	var result := _try(slot, aim_point)
	if result == "cooldown":
		_pending[slot] = {"time_left": _input_buffer, "aim": aim_point}
	elif result != "ok":
		blocked.emit(slot, result)
	return result == "ok"


func _physics_process(delta: float) -> void:
	if bar != null:
		bar.tick(delta)
	for role: RefCounted in roles:
		role.tick(delta)
	if _swap_to != null:
		_swap_left -= delta
		if _swap_left <= 0.0:
			set_role(_swap_to.id)
	for slot: String in _pending.keys():
		var pending: Dictionary = _pending[slot]
		pending["time_left"] -= delta
		var result := _try(slot, pending["aim"])
		if result != "cooldown" or pending["time_left"] <= 0.0:
			_pending.erase(slot)


func _try(slot: String, aim_point: Variant) -> String:
	var chosen := ability(slot)
	if chosen == null:
		return "none"
	if is_swapping():
		return "swapping"
	if not chosen.is_ready():
		return "cooldown"
	if not _pay(chosen):
		return "empty"
	chosen.activate(ship, aim_point, active_role.id)
	used.emit(chosen, slot)
	return "ok"


## Whether the bar could pay for one use of `chosen` now.
func _affordable(chosen: RefCounted) -> bool:
	if bar == null:
		return true
	if chosen.drain <= 0.0:
		return bar.can_spend(chosen.cost)
	if chosen.ran_dry and bar.full_segments() < chosen.restart_segments:
		return false
	return bar.charge + ChargeBar.EPSILON >= chosen.drain


## Takes the cost of one use from the bar. A drained weapon that cannot pay runs dry until
## restart_segments are full again, so an empty bar does not trickle single rounds.
func _pay(chosen: RefCounted) -> bool:
	if bar == null:
		return true
	if chosen.drain <= 0.0:
		return bar.spend(chosen.cost)
	if chosen.ran_dry:
		if bar.full_segments() < chosen.restart_segments:
			return false
		chosen.ran_dry = false
	if bar.drain(chosen.drain, chosen.refill_pause):
		return true
	chosen.ran_dry = true
	return false
