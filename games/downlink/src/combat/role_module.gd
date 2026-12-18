extends RefCounted
## The weapon module for one role a ship carries (DESIGN §6): which ability sits in each input
## slot. A paradigm shift swaps the ship's active module; the charge bar stays with the ship.

const Ability := preload("res://src/combat/ability.gd")
## "primary" is left click, "ability" is right click (DESIGN §7).
const SLOTS := ["primary", "ability"]

var id: String
var display_name: String
var _slots := {}


func _init(role_id: String, role_data: Dictionary, ability_table: Dictionary) -> void:
	id = role_id
	display_name = role_data.get("name", role_id)
	for slot: String in SLOTS:
		var ability_id = role_data.get(slot)
		if ability_id == null:
			continue
		if not ability_table.has(ability_id):
			push_error("Role %s names an unknown ability: %s" % [role_id, ability_id])
			continue
		_slots[slot] = Ability.new(ability_id, ability_table[ability_id])


## The ability in `slot`, or null.
func ability(slot: String) -> RefCounted:
	return _slots.get(slot)


func tick(delta: float) -> void:
	for slot_ability: RefCounted in _slots.values():
		slot_ability.tick(delta)
