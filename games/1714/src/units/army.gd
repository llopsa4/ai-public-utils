class_name Army
extends RefCounted
## The defenders (DESIGN §13): squads of Coronela, regulars, artillery crews and cavalry, their
## orders, the sorties against the trenches and the assaults they fight. Numbers live in
## data/units.json. Fit men who are not in a squad are the labour gangs: Fortifications draws its
## workers from them (soldiers() is subtracted from its free labour).
##
## Orders (each returns "" or a refusal code from REASONS, as Fortifications does):
## - post(squad, sector): to one of the four works or "reserve". Instant outside an assault; during
##   one the squad takes a few rounds to arrive. Sent to a sector the enemy holds, it counterattacks.
## - sortie(squads, parallel): a night raid on a parallel. It goes out that night and is resolved
##   when the next day starts: days of digging wrecked (Siege.wreck), men lost, a report.
## - raise_squad(type): forms a new company from the labour gangs.
##
## Between assaults the squads posted on a bombarded work lose a trickle of men and cohesion;
## squads in reserve recover. Time moves only through advance_to(day) (days) and
## advance_battle_to(minute) (an assault's rounds), so a test replays it exactly.

signal squad_routed(id: String)
signal squad_destroyed(id: String)
signal sortie_returned(report: Dictionary)
signal battle_started(id: String)
signal sector_taken(target: String)
signal sector_retaken(target: String)
signal column_broken(target: String)
signal battle_ended(result: Dictionary)

const DATA_PATH := "res://data/units.json"
const RESERVE := "reserve"
const REASONS := [
	"unknown_squad", "unknown_sector", "sector_lost", "on_sortie", "routed", "in_battle",
	"cannot_sortie", "no_target", "shaken", "no_squads", "unknown_unit_type", "cannot_raise",
	"no_men",
]

var cfg: Dictionary = {}
var forts: Fortifications
var siege: Siege
var stock: Stockpile
## id -> {type, men (float), cohesion, post (sector or "reserve"), arrive (round it reaches its
## post during an assault, 0 if there), routed (bool), sortie ("" or the target parallel)}
var squads: Dictionary = {}
var next_id: int = 1
var begun: bool = false
var last_day: int = 0
var lost_sectors: Array = []
var battle: Battle = null
var reports: Array = []        ## sortie reports of the last day processed
var _carry: float = 0.0        ## fractional casualties not yet taken from the Stockpile


static func load_cfg() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Army: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func _init(fortifications: Fortifications, the_siege: Siege, stockpile: Stockpile, config: Dictionary = {}) -> void:
	forts = fortifications
	siege = the_siege
	stock = stockpile
	cfg = config if not config.is_empty() else load_cfg()
	forts.others_committed = soldiers
	siege.bombarded.connect(_on_bombarded)
	siege.assault_launched.connect(start_battle)
	_reset()


func _reset() -> void:
	squads = {}
	next_id = 1
	begun = false
	last_day = 0
	lost_sectors = []
	battle = null
	reports = []
	_carry = 0.0
	for s in cfg.squads:
		squads[s.id] = _squad(s.type, float(s.men), float(cfg.cohesion.max), s.post)


func _squad(type: String, men: float, cohesion: float, post: String) -> Dictionary:
	return {"type": type, "men": men, "cohesion": cohesion, "post": post, "arrive": 0, "routed": false, "sortie": ""}


## Starts a campaign on `day`.
func begin(day: int) -> void:
	_reset()
	begun = true
	last_day = day


# --- queries -------------------------------------------------------------------------------------

## Squad ids in a fixed order (saves sort keys, so dictionary order is not kept by a load).
func ids() -> Array:
	var keys := squads.keys()
	keys.sort()
	return keys


func sectors() -> Array:
	return cfg.sector_x.keys()


## Men in squads (the rest of the Stockpile's manpower are labour gangs).
func soldiers() -> int:
	var n := 0.0
	for id in ids():
		n += float(squads[id].men)
	return int(ceil(n))


func men_of(ids: PackedStringArray) -> float:
	var n := 0.0
	for id in ids:
		n += float(squads[id].men)
	return n


## Squads posted to `post`, in creation order (including those still on their way).
func squads_at(post: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id in ids():
		if squads[id].post == post and squads[id].sortie == "":
			out.append(id)
	return out


## Squads able to fight at a sector in round `turn`: posted there, arrived, not routed.
func fighters_at(sector: String, turn: int) -> PackedStringArray:
	var out := PackedStringArray()
	for id in squads_at(sector):
		var sq: Dictionary = squads[id]
		if not bool(sq.routed) and int(sq.arrive) <= turn and float(sq.men) > 0.0:
			out.append(id)
	return out


## How well a squad fights now: its type's quality, worn by low cohesion and low city morale.
func eff(id: String) -> float:
	var sq: Dictionary = squads[id]
	var q := float(cfg.types[sq.type].quality)
	var coh := float(sq.cohesion) / float(cfg.cohesion.max)
	return q * (0.5 + 0.5 * coh) * (0.75 + 0.25 * stock.morale / 100.0)


## Finished inner defenses (barricades, retrenchments, traverses) nearest to a sector.
func inner_defenses_at(sector: String) -> int:
	var n := 0
	for id in forts.active_ids():
		var it: Dictionary = forts.items[id]
		if it.cell == null:
			continue
		var x := (float(it.cell[0]) + 0.5) * forts.cell_size()
		if _nearest_sector(x) == sector:
			n += 1
	return n


func _nearest_sector(x: float) -> String:
	var best := ""
	var best_d := INF
	for s in cfg.sector_x:
		var d := absf(x - float(cfg.sector_x[s]))
		if d < best_d:
			best_d = d
			best = s
	return best


func in_battle() -> bool:
	return battle != null and not battle.is_over()


# --- orders --------------------------------------------------------------------------------------

func post(id: String, to: String) -> String:
	if not squads.has(id):
		return "unknown_squad"
	if to != RESERVE and not cfg.sector_x.has(to):
		return "unknown_sector"
	if lost_sectors.has(to):
		return "sector_lost"
	var sq: Dictionary = squads[id]
	if sq.sortie != "":
		return "on_sortie"
	if bool(sq.routed) and to != RESERVE:
		return "routed"
	if sq.post == to:
		return ""
	sq.post = to
	sq.arrive = 0
	if battle != null and battle.is_fighting():
		sq.arrive = battle.turn + int(cfg.combat.move_rounds)
	return ""


## Sends squads on a night raid against a parallel. All or nothing: returns the first refusal.
func sortie(ids: Array, parallel: String) -> String:
	if ids.is_empty():
		return "no_squads"
	if in_battle():
		return "in_battle"
	if not siege.parallels.has(parallel):
		return "no_target"
	if not siege.is_complete(parallel) and siege.progress(parallel) <= 0.0:
		return "no_target"
	for id in ids:
		if not squads.has(id):
			return "unknown_squad"
		var sq: Dictionary = squads[id]
		if sq.sortie != "":
			return "on_sortie"
		if not bool(cfg.types[sq.type].can_sortie):
			return "cannot_sortie"
		if float(sq.cohesion) < float(cfg.cohesion.sortie_min):
			return "shaken"
	for id in ids:
		squads[id].sortie = parallel
	return ""


## Calls a squad back from a sortie that has not gone out yet.
func cancel_sortie(id: String) -> String:
	if not squads.has(id):
		return "unknown_squad"
	squads[id].sortie = ""
	return ""


## Forms a new squad from the labour gangs. Returns its id, or "" (ask can_raise for the reason).
func raise_squad(type: String) -> String:
	if can_raise(type) != "":
		return ""
	var id := "raised_%d" % next_id
	next_id += 1
	squads[id] = _squad(type, float(cfg.types[type].raise_men), float(cfg.cohesion.raised_start), RESERVE)
	return id


func can_raise(type: String) -> String:
	if not cfg.types.has(type):
		return "unknown_unit_type"
	if not cfg.types[type].has("raise_men"):
		return "cannot_raise"
	if forts.free_labour() < int(cfg.types[type].raise_men):
		return "no_men"
	return ""


# --- losses --------------------------------------------------------------------------------------

## Spreads `loss` men over squads in proportion to their size and wears their cohesion.
func hurt_squads(ids: PackedStringArray, loss: float) -> void:
	var total := men_of(ids)
	if total <= 0.0 or loss <= 0.0:
		return
	loss = minf(loss, total)
	for id in ids:
		var sq: Dictionary = squads[id]
		var share := loss * float(sq.men) / total
		var frac := share / float(sq.men)
		sq.men = float(sq.men) - share
		sq.cohesion = maxf(0.0, float(sq.cohesion) - frac * float(cfg.cohesion.per_loss_frac))
		_casualties(share)
		if not bool(sq.routed) and float(sq.cohesion) < float(cfg.cohesion.rout_below) and battle != null and not battle.is_over():
			sq.routed = true
			sq.post = RESERVE
			sq.arrive = 0
			squad_routed.emit(id)
	_remove_empty()


func _casualties(n: float) -> void:
	_carry += n
	var whole := int(floor(_carry))
	if whole > 0:
		_carry -= float(whole)
		stock.casualties(whole)


func _remove_empty() -> void:
	for id in ids():
		if float(squads[id].men) < 1.0:
			_casualties(float(squads[id].men))
			squads.erase(id)
			squad_destroyed.emit(id)


## Pays `need` barrels of powder, or what is left. Returns the fire factor that results: 1 when
## paid in full, falling to `floor_factor` with no powder at all.
func use_powder(need: float, floor_factor: float) -> float:
	if need <= 0.0:
		return 1.0
	var paid := minf(need, stock.powder)
	stock.spend({"powder": paid})
	var share := paid / need
	return share + (1.0 - share) * floor_factor


func _on_bombarded(target: String, _hp_lost: float) -> void:
	var b: Dictionary = cfg.bombardment
	for id in squads_at(target):
		var sq: Dictionary = squads[id]
		var lost := float(sq.men) * float(b.loss_frac)
		sq.men = float(sq.men) - lost
		sq.cohesion = maxf(0.0, float(sq.cohesion) - float(b.cohesion))
		_casualties(lost)
	_remove_empty()


# --- assaults ------------------------------------------------------------------------------------

## Turns a siege assault into a battle. A mine blown under a work hits the squads posted there.
func start_battle(assault: Dictionary) -> void:
	var timing: Dictionary = cfg.assaults.get(assault.id, {})
	if timing.is_empty():
		push_error("Army: no timing for assault " + str(assault.id))
		return
	for t in assault.get("mines", []):
		var m: Dictionary = cfg.mine
		var ids := squads_at(t)
		for id in ids:
			squads[id].cohesion = maxf(0.0, float(squads[id].cohesion) - float(m.cohesion))
		hurt_squads(ids, men_of(ids) * float(m.loss_frac))
	battle = Battle.from_assault(assault, timing, cfg.combat)


## Fights the current assault's rounds up to `minute` (see Battle.minute_of).
func advance_battle_to(minute: int) -> void:
	if battle != null and not battle.is_over():
		battle.advance_to(minute, self)


## Called by the battle when it ends: lost sectors, morale, squads back to their posts.
func end_battle(b: Battle) -> void:
	for t in b.result.lost:
		if not lost_sectors.has(t):
			lost_sectors.append(t)
		stock.morale_event("sector_lost")
		for id in squads_at(t):
			squads[id].post = RESERVE
	if b.result.lost.is_empty() and b.victory_event != "":
		stock.morale_event(b.victory_event)
	for id in ids():
		squads[id].routed = false
		squads[id].arrive = 0
	battle_ended.emit(b.result)


# --- the day -------------------------------------------------------------------------------------

## Processes every day after `last_day` up to and including `day`: the night's sorties come back,
## squads recover, and squads shrink if hunger has taken men they counted.
func advance_to(day: int) -> void:
	if not begun:
		return
	while last_day < day:
		last_day += 1
		_process_day()


func _process_day() -> void:
	reports = []
	var raids := {}
	for id in ids():
		var p: String = squads[id].sortie
		if p != "":
			if not raids.has(p):
				raids[p] = PackedStringArray()
			raids[p].append(id)
	for p in raids:
		_resolve_sortie(p, raids[p])
	var c: Dictionary = cfg.cohesion
	for id in ids():
		var sq: Dictionary = squads[id]
		var rec := float(c.recover_reserve) if sq.post == RESERVE else float(c.recover_posted)
		sq.cohesion = minf(float(c.max), float(sq.cohesion) + rec)
	_trim_to_manpower()


func _resolve_sortie(parallel: String, ids: PackedStringArray) -> void:
	var s: Dictionary = cfg.sortie
	var strength := 0.0
	for id in ids:
		strength += float(squads[id].men) * float(cfg.types[squads[id].type].sortie) * eff(id)
	var guard := float(s.guard[parallel])
	var ratio := strength * float(s.reach[parallel]) / guard
	var powder := use_powder(float(s.powder), 0.5)
	ratio *= powder
	var days := minf(float(s.max_days), ratio * float(s.days_per_ratio))
	var wrecked := siege.wreck(parallel, days)
	var men := men_of(ids)
	var lost := men * float(s.loss_frac) / (1.0 + ratio)
	var won := ratio >= 1.0
	for id in ids:
		squads[id].sortie = ""
		squads[id].post = RESERVE
		var coh := float(s.cohesion_won) if won else -float(s.cohesion_lost)
		squads[id].cohesion = clampf(float(squads[id].cohesion) + coh, 0.0, float(cfg.cohesion.max))
	hurt_squads(ids, lost)
	var report := {"parallel": parallel, "squads": Array(ids), "days_wrecked": snappedf(wrecked, 0.01),
		"men_lost": int(round(lost)), "enemy_lost": int(round(guard * float(s.enemy_loss_frac) * minf(ratio, 2.0))), "success": won}
	reports.append(report)
	sortie_returned.emit(report)


## Starvation takes fit men from the Stockpile; if squads now count more men than exist, the
## largest squads give up the difference.
func _trim_to_manpower() -> void:
	var over := float(soldiers() - stock.manpower)
	while over > 0.0 and not squads.is_empty():
		var big := ""
		for id in ids():
			if big == "" or float(squads[id].men) > float(squads[big].men):
				big = id
		var cut := minf(over, float(squads[big].men))
		squads[big].men = float(squads[big].men) - cut
		over -= cut
		_remove_empty()


# --- text and saving -----------------------------------------------------------------------------

## Every text key this system can show; the tests check each exists in every language.
func text_keys() -> PackedStringArray:
	var keys := PackedStringArray()
	for t in cfg.types:
		keys.append("unit.%s.name" % t)
	for s in cfg.squads:
		keys.append("squad.%s" % s.id)
	keys.append_array(["squad.raised", "post.reserve"])
	for r in REASONS:
		keys.append("refusal.%s" % r)
	keys.append_array(["battle.started", "battle.sector_taken", "battle.sector_retaken",
		"battle.column_broken", "battle.repelled", "battle.lost", "battle.squad_routed",
		"battle.squad_destroyed", "sortie.report.won", "sortie.report.lost"])
	return keys


func to_dict() -> Dictionary:
	return {"squads": squads.duplicate(true), "next_id": next_id, "begun": begun, "last_day": last_day,
		"lost_sectors": lost_sectors.duplicate(), "carry": _carry,
		"battle": null if battle == null else battle.to_dict()}


## Restores a state from to_dict(). Emits no signals. Returns false and changes nothing if unusable.
func from_dict(d: Dictionary) -> bool:
	if not (d.get("squads") is Dictionary) or not (d.get("begun") is bool) or not (d.get("lost_sectors") is Array):
		return false
	for k in ["next_id", "last_day", "carry"]:
		if not (d.get(k) is float or d.get(k) is int):
			return false
	var clean := {}
	for id in d.squads:
		var raw = d.squads[id]
		if not (raw is Dictionary) or not (raw.get("type") is String) or not cfg.types.has(raw.type):
			return false
		for k in ["men", "cohesion", "arrive"]:
			if not (raw.get(k) is float or raw.get(k) is int) or float(raw[k]) < 0.0:
				return false
		if not (raw.get("post") is String) or not (raw.post == RESERVE or cfg.sector_x.has(raw.post)):
			return false
		if not (raw.get("routed") is bool) or not (raw.get("sortie") is String):
			return false
		if raw.sortie != "" and not siege.parallels.has(raw.sortie):
			return false
		clean[id] = {"type": raw.type, "men": float(raw.men), "cohesion": minf(float(raw.cohesion), float(cfg.cohesion.max)),
			"post": raw.post, "arrive": int(raw.arrive), "routed": raw.routed, "sortie": raw.sortie}
	var lost: Array = []
	for t in d.lost_sectors:
		if not (t is String) or not cfg.sector_x.has(t):
			return false
		lost.append(t)
	var b: Battle = null
	if d.get("battle") != null:
		if not (d.battle is Dictionary):
			return false
		b = Battle.from_dict(d.battle, sectors())
		if b == null:
			return false
	squads = clean
	next_id = int(d.next_id)
	begun = d.begun
	last_day = int(d.last_day)
	lost_sectors = lost
	_carry = float(d.carry)
	battle = b
	reports = []
	return true
