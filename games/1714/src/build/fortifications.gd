class_name Fortifications
extends RefCounted
## The works of the front and the inner defenses the player adds (DESIGN §9, §11): placement on a
## 5 m grid behind the wall, damage, repair and upgrade levels. Numbers live in data/structures.json.
##
## Everything is an "item" with a type, a level, hit points and at most one job (build, repair or
## upgrade). The four historical works (bastions and curtain) exist from the start and cannot be
## built or removed; at 0 hit points they are *breached* and can still be repaired. A placed inner
## defense at 0 hit points is destroyed and removed. Jobs cost materials up front and commit
## labour (fit men from the Stockpile) while they run; labour is returned, never spent. Time moves
## only through advance_to(day), which the Campaign calls when a day starts, so a test replays it.

signal job_done(id: String, kind: String)
signal breached(id: String)
signal destroyed(id: String)

const DATA_PATH := "res://data/structures.json"
## Every refusal code the player can meet; the text files carry "refusal.<code>".
const REASONS := [
	"unknown", "unknown_type", "not_buildable", "not_demolishable", "outside_zone", "blocked_landmark",
	"occupied", "no_materials", "no_labour", "busy", "intact", "max_level", "breached", "unfinished",
]

var cfg: Dictionary = {}
var stock: Stockpile
var items: Dictionary = {}     ## id -> {type, level, hp, cell (Array of 2 ints or null), rot, job (Dictionary or null)}
var next_id: int = 1
var begun: bool = false
var last_day: int = 0
## Men counted elsewhere (the Army's squads); returns an int. Not saved: the Army sets it.
var others_committed: Callable = Callable()

var _blockers: Array[Rect2] = []   ## landmark footprints in (x, z)


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Fortifications: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func _init(stockpile: Stockpile, config: Dictionary = {}, front: Dictionary = {}) -> void:
	stock = stockpile
	cfg = config if not config.is_empty() else load_cfg()
	var fd := front if not front.is_empty() else FrontMap.load_data()
	for lm in fd.get("landmarks", []):
		var c := Vector2(lm.pos[0], lm.pos[1])
		var half := Vector2(lm.size[0], lm.size[2]) * 0.5
		_blockers.append(Rect2(c - half, half * 2.0))
	_reset()


func _reset() -> void:
	items = {}
	next_id = 1
	begun = false
	last_day = 0
	for w in cfg.works:
		var t: String = w.type
		items[w.id] = {"type": t, "level": 1, "hp": floorf(float(_level(t, 1).max_hp) * float(w.start_hp_frac)), "cell": null, "rot": 0, "job": null}


## Starts a campaign on `day`.
func begin(day: int) -> void:
	_reset()
	begun = true
	last_day = day


# --- definitions and queries ---------------------------------------------------------------------

func type_def(type: String) -> Dictionary:
	return cfg.types.get(type, {})


func _level(type: String, level: int) -> Dictionary:
	return cfg.types[type].levels[level - 1]


func has_item(id: String) -> bool:
	return items.has(id)


func max_hp(id: String) -> float:
	var it: Dictionary = items[id]
	return float(_level(it.type, it.level).max_hp)


func hp(id: String) -> float:
	return float(items[id].hp)


func hp_frac(id: String) -> float:
	return hp(id) / max_hp(id)


func is_breached(id: String) -> bool:
	return items.has(id) and type_def(items[id].type).kind == "work" and float(items[id].hp) <= 0.0


## True once the item is built (the four works always are) and standing.
func is_active(id: String) -> bool:
	if not items.has(id):
		return false
	var job = items[id].job
	return not (job != null and job.kind == "build") and float(items[id].hp) > 0.0


func job_of(id: String) -> Dictionary:
	var job = items[id].job
	return {} if job == null else job


## Flags granted by the item's current and lower levels (e.g. "countermine").
func flags(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var it: Dictionary = items[id]
	for l in range(1, int(it.level) + 1):
		for f in _level(it.type, l).get("flags", []):
			out.append(f)
	return out


## Ids of finished, standing items of a type ("" for all types), in creation order.
func active_ids(type: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	for id in items:
		if (type == "" or items[id].type == type) and is_active(id):
			out.append(id)
	return out


func reserved_labour() -> int:
	var n := 0
	for id in items:
		var job = items[id].job
		if job != null:
			n += int(job.labour)
	return n


## Fit men not in a squad and not committed to a job (the labour gangs at rest). Can be negative
## if casualties took men already assigned.
func free_labour() -> int:
	var others: int = others_committed.call() if others_committed.is_valid() else 0
	return stock.manpower - others - reserved_labour()


# --- grid ----------------------------------------------------------------------------------------

func cell_size() -> float:
	return float(cfg.grid.cell)


func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / cell_size()), floori(pos.y / cell_size()))


## The ground rectangle (x, z) a cell covers.
func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(Vector2(cell) * cell_size(), Vector2(cell_size(), cell_size()))


## The cells a piece covers when its first cell is `cell`; rot 1 swaps width and depth.
func cells_of(type: String, cell: Vector2i, rot: int = 0) -> Array[Vector2i]:
	var size: Array = type_def(type).get("size", [1, 1])
	var w: int = int(size[1]) if rot == 1 else int(size[0])
	var h: int = int(size[0]) if rot == 1 else int(size[1])
	var out: Array[Vector2i] = []
	for i in w:
		for j in h:
			out.append(cell + Vector2i(i, j))
	return out


func _occupied(cell: Vector2i) -> bool:
	for id in items:
		var it: Dictionary = items[id]
		if it.cell != null:
			for c in cells_of(it.type, Vector2i(it.cell[0], it.cell[1]), int(it.rot)):
				if c == cell:
					return true
	return false


# --- the player's actions: each returns "" on success or a refusal code from REASONS -------------

## Why a piece cannot be placed here ("" if it can).
func can_place(type: String, cell: Vector2i, rot: int = 0) -> String:
	if not cfg.types.has(type):
		return "unknown_type"
	if type_def(type).kind != "inner":
		return "not_buildable"
	var zx: Array = cfg.grid.zone_x
	var zz: Array = cfg.grid.zone_z
	for c in cells_of(type, cell, rot):
		var r := cell_rect(c)
		if r.position.x < float(zx[0]) or r.end.x > float(zx[1]) or r.position.y < float(zz[0]) or r.end.y > float(zz[1]):
			return "outside_zone"
	for c in cells_of(type, cell, rot):
		var r := cell_rect(c)
		for b in _blockers:
			if r.intersects(b):
				return "blocked_landmark"
		if _occupied(c):
			return "occupied"
	return _afford(_level(type, 1))


## Places an inner defense and starts building it. Returns the new id, or "" if refused (ask
## can_place for the reason).
func place(type: String, cell: Vector2i, rot: int = 0) -> String:
	if not begun or can_place(type, cell, rot) != "":
		return ""
	var lv := _level(type, 1)
	stock.spend(lv.cost)
	var id := "s%d" % next_id
	next_id += 1
	items[id] = {"type": type, "level": 1, "hp": float(lv.max_hp), "cell": [cell.x, cell.y], "rot": rot,
		"job": _job("build", int(lv.days), int(lv.labour), 0)}
	return id


## Starts a repair of up to `amount` hit points (default all that is missing).
func repair(id: String, amount: float = -1.0) -> String:
	var why := _check_job(id)
	if why != "":
		return why
	var it: Dictionary = items[id]
	var missing := max_hp(id) - float(it.hp)
	if missing <= 0.0:
		return "intact"
	var rep: Dictionary = type_def(it.type).repair
	var hp_to_fix := missing if amount <= 0.0 else minf(amount, missing)
	var cost := {"materials": ceilf(hp_to_fix * float(rep.cost_per_hp))}
	var days := maxi(1, ceili(hp_to_fix / float(rep.hp_per_day)))
	why = _afford({"cost": cost, "labour": int(rep.labour)})
	if why != "":
		return why
	stock.spend(cost)
	it.job = _job("repair", days, int(rep.labour), hp_to_fix)
	return ""


## Starts the next level of a work or inner defense.
func upgrade(id: String) -> String:
	var why := _check_job(id)
	if why != "":
		return why
	var it: Dictionary = items[id]
	if float(it.hp) <= 0.0:
		return "breached"
	var levels: Array = type_def(it.type).levels
	if int(it.level) >= levels.size():
		return "max_level"
	var lv: Dictionary = levels[int(it.level)]
	why = _afford(lv)
	if why != "":
		return why
	stock.spend(lv.cost)
	it.job = _job("upgrade", int(lv.days), int(lv.labour), 0)
	return ""


## Takes down a placed inner defense (not a work) and returns part of its materials once built.
func demolish(id: String) -> String:
	if not items.has(id):
		return "unknown"
	var it: Dictionary = items[id]
	if type_def(it.type).kind != "inner":
		return "not_demolishable"
	var finished := is_active(id)
	if finished:
		var spent := 0.0
		for l in range(1, int(it.level) + 1):
			spent += float(_level(it.type, l).cost.materials)
		stock.gain("materials", floorf(spent * float(cfg.demolish_refund)))
	items.erase(id)
	return ""


# --- damage (called by the siege and combat units) -----------------------------------------------

## Applies damage to an item. Returns the hit points actually lost. A work reaching 0 is breached;
## an inner defense reaching 0 is destroyed and removed (its job and labour with it).
func damage(id: String, amount: float) -> float:
	if not items.has(id) or amount <= 0.0:
		return 0.0
	var it: Dictionary = items[id]
	var before := float(it.hp)
	var lost := minf(amount, before)
	it.hp = before - lost
	if before > 0.0 and float(it.hp) <= 0.0:
		if type_def(it.type).kind == "work":
			breached.emit(id)
		else:
			items.erase(id)
			destroyed.emit(id)
	return lost


# --- the day -------------------------------------------------------------------------------------

## Processes every day after `last_day` up to and including `day`. Before begin() it does nothing.
func advance_to(day: int) -> void:
	if not begun:
		return
	while last_day < day:
		last_day += 1
		_process_day()


func _process_day() -> void:
	for id in items.keys():
		var it: Dictionary = items[id]
		var job = it.job
		if job == null:
			continue
		job.days_left = int(job.days_left) - 1
		if int(job.days_left) > 0:
			continue
		match job.kind:
			"repair":
				it.hp = minf(max_hp(id), float(it.hp) + float(job.hp))
			"upgrade":
				var old_max := max_hp(id)
				it.level = int(it.level) + 1
				it.hp = float(it.hp) + max_hp(id) - old_max
		it.job = null
		job_done.emit(id, job.kind)


# --- helpers -------------------------------------------------------------------------------------

func _job(kind: String, days: int, labour: int, hp_amount: float) -> Dictionary:
	return {"kind": kind, "days_left": days, "labour": labour, "hp": hp_amount}


func _check_job(id: String) -> String:
	if not begun or not items.has(id):
		return "unknown"
	if items[id].job != null:
		return "unfinished" if items[id].job.kind == "build" else "busy"
	return ""


## "" if `lv` ({cost, labour}) can be paid and staffed now.
func _afford(lv: Dictionary) -> String:
	if not stock.can_afford(lv.cost):
		return "no_materials"
	if free_labour() < int(lv.labour):
		return "no_labour"
	return ""


## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for t in cfg.types:
		keys.append("structure.%s.name" % t)
		for l in range(1, cfg.types[t].levels.size() + 1):
			keys.append("structure.%s.level.%d" % [t, l])
	for w in cfg.works:
		keys.append("work.%s.name" % w.id)
	for j in ["build", "repair", "upgrade"]:
		keys.append("job.%s" % j)
	for r in REASONS:
		keys.append("refusal.%s" % r)
	keys.append_array(["fort.breached", "fort.destroyed", "fort.job_done"])
	return keys


# --- saving --------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"items": items.duplicate(true), "next_id": next_id, "begun": begun, "last_day": last_day}


## Restores a state from to_dict(). Emits no signals. Returns false and changes nothing if unusable.
func from_dict(d: Dictionary) -> bool:
	if not (d.get("items") is Dictionary) or not (d.get("begun") is bool):
		return false
	for k in ["next_id", "last_day"]:
		if not (d.get(k) is float or d.get(k) is int):
			return false
	var clean := {}
	for id in d.items:
		var raw = d.items[id]
		if not (id is String) or not (raw is Dictionary) or not (raw.get("type") is String) or not cfg.types.has(raw.type):
			return false
		var levels: Array = cfg.types[raw.type].levels
		for k in ["level", "hp", "rot"]:
			if not (raw.get(k) is float or raw.get(k) is int):
				return false
		var lvl := int(raw.level)
		if lvl < 1 or lvl > levels.size() or float(raw.hp) < 0.0 or float(raw.hp) > float(levels[lvl - 1].max_hp):
			return false
		var cell = raw.get("cell")
		if cell != null and not (cell is Array and cell.size() == 2):
			return false
		if (cfg.types[raw.type].kind == "inner") != (cell != null):
			return false
		var job = raw.get("job")
		if job != null:
			if not (job is Dictionary) or not (job.get("kind") in ["build", "repair", "upgrade"]):
				return false
			for k in ["days_left", "labour", "hp"]:
				if not (job.get(k) is float or job.get(k) is int) or float(job[k]) < 0.0:
					return false
			job = _job(job.kind, int(job.days_left), int(job.labour), float(job.hp))
		clean[id] = {"type": raw.type, "level": lvl, "hp": float(raw.hp),
			"cell": null if cell == null else [int(cell[0]), int(cell[1])], "rot": int(raw.rot), "job": job}
	items = clean
	next_id = int(d.next_id)
	begun = d.begun
	last_day = int(d.last_day)
	return true
