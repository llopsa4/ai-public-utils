class_name Scenario
extends RefCounted
## The slice (PLAN P10, DESIGN §19): the Besòs-side front from 12 July to 14 August 1714. It sets the
## slice's own start stores, owns the decrees, and decides the end: the slice is **won** when the
## night attack of 13 August ends with Santa Clara still ours, and **lost** when Santa Clara falls
## in any assault or the city collapses (morale, food or men). Then the clock stops, `finished` is
## emitted once and the outcome is kept (and saved) until restart() or a load of an earlier save.
##
## outcome is {} while the slice is being played, otherwise {result: "won"|"lost", reason, date}.
## Reasons: "santa_clara_held", "santa_clara_lost", "collapse_morale", "collapse_food",
## "collapse_manpower", "calendar_end".

signal finished(outcome: Dictionary)

const DATA_PATH := "res://data/scenarios/slice.json"
const REASONS := ["santa_clara_held", "santa_clara_lost", "collapse_morale", "collapse_food",
	"collapse_manpower", "calendar_end"]

var cfg: Dictionary = {}
var campaign: Campaign
var decrees: Decrees
var outcome: Dictionary = {}


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Scenario: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func _init(the_campaign: Campaign, config: Dictionary = {}) -> void:
	campaign = the_campaign
	cfg = config if not config.is_empty() else load_cfg()
	var rc: Dictionary = campaign.resources.cfg
	var over: Dictionary = cfg.get("resources", {})
	for k in over.get("start", {}):
		rc.start[k] = over.start[k]
	if over.has("convoys"):
		rc.convoys = over.convoys
	decrees = Decrees.new(campaign.resources, cfg.get("decrees", []))
	campaign.resources.collapsed.connect(_on_collapsed)
	campaign.army.battle_ended.connect(_on_battle_ended)
	campaign.clock.calendar_ended.connect(_on_calendar_end)
	campaign.add_section("decrees", decrees.to_dict, decrees.from_dict)
	campaign.add_section("scenario", _to_dict, _from_dict)


## Starts the slice on its first day. The clock waits paused if the scenario says so.
func start() -> void:
	outcome = {}
	decrees.reset()
	campaign.start_new()
	if bool(cfg.get("start_paused", false)):
		campaign.clock.set_speed(0)


func restart() -> void:
	start()


func is_over() -> bool:
	return not outcome.is_empty()


## "" while playing, else "won" or "lost".
func result() -> String:
	return str(outcome.get("result", ""))


func enact(id: String) -> String:
	if is_over():
		return "game_over"
	return decrees.enact(id, campaign.clock.day)


func _finish(result_id: String, reason: String) -> void:
	if is_over():
		return
	outcome = {"result": result_id, "reason": reason, "date": campaign.clock.date()}
	campaign.clock.set_speed(0)
	finished.emit(outcome)


func _on_collapsed(reason: String) -> void:
	_finish("lost", "collapse_" + reason)


func _on_battle_ended(r: Dictionary) -> void:
	var key: String = cfg.outcome.key_sector
	if campaign.army.lost_sectors.has(key):
		_finish("lost", "santa_clara_lost")
	elif str(r.get("id", "")) == str(cfg.outcome.key_battle):
		_finish("won", "santa_clara_held")


func _on_calendar_end() -> void:
	var key: String = cfg.outcome.key_sector
	if campaign.army.lost_sectors.has(key):
		_finish("lost", "santa_clara_lost")
	else:
		_finish("won", "calendar_end")


## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := decrees.text_keys()
	for r in REASONS:
		keys.append("outcome." + r)
	keys.append_array(["outcome.won", "outcome.lost", "refusal.game_over"])
	return keys


func _to_dict() -> Dictionary:
	return {"outcome": outcome.duplicate()}


func _from_dict(d: Dictionary) -> bool:
	var o = d.get("outcome")
	if not (o is Dictionary):
		return false
	if not o.is_empty():
		if not (o.get("result") in ["won", "lost"]) or not (o.get("reason") in REASONS) or not (o.get("date") is String):
			return false
	outcome = o.duplicate()
	return true
