extends Node
## A ship's charge bar and role modules (DESIGN §5, §6). Add it as a child named "Abilities" of the
## ship body, next to its Hull. Pilots (the player now; wingman and enemy AI later) call request()
## for an input slot; the active role's ability in that slot fires if the bar holds its cost and its
## cooldown is over. A paradigm shift is set_role(). A loadout without a charge bar makes every
## ability free, so enemies can use the same system on cooldowns alone.

signal used(ability: RefCounted, slot: String)
## reason is "empty" (not enough charge) or "none" (no ability in that slot).
signal blocked(slot: String, reason: String)
signal role_changed(role_id: String)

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

var _input_buffer := 0.12
var _pending := {}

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
	bar = ChargeBar.new(data["charge_bar"]) if data.has("charge_bar") else null
	roles.clear()
	for role_id: String in data.get("roles", []):
		roles.append(RoleModule.new(role_id, table["roles"][role_id], table["abilities"]))
	active_role = roles[0] if not roles.is_empty() else null
	_pending.clear()
	var hull := Hull.of(get_parent())
	if hull != null and data.has("hull"):
		hull.setup(float(data["hull"]), data.get("team", hull.team))


func role_ids() -> Array:
	return roles.map(func(role: RefCounted) -> String: return role.id)


## Makes `role_id` the active role (a paradigm shift). Returns false if the ship lacks that role.
func set_role(role_id: String) -> bool:
	for role: RefCounted in roles:
		if role.id == role_id:
			if role != active_role:
				active_role = role
				_pending.clear()
				role_changed.emit(role_id)
			return true
	return false


## The active role's ability in `slot`, or null.
func ability(slot: String) -> RefCounted:
	return active_role.ability(slot) if active_role != null else null


## Uses the ability in `slot` toward `aim_point` (a Vector3, or null for straight ahead). Returns
## true if it fired now. A press blocked only by the cooldown is kept for the input buffer.
func request(slot: String, aim_point: Variant = null) -> bool:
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
	if not chosen.is_ready():
		return "cooldown"
	if bar != null and not bar.spend(chosen.cost):
		return "empty"
	chosen.activate(ship, aim_point, active_role.id)
	used.emit(chosen, slot)
	return "ok"
