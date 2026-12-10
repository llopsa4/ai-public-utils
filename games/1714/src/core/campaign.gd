class_name Campaign
extends Node
## Owns the clock and the saves. Drives the clock from _physics_process (fixed steps), autosaves at
## the start of each day and before each beat marked "autosave", and offers manual save and load.
## Other systems register a section with add_section(name, getter, setter) so their state is
## saved and restored with the calendar.

signal loaded(slot: String)

var clock := GameClock.new()
var resources := Stockpile.new()
var forts: Fortifications
var siege: Siege
var army: Army
var saves: SaveGame
var _sections: Dictionary = {}   ## name -> {"get": Callable, "set": Callable}


func _init(save_dir: String = "") -> void:
	saves = SaveGame.new(save_dir)
	forts = Fortifications.new(resources)
	siege = Siege.new(forts, resources)
	army = Army.new(forts, siege, resources)
	clock.setup(GameClock.load_cfg())
	# The stockpile, the works, the army (the night's sorties wreck works before the sappers dig) and
	# the siege must see a new day before the autosave below, so the save holds that day's state.
	# Assaults go in on beat_reached, after the save before the beat; the army fights them in rounds
	# as the clock runs (_physics_process).
	clock.day_started.connect(_on_day_for_resources)
	clock.day_started.connect(_on_day_for_forts)
	clock.day_started.connect(_on_day_for_army)
	clock.day_started.connect(_on_day_for_siege)
	clock.day_started.connect(_on_day_started)
	clock.beat_pending.connect(_on_beat_pending)
	clock.beat_reached.connect(_on_beat_reached)
	add_section("calendar", clock.to_dict, clock.from_dict)
	add_section("resources", resources.to_dict, resources.from_dict)
	add_section("structures", forts.to_dict, forts.from_dict)
	add_section("siege", siege.to_dict, siege.from_dict)
	add_section("units", army.to_dict, army.from_dict)


func _physics_process(delta: float) -> void:
	clock.advance(delta)
	army.advance_battle_to(minute_now())


## The current in-game minute (Battle.minute_of): day number * 1440 + minutes into the day.
func minute_now() -> int:
	return clock.day * 1440 + int(floor(clock.day_progress() * 1440.0))


## Starts a new campaign on the first day.
func start_new() -> void:
	clock.setup(GameClock.load_cfg())
	resources.begin(clock.day)
	forts.begin(clock.day)
	siege.begin(clock.day)
	army.begin(clock.day)
	clock.begin()


func add_section(section: String, getter: Callable, setter: Callable) -> void:
	_sections[section] = {"get": getter, "set": setter}


func snapshot() -> Dictionary:
	var out := {}
	for s in _sections:
		out[s] = _sections[s]["get"].call()
	return out


func _label() -> String:
	return clock.date()


func _on_day_for_resources(day: int, _date: String) -> void:
	resources.advance_to(day)


func _on_day_for_forts(day: int, _date: String) -> void:
	forts.advance_to(day)


func _on_day_for_army(day: int, _date: String) -> void:
	army.advance_to(day)


func _on_day_for_siege(day: int, _date: String) -> void:
	siege.advance_to(day)


func _on_beat_reached(_beat: Dictionary) -> void:
	siege.launch_due(clock.day)


func _on_day_started(_day: int, _date: String) -> void:
	saves.write("auto_day", snapshot(), _label())


func _on_beat_pending(beat: Dictionary) -> void:
	if bool(beat.get("autosave", false)):
		saves.write("auto_beat", snapshot(), "%s (%s)" % [beat.id, _label()])


## Manual save into "manual_1".."manual_N". Refused unless the game is paused.
func save_manual(slot: String) -> bool:
	if not clock.is_paused() or not slot.begins_with("manual_"):
		return false
	return saves.write(slot, snapshot(), _label()) == OK


## Loads any slot. Restores every registered section; returns false and changes nothing if the
## slot is missing or any section is unusable. The game comes back paused so the player can look first.
func load_slot(slot: String) -> bool:
	var data := saves.read(slot)
	if data.is_empty():
		return false
	var before := snapshot()
	for s in _sections:
		if not data.has(s) or not _sections[s]["set"].call(data[s]):
			for r in _sections:
				if before.has(r):
					_sections[r]["set"].call(before[r])
			return false
	clock.set_speed(0)
	loaded.emit(slot)
	# A save taken before a beat holds the day after its start, so the beat's assault is still due.
	siege.launch_due(clock.day)
	return true
