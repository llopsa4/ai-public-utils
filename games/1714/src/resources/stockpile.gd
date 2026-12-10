class_name Stockpile
extends RefCounted
## The five resources of DESIGN §9 and their daily rules: food, powder and shot, materials, manpower
## and morale. Numbers live in data/resources.json. Time moves only through advance_to(day), which
## the Campaign calls when a day starts, so a headless test replays it exactly.
##
## Each day: income, then a convoy if one is due, then everybody eats (fit men, the reserve of
## civilian men and the dependents). A day with too little food starves people; shortages and
## starvation move morale. Collapse (morale 0, too few men, or too many hungry days) is reported
## once through `collapsed`; the scenario decides what a collapse means.

signal daily_report(report: Dictionary)
signal shortage_changed(resource: String, level: String)
signal convoy_arrived(convoy: Dictionary)
signal convoy_lost(convoy: Dictionary)
signal collapsed(reason: String)

const DATA_PATH := "res://data/resources.json"
const RESOURCES := ["food", "powder", "materials", "manpower", "morale"]

var cfg: Dictionary = {}
var food: float = 0.0
var powder: float = 0.0
var materials: float = 0.0
var manpower: int = 0        ## fit soldiers and civilian labourers already serving
var reserve_men: int = 0     ## civilian men over 14 not yet mobilised
var dependents: int = 0      ## women, children, the old: they eat but do not serve
var morale: float = 0.0
var hungry_days: int = 0     ## consecutive days the city could not feed everyone
var route_cut: bool = false  ## true while the sea route is cut: convoys are lost
var begun: bool = false      ## true once begin() ran (day numbers before 1970 are negative, so no sentinel day)
var last_day: int = 0        ## the last day already processed (meaningful once begun)
var collapse: String = ""    ## "" or "morale" / "food" / "manpower" (sticky once set)
var rationed: bool = false   ## the rationing decree: smaller portions, a daily morale cost

var _levels: Dictionary = {}   ## resource -> last announced shortage level


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Stockpile: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func _init(config: Dictionary = {}) -> void:
	setup(config if not config.is_empty() else load_cfg())


## Loads the start values. Does not touch the day; call begin(day) for a new campaign.
func setup(config: Dictionary) -> void:
	cfg = config
	var s: Dictionary = cfg.start
	food = float(s.food)
	powder = float(s.powder)
	materials = float(s.materials)
	manpower = int(s.manpower)
	reserve_men = int(s.reserve_men)
	dependents = int(s.dependents)
	morale = float(s.morale)
	hungry_days = 0
	route_cut = false
	begun = false
	last_day = 0
	collapse = ""
	rationed = false
	_levels = {"food": food_level(), "powder": powder_level()}


## Starts a campaign on `day` (no consumption for the first day).
func begin(day: int) -> void:
	setup(cfg)
	begun = true
	last_day = day


# --- queries -------------------------------------------------------------------------------------

func amount(res: String) -> float:
	match res:
		"food": return food
		"powder": return powder
		"materials": return materials
		"manpower": return float(manpower)
		"morale": return morale
	return 0.0


func daily_food_need() -> float:
	var need := float(manpower + reserve_men) * float(cfg.food_per_man_day) \
		+ float(dependents) * float(cfg.food_per_dependent_day)
	return need * float(cfg.rationing.food_factor) if rationed else need


func food_days() -> float:
	var need := daily_food_need()
	return INF if need <= 0.0 else food / need


## "ok", "low", "critical" or "empty".
func food_level() -> String:
	if food <= 0.001:
		return "empty"
	var d := food_days()
	if d < float(cfg.food_critical_days):
		return "critical"
	if d < float(cfg.food_low_days):
		return "low"
	return "ok"


## "ok", "low" or "empty".
func powder_level() -> String:
	if powder <= 0.001:
		return "empty"
	return "low" if powder < float(cfg.powder_low) else "ok"


func can_afford(cost: Dictionary) -> bool:
	for r in cost:
		if not _spendable(r) or float(cost[r]) < 0.0 or amount(r) < float(cost[r]):
			return false
	return true


# --- changes -------------------------------------------------------------------------------------

## Pays a cost such as {"materials": 40, "powder": 5} all at once, or pays nothing and returns false.
## Only food, powder, materials and manpower can be spent; morale and negative costs are refused.
func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for r in cost:
		_add(r, -float(cost[r]))
	_refresh_levels()
	return true


## Adds a positive amount of a spendable resource (loot, convoys, a decree). False if refused.
func gain(res: String, qty: float) -> bool:
	if not _spendable(res) or qty < 0.0:
		return false
	_add(res, qty)
	_refresh_levels()
	return true


## Men lost in fighting. Returns the number actually removed.
func casualties(n: int) -> int:
	var lost := clampi(n, 0, manpower)
	manpower -= lost
	_check_collapse()
	return lost


## Calls up to `n` civilian men over 14 into service; costs morale (DESIGN §9). Returns how many served.
func mobilise(n: int) -> int:
	var moved := clampi(n, 0, reserve_men)
	if moved == 0:
		return 0
	reserve_men -= moved
	manpower += moved
	_shift_morale(float(cfg.morale.mobilise_per_100) * float(moved) / 100.0)
	return moved


## Applies a named morale event from the data ("sector_lost", "santa_clara_victory", ...), `times` times.
## Returns false for an unknown event.
func morale_event(id: String, times: int = 1) -> bool:
	if not cfg.events.has(id) or times < 0:
		return false
	_shift_morale(float(cfg.events[id]) * float(times))
	return true


func set_route_cut(cut: bool) -> void:
	route_cut = cut


## Turns the rationing decree on or off (smaller portions, a daily morale cost while it lasts).
func set_rationed(on: bool) -> void:
	rationed = on
	_refresh_levels()


# --- the day -------------------------------------------------------------------------------------

## Processes every day after `last_day` up to and including `day`. Before begin() it does nothing.
func advance_to(day: int) -> void:
	if not begun:
		return
	while last_day < day:
		last_day += 1
		_process_day(last_day)


func _process_day(day: int) -> void:
	for r in cfg.daily_income:
		_add(r, float(cfg.daily_income[r]))
	for c in cfg.convoys:
		if GameDate.parse(c.date) == day:
			_convoy(c)

	var need := daily_food_need()
	var eaten := minf(food, need)
	food -= eaten
	var starving := need - eaten > 0.001
	if starving:
		hungry_days += 1
		var st: Dictionary = cfg.starvation
		manpower -= int(float(manpower) * float(st.manpower_frac))
		reserve_men -= int(float(reserve_men) * float(st.reserve_frac))
		dependents -= int(float(dependents) * float(st.dependents_frac))
	else:
		hungry_days = 0

	var m: Dictionary = cfg.morale
	var delta := 0.0
	match food_level():
		"low": delta += float(m.food_low)
		"critical": delta += float(m.food_critical)
		"empty": delta += float(m.food_empty)
	match powder_level():
		"low": delta += float(m.powder_low)
		"empty": delta += float(m.powder_empty)
	if delta == 0.0:
		delta = float(m.calm_recovery)
	if rationed:
		delta += float(cfg.rationing.morale_per_day)
	_shift_morale(delta)

	_refresh_levels()
	_check_collapse()
	daily_report.emit({
		"day": day,
		"date": GameDate.format(day),
		"food": food,
		"manpower": manpower,
		"morale": morale,
		"starving": starving,
	})


func _convoy(c: Dictionary) -> void:
	if route_cut:
		convoy_lost.emit(c)
		return
	for r in ["food", "powder", "materials"]:
		_add(r, float(c.get(r, 0)))
	_shift_morale(float(cfg.events.convoy_arrived))
	convoy_arrived.emit(c)


func _add(res: String, qty: float) -> void:
	match res:
		"food": food = maxf(0.0, food + qty)
		"powder": powder = maxf(0.0, powder + qty)
		"materials": materials = maxf(0.0, materials + qty)
		"manpower": manpower = maxi(0, manpower + int(qty))


func _spendable(res: String) -> bool:
	return res in ["food", "powder", "materials", "manpower"]


func _shift_morale(delta: float) -> void:
	morale = clampf(morale + delta, float(cfg.morale.min), float(cfg.morale.max))
	_check_collapse()


func _refresh_levels() -> void:
	var now := {"food": food_level(), "powder": powder_level()}
	for r in now:
		if _levels.get(r) != now[r]:
			_levels[r] = now[r]
			shortage_changed.emit(r, now[r])


func _check_collapse() -> void:
	if collapse != "":
		return
	if morale <= float(cfg.morale.min):
		collapse = "morale"
	elif manpower < int(cfg.collapse.min_manpower):
		collapse = "manpower"
	elif hungry_days >= int(cfg.collapse.hungry_days):
		collapse = "food"
	if collapse != "":
		collapsed.emit(collapse)


## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for r in RESOURCES:
		keys.append("resource.%s.name" % r)
		keys.append("resource.%s.unit" % r)
	for lv in ["low", "critical", "empty"]:
		keys.append("shortage.food." + lv)
	for lv in ["low", "empty"]:
		keys.append("shortage.powder." + lv)
	for e in cfg.events:
		keys.append("event." + e)
	keys.append_array(["event.mobilisation", "convoy.arrived", "convoy.lost", "report.day"])
	for c in ["morale", "food", "manpower"]:
		keys.append("collapse." + c)
	return keys


# --- saving --------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"food": food, "powder": powder, "materials": materials,
		"manpower": manpower, "reserve_men": reserve_men, "dependents": dependents,
		"morale": morale, "hungry_days": hungry_days, "route_cut": route_cut,
		"begun": begun, "last_day": last_day, "collapse": collapse, "rationed": rationed,
	}


## Restores a state from to_dict(). Emits no signals. Returns false and changes nothing if unusable.
func from_dict(d: Dictionary) -> bool:
	for k in ["food", "powder", "materials", "manpower", "reserve_men", "dependents", "morale", "hungry_days", "last_day"]:
		if not d.has(k) or not (d[k] is float or d[k] is int):
			return false
	if not (d.get("begun") is bool) or not (d.get("route_cut") is bool) or not (d.get("collapse") is String):
		return false
	if d.has("rationed") and not (d.rationed is bool):
		return false
	for k in ["food", "powder", "materials", "manpower", "reserve_men", "dependents", "hungry_days"]:
		if float(d[k]) < 0.0:
			return false
	if float(d.morale) < float(cfg.morale.min) or float(d.morale) > float(cfg.morale.max):
		return false
	food = float(d.food)
	powder = float(d.powder)
	materials = float(d.materials)
	manpower = int(d.manpower)
	reserve_men = int(d.reserve_men)
	dependents = int(d.dependents)
	morale = float(d.morale)
	hungry_days = int(d.hungry_days)
	route_cut = d.route_cut
	begun = d.begun
	last_day = int(d.last_day)
	collapse = d.collapse
	rationed = bool(d.get("rationed", false))
	_levels = {"food": food_level(), "powder": powder_level()}
	return true
