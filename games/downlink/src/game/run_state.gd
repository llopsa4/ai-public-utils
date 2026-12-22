extends Node
## Session progress for the Canyons run (DESIGN §18), as the RunState autoload. The run count, the
## rooms cleared in total and the unlocks last while the game is open and reset when it quits
## (Phase 5 saves them). Within a run it tracks the room and the leader's hull carried between rooms.
## It also owns the fade between rooms: taking an exit beacon fades out, opens the next room and
## fades back in. Any other way into the mission scene (New game on the title, the base's Launch pad) starts a new run.
## Route rewards (D28, data/rewards.json): from room 4 a clear offers one beacon per route reward.
## The upgrades taken last for the current run only and are applied to the leader in every room.
## The New weapon route (D29) adds a role to the leader for the rest of the run. It is offered from the
## reward's from_run on, and not again once its role is taken in the run.
## Salvage (D38, DESIGN §19) is the kept currency: each enemy kind pays its `salvage` from
## data/enemies.json when it is destroyed, and the Salvage route pays a lump. The total survives Link
## lost and new runs; the run's kills and Salvage reset when a new run starts.
## Saving (D39, DESIGN §19, src/game/save_game.gd): the progress above is written to one save file at
## the start of a run, after each room clear and at the end of a run, and when the window closes mid-run.
## A save still marked run-in-progress when it is loaded counts as a link drop. Nothing is written until
## the title turns `autosave` on, so tests that open the mission directly never touch the player's save.
## The base (D40, DESIGN §19): both endings lead there. The first arrival marks the Fabricator open;
## `launch()` fades from the Launch pad into room 1 of a new run.
## The Fabricator (D42, data/fabricator.json): four tracks of three ranks, bought one rank at a time with
## the kept Salvage. A rank applies to the leader in every room, before the run's own boosts, and each
## purchase saves.

signal room_entered(room_number: int)
## Salvage changed: the new total and what was just gained.
signal salvage_changed(total: int, gained: int)

const ROOMS_PATH := "res://data/rooms.json"
const REWARDS_PATH := "res://data/rewards.json"
const ENEMIES_PATH := "res://data/enemies.json"
const MISSION_PATH := "res://src/game/mission.tscn"
const BASE_PATH := "res://src/base/base.tscn"
const TITLE_PATH := "res://src/game/title.tscn"
const BASE_DATA_PATH := "res://data/base.json"
const FABRICATOR_PATH := "res://data/fabricator.json"
const FADE_COLOR := Color(0.02, 0.03, 0.04)
const Hull := preload("res://src/combat/hull.gd")
const SaveGame := preload("res://src/game/save_game.gd")
const RoleModule := preload("res://src/combat/role_module.gd")

var data: Dictionary
var rewards: Dictionary
var enemy_data: Dictionary
## Upgrade ids taken in the current run, in order (one may repeat).
var upgrades_taken: Array[String] = []
## Role ids gained from the New weapon route in the current run.
var weapons_taken: Array[String] = []
## Draws route order and upgrade offers. Tests may seed it.
var rng := RandomNumberGenerator.new()
## Runs started, counting the current one. Saved.
var run_count := 0
## Rooms cleared across every run. Saved.
var rooms_cleared_total := 0
## Unlock ids reached (the §17 ladder). Saved.
var unlocks := {}
## The current room within the run, from 0.
var room_index := 0
## Leader hull carried into the current room; below zero means a fresh, full hull.
var carried_hull := -1.0
## Ines's run lines (D31) already played, by id. Saved.
var lines_heard := {}
## Salvage kept in total across runs. Saved.
var salvage := 0
## Fabricator rank per track id (D42); empty until the first purchase. Saved.
var fabricator := {}
## A run has started and not yet ended. Saved, so a quit mid-run shows up on the next load.
var run_in_progress := false
## The save that was loaded still had a run in progress: that run ended as a link drop.
var link_dropped := false
## Whether changes are written to the save file. The title turns it on.
var autosave := false
## Rooms cleared, enemies destroyed and Salvage recovered in the current run, for the run report.
var run_rooms := 0
var run_kills := 0
var run_salvage := 0
## The base's layout and building data (data/base.json).
var base: Dictionary
## The Fabricator's tracks and rank costs (data/fabricator.json).
var fabricator_data: Dictionary

var _next_room_pending := false
var _transitioning := false
var _mission: PackedScene
var _fade: ColorRect
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	data = JSON.parse_string(FileAccess.get_file_as_string(ROOMS_PATH))
	rewards = JSON.parse_string(FileAccess.get_file_as_string(REWARDS_PATH))
	enemy_data = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_PATH))
	base = JSON.parse_string(FileAccess.get_file_as_string(BASE_DATA_PATH))
	fabricator_data = JSON.parse_string(FileAccess.get_file_as_string(FABRICATOR_PATH))
	rng.randomize()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = FADE_COLOR
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)
	_set_fade(0.0)


func _notification(what: int) -> void:
	# Closing the window mid-run keeps the Salvage gathered since the last room clear.
	if what == NOTIFICATION_WM_CLOSE_REQUEST and run_in_progress:
		save()


func room_count() -> int:
	return data["rooms"].size()


## The current room, counted from 1.
func room_number() -> int:
	return room_index + 1


func current_room() -> Dictionary:
	return data["rooms"][room_index]


func is_final_room() -> bool:
	return room_index >= room_count() - 1


func layout(layout_name: String) -> Dictionary:
	return data["layouts"][layout_name]


func unlock(id: String) -> void:
	unlocks[id] = true


func has_unlock(id: String) -> bool:
	return unlocks.has(id)


## Marks a run line as played. True only the first time in the session, so each plays once.
func hear_line(id: String) -> bool:
	if lines_heard.has(id):
		return false
	lines_heard[id] = true
	return true


## The launch lines (D43): one plays at each launch after run 1.
const LAUNCH_LINES: Array[String] = ["launch_1", "launch_2", "launch_3", "launch_4", "launch_5"]
## The launch line played last, so the next one differs. Not saved: a new session may repeat it once.
var last_launch_line := ""


## Picks the launch line for this launch: random from the pool, never the one played last. `roll` in
## [0, 1) picks among the others (tests pass it; a game leaves it negative for a random one).
func pick_launch_line(roll := -1.0) -> String:
	var choices: Array[String] = []
	choices.assign(LAUNCH_LINES.filter(func(id: String) -> bool: return id != last_launch_line))
	if roll < 0.0:
		roll = randf()
	last_launch_line = choices[mini(int(roll * choices.size()), choices.size() - 1)]
	return last_launch_line


## The Ines line for the first arrival at the base: the run that brought the player here was cleared
## (the Canyons clear line was heard) or lost (a Link lost, an abandon or a link drop).
func arrival_line() -> String:
	if not link_dropped and lines_heard.has("canyons_clear"):
		return "base_canyons_clear"
	return "base_link_lost"


func is_transitioning() -> bool:
	return _transitioning


func fade_alpha() -> float:
	return _fade.color.a


## Called by the room flow when a mission scene opens. A room reached through a beacon continues
## the run; anything else starts a new run at room 1 with a full hull.
func begin_room() -> void:
	if _next_room_pending:
		_next_room_pending = false
	else:
		run_count += 1
		room_index = 0
		carried_hull = -1.0
		upgrades_taken.clear()
		weapons_taken.clear()
		run_rooms = 0
		run_kills = 0
		run_salvage = 0
		run_in_progress = true
		save()
	room_entered.emit(room_number())


func room_cleared() -> void:
	rooms_cleared_total += 1
	run_rooms += 1
	save()


## The run is over, by Link lost or Canyons clear. Salvage and rooms cleared are kept.
func end_run() -> void:
	run_in_progress = false
	save()


# --- Saving (D39) ----------------------------------------------------------------------------------

## What the save file holds (see SaveGame).
func save_data() -> Dictionary:
	var unlock_ids: Array[String] = []
	unlock_ids.assign(unlocks.keys())
	unlock_ids.sort()
	var line_ids: Array[String] = []
	line_ids.assign(lines_heard.keys())
	line_ids.sort()
	return {
		"run_count": run_count,
		"rooms_cleared": rooms_cleared_total,
		"unlocks": unlock_ids,
		"lines_heard": line_ids,
		"salvage": salvage,
		"fabricator": fabricator.duplicate(),
		"run_in_progress": run_in_progress,
	}


## Writes the save when `autosave` is on. True when a file was written.
func save() -> bool:
	return autosave and SaveGame.write(save_data())


## Loads the save over everything saved. A run still marked in progress ended as a link drop: it is
## closed, `link_dropped` is set and the Salvage and rooms cleared stay. False when there is no
## readable save (an unreadable one is kept as `.bak`) and nothing changes.
func load_save() -> bool:
	var data := SaveGame.read()
	if data.is_empty():
		return false
	reset_progress()
	run_count = data["run_count"]
	rooms_cleared_total = data["rooms_cleared"]
	salvage = data["salvage"]
	fabricator = data["fabricator"]
	for id: String in data["unlocks"]:
		unlocks[id] = true
	for id: String in data["lines_heard"]:
		lines_heard[id] = true
	link_dropped = data["run_in_progress"]
	if link_dropped:
		save()
	return true


## New game: erases the save and starts over with no progress.
func new_game() -> void:
	SaveGame.erase()
	reset_progress()


## Clears everything the save holds, and the current run with it.
func reset_progress() -> void:
	run_count = 0
	rooms_cleared_total = 0
	unlocks.clear()
	lines_heard.clear()
	last_launch_line = ""
	salvage = 0
	fabricator.clear()
	run_in_progress = false
	link_dropped = false
	room_index = 0
	carried_hull = -1.0
	upgrades_taken.clear()
	weapons_taken.clear()
	run_rooms = 0
	run_kills = 0
	run_salvage = 0
	_next_room_pending = false


# --- The base (D40) --------------------------------------------------------------------------------

## The drone reaches the base after a run, or on Continue. The first arrival marks the Fabricator open.
## Every arrival gives the next drone a full hull and writes the save. True on the first arrival.
func arrive_at_base() -> bool:
	var first := not has_unlock("fabricator")
	unlock("fabricator")
	run_in_progress = false
	carried_hull = -1.0
	_next_room_pending = false
	save()
	return first


## Whether a building of the base is open: the pad from the start, the Fabricator from the first
## arrival, and the others not in Phase 5.
func building_open(id: String) -> bool:
	match base["buildings"][id]["opens"]:
		"start":
			return true
		"first_arrival":
			return has_unlock(id)
	return false


## Quit to title (D41): saves with a run in progress still marked, so the next Continue counts it as a link
## drop with the Salvage and rooms cleared kept, then fades to the title. The title reloads everything
## from the save (Continue) or erases it (New game), so the in-memory progress needs no clearing.
func quit_to_title() -> void:
	if _transitioning:
		return
	_transitioning = true
	save()
	await _switch_scene(TITLE_PATH, true)


## Fades from the base into room 1 of a new run. The mission scene starts the run when it opens.
func launch() -> void:
	if _transitioning:
		return
	_transitioning = true
	_next_room_pending = false
	await _switch_scene(MISSION_PATH, false)


# --- Salvage (D38) ---------------------------------------------------------------------------------

## The Salvage an enemy of `kind` pays when destroyed (data/enemies.json).
func salvage_for(kind: String) -> int:
	return int(enemy_data[kind]["salvage"])


## Counts a kill of an enemy of `kind` and pays its Salvage. Returns the amount.
func record_kill(kind: String) -> int:
	run_kills += 1
	var amount := salvage_for(kind)
	add_salvage(amount)
	return amount


## Pays Salvage out of the total (a Fabricator rank). The run's recovered tally stays as it was.
func spend_salvage(amount: int) -> void:
	if amount <= 0:
		return
	salvage = maxi(salvage - amount, 0)
	salvage_changed.emit(salvage, -amount)


## Adds Salvage to the total and to this run's tally.
func add_salvage(amount: int) -> void:
	if amount <= 0:
		return
	salvage += amount
	run_salvage += amount
	salvage_changed.emit(salvage, amount)


## The lump the Salvage route pays.
func route_salvage() -> int:
	return int(rewards["rewards"]["salvage"]["amount"])


# --- the Fabricator (D42) --------------------------------------------------------------------------

## The track ids in panel order.
func fabricator_tracks() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(fabricator_data["tracks"].keys())
	return ids


## The track entry for `id` from data/fabricator.json (name, text, stat, delta).
func fabricator_track(id: String) -> Dictionary:
	return fabricator_data["tracks"][id]


## Ranks a track can reach.
func fabricator_max_rank() -> int:
	return (fabricator_data["costs"] as Array).size()


## The bought rank of a track, from 0. A save with a larger number (or an unknown track) is held to the
## data's range.
func fabricator_rank(id: String) -> int:
	return clampi(int(fabricator.get(id, 0)), 0, fabricator_max_rank())


func fabricator_is_max(id: String) -> bool:
	return fabricator_rank(id) >= fabricator_max_rank()


## The Salvage the next rank of a track costs, or -1 when the track is full.
func fabricator_cost(id: String) -> int:
	if fabricator_is_max(id):
		return -1
	return int(fabricator_data["costs"][fabricator_rank(id)])


func can_buy_rank(id: String) -> bool:
	return fabricator_data["tracks"].has(id) and not fabricator_is_max(id) and salvage >= fabricator_cost(id)


## Buys the next rank of a track: spends its cost, raises the rank and saves. False, with nothing
## changed, when the track is full or the Salvage is short.
func buy_rank(id: String) -> bool:
	if not can_buy_rank(id):
		return false
	var cost := fabricator_cost(id)
	fabricator[id] = fabricator_rank(id) + 1
	spend_salvage(cost)
	save()
	return true


## Hull a Field repair rank restores at the start of a room whose leader has `max_hull`.
func field_repair_amount(max_hull: float) -> float:
	var total := 0.0
	for id: String in fabricator_tracks():
		var track := fabricator_track(id)
		if track["stat"] == "field_repair":
			total += max_hull * float(track["delta"]) * fabricator_rank(id)
	return total


## Applies the bought ranks of the stat tracks to a freshly built leader.
func _apply_fabricator(leader: Node3D) -> void:
	for id: String in fabricator_tracks():
		var track := fabricator_track(id)
		var rank := fabricator_rank(id)
		if rank > 0 and track["stat"] != "field_repair":
			_apply_stat(leader, track["stat"], 1.0 + float(track["delta"]) * rank)


# --- route rewards (D28) ---------------------------------------------------------------------------

## The rewards of the current room's exit beacons, one per beacon. Before route_from_room a clear
## lights a single plain beacon, whose reward is "". The first route choice unlocks "route_choice".
func route_rewards() -> Array[String]:
	if room_number() < int(rewards["route_from_room"]):
		return [""]
	unlock("route_choice")
	var pool: Array[String] = []
	for reward: String in rewards["route_pool"]:
		if is_offered(reward):
			pool.append(reward)
	_shuffle(pool)
	pool.resize(mini(pool.size(), (current_room().get("exits", []) as Array).size()))
	return pool


## Whether a route reward can be offered now: not before its from_run, and a weapon only until its
## role is taken in this run.
func is_offered(reward: String) -> bool:
	var entry: Dictionary = rewards["rewards"][reward]
	if run_count < int(entry.get("from_run", 1)):
		return false
	return not (entry.has("role") and weapons_taken.has(entry["role"]))


func reward_name(reward: String) -> String:
	return rewards["rewards"][reward]["name"] if rewards["rewards"].has(reward) else ""


## Hull the Repair route restores on a ship whose max hull is `max_hull`.
func repair_amount(max_hull: float) -> float:
	return max_hull * float(rewards["rewards"]["repair"]["hull_fraction"])


## Hull the Repair route actually restores: its amount, held to the hull missing (0 at full hull).
func repair_gain(hull: float, max_hull: float) -> float:
	return clampf(max_hull - hull, 0.0, repair_amount(max_hull))


## One draw of the Upgrade panel's offers, each {id, name, text}. The room flow draws it once when the
## Upgrade beacon lights, so the preview and the panel show the same three.
func draw_upgrade_offers() -> Array:
	var offers := []
	for id in draw_upgrades():
		var entry: Dictionary = upgrade(id)
		offers.append({"id": id, "name": entry["name"], "text": entry["text"]})
	return offers


## `upgrade_choices` different upgrade ids for the Upgrade panel, in random order.
func draw_upgrades() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(rewards["upgrades"].keys())
	_shuffle(ids)
	ids.resize(mini(int(rewards["upgrade_choices"]), ids.size()))
	return ids


## The upgrade entry for `id` from data/rewards.json (name, text, effects).
func upgrade(id: String) -> Dictionary:
	return rewards["upgrades"][id]


## Records an upgrade for the rest of the run and applies it to the live leader, so the hull it adds
## carries into the next room.
func take_upgrade(id: String, leader: Node3D) -> void:
	upgrades_taken.append(id)
	_apply_upgrade(id, leader)


## Gives the leader the New weapon route's role for the rest of the run. The active weapon stays.
func take_weapon(leader: Node3D) -> void:
	var role: String = rewards["rewards"]["weapon"]["role"]
	if not weapons_taken.has(role):
		weapons_taken.append(role)
	unlock(role)
	leader.get_node("Abilities").add_role(role)


## Applies every weapon and upgrade of the run to a leader freshly built for a new room, before its
## hull is carried in.
func apply_upgrades(leader: Node3D) -> void:
	_apply_fabricator(leader)
	var abilities: Node = leader.get_node("Abilities")
	for role in weapons_taken:
		abilities.add_role(role)
	for id in upgrades_taken:
		_apply_upgrade(id, leader)


func _apply_upgrade(id: String, leader: Node3D) -> void:
	for effect: Dictionary in upgrade(id)["effects"]:
		_apply_stat(leader, effect["stat"], float(effect["multiply"]))


func _apply_stat(leader: Node3D, stat: String, factor: float) -> void:
	var abilities: Node = leader.get_node("Abilities")
	match stat:
		"max_hull":
			var hull := Hull.of(leader)
			var gained: float = hull.max_hull * (factor - 1.0)
			hull.max_hull += gained
			hull.hull = minf(hull.hull + gained, hull.max_hull)
			hull.configure_stages(leader.settings["damage_stages"])
		"seconds_per_segment":
			abilities.bar.seconds_per_segment *= factor
		"missile_damage":
			for role: RefCounted in abilities.roles:
				for slot: String in RoleModule.SLOTS:
					var chosen: RefCounted = role.ability(slot)
					if chosen != null and chosen.effect == "missile":
						var params: Dictionary = chosen.params.duplicate()
						params["hit_damage"] = float(params["hit_damage"]) * factor
						params["splash_damage"] = float(params["splash_damage"]) * factor
						chosen.params = params
		"dash_cooldown":
			leader.settings["dash"]["cooldown"] = float(leader.settings["dash"]["cooldown"]) * factor
		_:
			push_error("Unknown upgrade stat: " + stat)


func _shuffle(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held = items[index]
		items[index] = items[other]
		items[other] = held


## Takes the exit beacon: keeps the leader's hull, fades out, opens the next room and fades in.
func enter_next_room(leader_hull: float) -> void:
	if _transitioning or is_final_room():
		return
	_transitioning = true
	carried_hull = leader_hull
	room_index += 1
	_next_room_pending = true
	await _switch_scene(MISSION_PATH, true)


## Fades out, opens the scene at `path` and fades back in. With `pause`, the game stands still for the
## fade and the new scene (which skipped its briefing while still paused) gets the pause lifted. Without
## it, the new scene runs its own pauses, such as the opening briefing.
func _switch_scene(path: String, pause: bool) -> void:
	var tree := get_tree()
	if pause:
		tree.paused = true
	await _fade_to(1.0)
	if path == MISSION_PATH:
		if _mission == null:
			_mission = load(MISSION_PATH)
		tree.change_scene_to_packed(_mission)
	else:
		tree.change_scene_to_file(path)
	await tree.scene_changed
	if pause:
		tree.paused = false
	_transitioning = false
	await _fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _tween != null:
		_tween.kill()
	_fade.visible = true
	_tween = create_tween()
	_tween.tween_method(_set_fade, _fade.color.a, alpha, float(data["fade_seconds"]))
	await _tween.finished


func _set_fade(alpha: float) -> void:
	_fade.color.a = alpha
	_fade.visible = alpha > 0.0
