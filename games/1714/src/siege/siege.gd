class_name Siege
extends RefCounted
## The besiegers' AI (DESIGN §10): Berwick's plan on the Besòs side as a fixed spine, with room to
## adapt inside it. Numbers live in data/siege.json.
##
## The plan: sappers dig the three parallels in order; batteries open in each finished parallel
## and batter the works; after the third parallel a mine is driven under a work and charged; the
## assaults come on their calendar beats, and a charged mine blows as an assault starts.
##
## How it adapts: each battery fires at the weakest standing work it can reach, widening the
## nearest breach; sappers work faster (catch_up) when a parallel would miss its planned day;
## a mine avoids works with countermine galleries and, when one finds it, is lost and dug again
## elsewhere; an assault puts more men on breached and battered works and goes in weaker if the
## third parallel is not ready and nothing is breached.
##
## The defenders act on it through wreck() (a sortie damages a parallel: repairs come first, so
## the works lose days, and its batteries fall silent until it is mended) and through the works'
## upgrades (countermine). Time moves only through advance_to(day), called when a day starts, and
## launch_due(day), called when the day's beats are reached, so a test can replay it exactly.

signal parallel_completed(id: String)
signal battery_opened(id: String)
signal bombarded(target: String, hp_lost: float)
signal mine_charged(target: String)
signal mine_lost(target: String)
signal mine_blown(target: String, hp_lost: float)
signal assault_launched(assault: Dictionary)

const DATA_PATH := "res://data/siege.json"
## "Not yet" for a day number: 1714 days are negative (days since 1970), so -1 is a real day.
const NEVER := -1000000000

var cfg: Dictionary = {}
var forts: Fortifications
var stock: Stockpile
var begun: bool = false
var last_day: int = 0
## id -> {progress (work done), debt (repair work owed), done_day (NEVER until complete)}
var parallels: Dictionary = {}
## id -> {open_day (NEVER until open)}
var batteries: Dictionary = {}
## The mine being dug or charged: {} or {target, days, charged}
var mine: Dictionary = {}
var launched: Array = []        ## assault beat ids already launched

var _plan_days: Dictionary = {}    ## parallel id -> planned completion day
var _beat_days: Dictionary = {}    ## assault beat id -> day number


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Siege: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func _init(fortifications: Fortifications, stockpile: Stockpile, config: Dictionary = {}, calendar: Dictionary = {}) -> void:
	forts = fortifications
	stock = stockpile
	cfg = config if not config.is_empty() else load_cfg()
	var cal := calendar if not calendar.is_empty() else GameClock.load_cfg()
	for p in cfg.parallels:
		_plan_days[p.id] = GameDate.parse(p.plan)
	for b in cal.get("beats", []):
		_beat_days[b.id] = GameDate.parse(b.date)
	_reset()


func _reset() -> void:
	begun = false
	last_day = 0
	parallels = {}
	for p in cfg.parallels:
		parallels[p.id] = {"progress": 0.0, "debt": 0.0, "done_day": NEVER}
	batteries = {}
	for b in cfg.batteries:
		batteries[b.id] = {"open_day": NEVER}
	mine = {}
	launched = []


## Starts the siege on `day` (the first parallel is opened that night and finished next day).
func begin(day: int) -> void:
	_reset()
	begun = true
	last_day = day


# --- queries -------------------------------------------------------------------------------------

func _pdef(id: String) -> Dictionary:
	for p in cfg.parallels:
		if p.id == id:
			return p
	return {}


func _bdef(id: String) -> Dictionary:
	for b in cfg.batteries:
		if b.id == id:
			return b
	return {}


func is_complete(parallel: String) -> bool:
	return int(parallels[parallel].done_day) != NEVER


## 0..1: how far a parallel is dug.
func progress(parallel: String) -> float:
	return clampf(float(parallels[parallel].progress) / float(_pdef(parallel).work), 0.0, 1.0)


## The parallel the sappers are digging now, or "" once all are complete.
func digging() -> String:
	for p in cfg.parallels:
		if not is_complete(p.id):
			return p.id
	return ""


func is_open(battery: String) -> bool:
	return int(batteries[battery].open_day) != NEVER


## A battery fires when it is open and its parallel is not wrecked.
func is_firing(battery: String) -> bool:
	return is_open(battery) and float(parallels[_bdef(battery).parallel].debt) <= 0.0


## The day number an assault beat falls on, or NEVER.
func assault_day(beat: String) -> int:
	return int(_beat_days.get(beat, NEVER))


## The work a battery would fire at now: the standing work with the lowest share of hit points
## (widening the nearest breach); if all its targets are breached, the one being rebuilt highest.
func pick_target(battery: String) -> String:
	var best := ""
	var best_frac := INF
	for t in _bdef(battery).targets:
		if not forts.has_item(t) or forts.is_breached(t):
			continue
		if forts.hp_frac(t) < best_frac:
			best_frac = forts.hp_frac(t)
			best = t
	if best != "":
		return best
	var best_hp := -1.0
	for t in _bdef(battery).targets:
		if forts.has_item(t) and forts.hp(t) > best_hp:
			best_hp = forts.hp(t)
			best = t
	return best


# --- the defenders' actions ----------------------------------------------------------------------

## A sortie wrecks `days` of sapper work in a parallel. A parallel being dug loses progress; a
## finished one owes repairs (its batteries stay silent until they are done). Returns the days of
## work actually undone (0 for a parallel not yet started).
func wreck(parallel: String, days: float) -> float:
	if not begun or not parallels.has(parallel) or days <= 0.0:
		return 0.0
	var st: Dictionary = parallels[parallel]
	if is_complete(parallel):
		var cap := float(_pdef(parallel).work)
		var add := minf(days, cap - float(st.debt))
		st.debt = float(st.debt) + add
		return add
	var lost := minf(days, float(st.progress))
	st.progress = float(st.progress) - lost
	return lost


# --- the day -------------------------------------------------------------------------------------

## Processes every day after `last_day` up to and including `day`: sapping, batteries, the mine.
func advance_to(day: int) -> void:
	if not begun:
		return
	while last_day < day:
		last_day += 1
		_process_day(last_day)


func _process_day(day: int) -> void:
	_sap(day)
	_open_batteries(day)
	_fire()
	_dig_mine()


func _sap(day: int) -> void:
	var rate := float(cfg.sappers.work_per_day)
	var budget := rate
	var current := digging()
	if current != "":
		var remaining := float(_pdef(current).work) - float(parallels[current].progress)
		var days_left := int(_plan_days[current]) - day + 1
		if remaining > float(days_left) * rate:
			budget *= float(cfg.sappers.catch_up)
	# Repairs to wrecked parallels come first.
	for p in cfg.parallels:
		var st: Dictionary = parallels[p.id]
		if float(st.debt) > 0.0 and budget > 0.0:
			var fix := minf(budget, float(st.debt))
			st.debt = float(st.debt) - fix
			budget -= fix
	if current == "" or budget <= 0.0:
		return
	var cur: Dictionary = parallels[current]
	cur.progress = minf(float(_pdef(current).work), float(cur.progress) + budget)
	if float(cur.progress) >= float(_pdef(current).work):
		cur.done_day = day
		parallel_completed.emit(current)


func _open_batteries(day: int) -> void:
	for b in cfg.batteries:
		if is_open(b.id) or not is_complete(b.parallel):
			continue
		if day - int(parallels[b.parallel].done_day) >= int(b.build_days):
			batteries[b.id].open_day = day
			battery_opened.emit(b.id)


func _fire() -> void:
	var fired := false
	for b in cfg.batteries:
		if not is_firing(b.id):
			continue
		var target := pick_target(b.id)
		if target == "":
			continue
		fired = true
		var dmg := float(b.guns) * float(cfg.damage_per_gun[b.kind]) * float(_pdef(b.parallel).fire_factor)
		var lost := _hit(target, dmg)
		if lost > 0.0:
			bombarded.emit(target, lost)
	if fired:
		stock.morale_event("bombardment_day")


## Damages a work and charges the city's morale if it breaks open.
func _hit(target: String, amount: float) -> float:
	var was_breached := forts.is_breached(target)
	var lost := forts.damage(target, amount)
	if not was_breached and forts.is_breached(target):
		stock.morale_event("breach_opened")
	return lost


func _dig_mine() -> void:
	if not is_complete(cfg.mines.after):
		return
	if mine.is_empty():
		mine = {"target": _mine_target(), "days": 0, "charged": false}
	if bool(mine.charged):
		return
	mine.days = int(mine.days) + 1
	var target: String = mine.target
	if forts.flags(target).has("countermine") and int(mine.days) >= int(cfg.mines.detect_days):
		mine = {}
		mine_lost.emit(target)
		return
	if int(mine.days) >= int(cfg.mines.days):
		mine.charged = true
		mine_charged.emit(target)


## The first mine target without countermine galleries; the first in the plan if all have them.
func _mine_target() -> String:
	var targets: Array = cfg.mines.targets
	for t in targets:
		if not forts.flags(t).has("countermine"):
			return t
	return targets[0]


# --- assaults ------------------------------------------------------------------------------------

## Launches every assault whose beat falls on or before `day` and has not gone in yet. The Campaign
## calls it when the day's beats are reached (after the autosave before the beat) and after a load.
func launch_due(day: int) -> Array:
	var out: Array = []
	if not begun:
		return out
	for a in cfg.assaults:
		var d := assault_day(a.beat)
		if d == NEVER or d > day or launched.has(a.beat):
			continue
		launched.append(a.beat)
		var assault := _assault(a, d)
		out.append(assault)
		assault_launched.emit(assault)
	return out


func _assault(a: Dictionary, day: int) -> Dictionary:
	var blown: Array = []
	if not mine.is_empty() and bool(mine.charged):
		var target: String = mine.target
		var lost := _hit(target, float(cfg.mines.damage))
		blown.append(target)
		mine = {}
		mine_blown.emit(target, lost)
	var rules: Dictionary = cfg.assault_rules
	var any_breach := false
	var weights: Array = []
	var total_w := 0
	for t in a.targets:
		var w := int(rules.weight_standing)
		if forts.is_breached(t):
			w = int(rules.weight_breached)
			any_breach = true
		elif forts.hp_frac(t) < float(rules.battered_below):
			w = int(rules.weight_battered)
		weights.append(w)
		total_w += w
	var ready := any_breach or is_complete(cfg.parallels[-1].id)
	var men := int(a.men)
	if not ready:
		men = int(floor(float(men) * float(rules.unready_frac)))
	var columns: Array = []
	var given := 0
	for i in a.targets.size():
		var n := men * int(weights[i]) / total_w
		if i == a.targets.size() - 1:
			n = men - given   # rounding goes to the last column
		given += n
		columns.append({"target": a.targets[i], "men": n, "breached": forts.is_breached(a.targets[i])})
	return {
		"id": a.beat,
		"date": GameDate.format(day),
		"night": bool(a.night),
		"men": men,
		"reserve": int(a.get("reserve", 0)),
		"ready": ready,
		"mines": blown,
		"columns": columns,
	}


## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for p in cfg.parallels:
		keys.append("siege.parallel.%s" % p.id)
	for b in cfg.batteries:
		keys.append("siege.battery.%s" % b.id)
	for a in cfg.assaults:
		keys.append("siege.assault.%s" % a.beat)
	keys.append_array(["siege.event.parallel_completed", "siege.event.battery_opened",
		"siege.event.mine_charged", "siege.event.mine_lost", "siege.event.mine_blown"])
	return keys


# --- saving --------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"begun": begun, "last_day": last_day, "parallels": parallels.duplicate(true),
		"batteries": batteries.duplicate(true), "mine": mine.duplicate(true), "launched": launched.duplicate()}


## Restores a state from to_dict(). Emits no signals. Returns false and changes nothing if unusable.
func from_dict(d: Dictionary) -> bool:
	if not (d.get("begun") is bool) or not (d.get("last_day") is float or d.get("last_day") is int):
		return false
	if not (d.get("parallels") is Dictionary and d.get("batteries") is Dictionary and d.get("mine") is Dictionary and d.get("launched") is Array):
		return false
	var ps := {}
	for p in cfg.parallels:
		var raw = d.parallels.get(p.id)
		if not (raw is Dictionary):
			return false
		for k in ["progress", "debt", "done_day"]:
			if not (raw.get(k) is float or raw.get(k) is int):
				return false
		if float(raw.progress) < 0.0 or float(raw.progress) > float(p.work) or float(raw.debt) < 0.0:
			return false
		ps[p.id] = {"progress": float(raw.progress), "debt": float(raw.debt), "done_day": int(raw.done_day)}
	var bs := {}
	for b in cfg.batteries:
		var raw = d.batteries.get(b.id)
		if not (raw is Dictionary) or not (raw.get("open_day") is float or raw.get("open_day") is int):
			return false
		bs[b.id] = {"open_day": int(raw.open_day)}
	var m := {}
	if not d.mine.is_empty():
		var raw: Dictionary = d.mine
		if not (raw.get("target") is String) or not forts.has_item(raw.target) or not (raw.get("charged") is bool):
			return false
		if not (raw.get("days") is float or raw.get("days") is int):
			return false
		m = {"target": raw.target, "days": int(raw.days), "charged": raw.charged}
	var l: Array = []
	for id in d.launched:
		if not (id is String):
			return false
		l.append(id)
	begun = d.begun
	last_day = int(d.last_day)
	parallels = ps
	batteries = bs
	mine = m
	launched = l
	return true
