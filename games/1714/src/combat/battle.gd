class_name Battle
extends RefCounted
## One assault, fought sector by sector in rounds (DESIGN §13). Created by the Army from a siege
## assault; numbers come from the "combat" part of data/units.json.
##
## Each column of the assault attacks one work. It first crosses the glacis and the ditch under the
## defenders' fire (the approach: fewer rounds at a breach), then fights hand to hand. A breach
## lets more attackers in at once than an escalade (frontage) and gives the defenders a smaller
## bonus; inner defenses in the sector add to it. Losses wear down the cohesion of both sides: a
## defending squad that falls below its rout level flees to the reserve; a column that falls below
## its break level retreats. A column that finds no one to fight takes the sector and holds it
## (fed from the assault's reserve); squads sent there counterattack until the assault ends. When
## every column has broken the assault is repelled; when its hours run out, every sector still held
## is lost.
##
## Time moves only through advance_to(minute, army), so a test replays it exactly. Minutes are
## absolute: day number * 1440 + minutes into the day.

const PENDING := "pending"
const FIGHTING := "fighting"
const OVER := "over"

var id: String = ""
var night: bool = false
var victory_event: String = ""
var start_minute: int = 0
var end_minute: int = 0
var next_minute: int = 0
var turn: int = 0
var state: String = PENDING
var reserve: float = 0.0
## target -> {men, committed, cohesion, held, broken, approach, att_lost, def_lost, breached}
var sectors: Dictionary = {}
var result: Dictionary = {}     ## once over: {repelled: [...], lost: [...], att_lost, def_lost}


static func minute_of(day: int, hour: float) -> int:
	return day * 1440 + int(round(hour * 60.0))


## Builds a battle from a siege assault dictionary and its entry in units.json "assaults".
static func from_assault(assault: Dictionary, timing: Dictionary, combat: Dictionary) -> Battle:
	var b := Battle.new()
	b.id = assault.id
	b.night = bool(assault.night)
	b.victory_event = str(timing.get("victory_event", ""))
	b.start_minute = minute_of(GameDate.parse(assault.date), float(timing.start_hour))
	b.end_minute = b.start_minute + int(float(timing.hours) * 60.0)
	b.next_minute = b.start_minute
	b.reserve = float(assault.get("reserve", 0))
	for c in assault.columns:
		if int(c.men) <= 0:
			continue
		var breached := bool(c.breached)
		b.sectors[c.target] = {
			"men": float(c.men), "committed": float(c.men), "cohesion": 100.0,
			"held": false, "broken": false, "breached": breached,
			"approach": int(combat.approach_rounds_breached if breached else combat.approach_rounds_standing),
			"att_lost": 0.0, "def_lost": 0.0,
		}
	return b


## Sector ids in a fixed order (saves sort keys, so dictionary order is not kept by a load).
func _order() -> Array:
	var keys := sectors.keys()
	keys.sort()
	return keys


func is_over() -> bool:
	return state == OVER


func is_fighting() -> bool:
	return state == FIGHTING


func held_sectors() -> PackedStringArray:
	var out := PackedStringArray()
	for t in _order():
		if bool(sectors[t].held) and not bool(sectors[t].broken):
			out.append(t)
	return out


## Fights every round whose minute has come, up to and including `minute`.
func advance_to(minute: int, army: Army) -> void:
	while state != OVER and next_minute <= minute:
		if state == PENDING:
			state = FIGHTING
			army.battle_started.emit(id)
		_round(army)
		next_minute += int(army.cfg.combat.round_minutes)


# --- one round ---------------------------------------------------------------------------------

func _round(army: Army) -> void:
	turn += 1
	var c: Dictionary = army.cfg.combat
	for t in _order():
		var s: Dictionary = sectors[t]
		if bool(s.broken):
			continue
		var defenders := army.fighters_at(t, turn)
		if not bool(s.held) and int(s.approach) > 0:
			s.approach = int(s.approach) - 1
			_approach(t, s, defenders, army, c)
		elif defenders.is_empty():
			if not bool(s.held):
				s.held = true
				army.sector_taken.emit(t)
		else:
			_melee(t, s, defenders, army, c)
	# The assault's reserve feeds the sectors its men hold.
	for t in held_sectors():
		if reserve <= 0.0:
			break
		var feed := minf(reserve, float(c.reserve_feed))
		reserve -= feed
		var s: Dictionary = sectors[t]
		s.cohesion = (float(s.cohesion) * float(s.men) + 100.0 * feed) / (float(s.men) + feed)
		s.men = float(s.men) + feed
		s.committed = float(s.committed) + feed
	var all_broken := true
	for t in _order():
		if not bool(sectors[t].broken):
			all_broken = false
	if all_broken or next_minute + int(c.round_minutes) >= end_minute:
		_finish(army)


## The columns cross the glacis and the ditch: the defenders fire, the attackers barely answer.
func _approach(t: String, s: Dictionary, defenders: PackedStringArray, army: Army, c: Dictionary) -> void:
	if defenders.is_empty():
		return
	var scale := minf(1.0, float(c.defender_frontage) / maxf(1.0, army.men_of(defenders)))
	var fire := 0.0
	var musket_men := 0.0
	var guns := 0
	for id in defenders:
		var sq: Dictionary = army.squads[id]
		var td: Dictionary = army.cfg.types[sq.type]
		fire += float(sq.men) * scale * float(td.fire) * army.eff(id)
		if td.has("powder_per_round"):
			guns += 1
		else:
			musket_men += float(sq.men) * scale
	var need := musket_men / 100.0 * float(c.powder_per_100_men)
	for id in defenders:
		need += float(army.cfg.types[army.squads[id].type].get("powder_per_round", 0.0))
	fire *= army.use_powder(need, float(c.no_powder_fire))
	if night:
		fire *= float(c.night_fire)
	var att_loss := minf(float(s.men), fire * float(c.fire_kill))
	var engaged := minf(float(s.men), 2.0 * _frontage(s, c))
	var def_loss := engaged * float(c.attacker_quality) * float(c.attacker_fire) * float(c.fire_kill) * float(c.return_fire)
	_hurt_column(t, s, att_loss, att_loss / maxf(1.0, float(s.men)), army, c)
	army.hurt_squads(defenders, def_loss)
	s.def_lost = float(s.def_lost) + def_loss


## Hand to hand at the breach or on the wall (or, once held, the defenders' counterattack).
func _melee(t: String, s: Dictionary, defenders: PackedStringArray, army: Army, c: Dictionary) -> void:
	var held := bool(s.held)
	var front := _frontage(s, c)
	var att_eng := minf(float(s.men), front)
	var att_power := att_eng * float(c.attacker_quality) * float(c.attacker_melee)
	var bonus := 1.0
	if held:
		att_power *= float(c.bonus_held)
	else:
		bonus = float(c.bonus_breached) if bool(s.breached) else float(c.bonus_standing)
	bonus *= 1.0 + minf(float(c.inner_bonus_max), float(c.inner_bonus) * float(army.inner_defenses_at(t)))
	var cap := front if held else float(c.defender_frontage)
	var scale := minf(1.0, cap / maxf(1.0, army.men_of(defenders)))
	var def_power := 0.0
	for id in defenders:
		var sq: Dictionary = army.squads[id]
		def_power += float(sq.men) * scale * float(army.cfg.types[sq.type].melee) * army.eff(id)
	def_power *= bonus
	var att_loss := minf(float(s.men), def_power * float(c.melee_kill))
	var def_loss := att_power * float(c.melee_kill)
	_hurt_column(t, s, att_loss, att_loss / maxf(1.0, att_eng), army, c)
	army.hurt_squads(defenders, def_loss)
	s.def_lost = float(s.def_lost) + def_loss


func _frontage(s: Dictionary, c: Dictionary) -> float:
	return float(c.frontage_breached) if bool(s.breached) or bool(s.held) else float(c.frontage_standing)


## Removes attackers and wears the column's cohesion by `share` (losses over the men under fire).
func _hurt_column(t: String, s: Dictionary, loss: float, share: float, army: Army, c: Dictionary) -> void:
	s.men = float(s.men) - loss
	s.att_lost = float(s.att_lost) + loss
	s.cohesion = float(s.cohesion) - share * float(c.attacker_per_loss)
	if float(s.men) <= 0.5 or float(s.cohesion) < float(c.attacker_break_below):
		s.broken = true
		army.column_broken.emit(t)
		if bool(s.held):
			s.held = false
			army.sector_retaken.emit(t)


func _finish(army: Army) -> void:
	state = OVER
	var repelled: Array = []
	var lost: Array = []
	var att := 0.0
	var def := 0.0
	for t in _order():
		var s: Dictionary = sectors[t]
		att += float(s.att_lost)
		def += float(s.def_lost)
		if bool(s.held) and not bool(s.broken):
			lost.append(t)
		else:
			repelled.append(t)
	result = {"id": id, "repelled": repelled, "lost": lost, "att_lost": int(round(att)), "def_lost": int(round(def))}
	army.end_battle(self)


# --- saving --------------------------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"id": id, "night": night, "victory_event": victory_event, "start_minute": start_minute,
		"end_minute": end_minute, "next_minute": next_minute, "turn": turn, "state": state,
		"reserve": reserve, "sectors": sectors.duplicate(true), "result": result.duplicate(true)}


## A battle from to_dict(), or null if the data is unusable. `works` lists the valid targets.
static func from_dict(d: Dictionary, works: Array) -> Battle:
	for k in ["id", "victory_event", "state"]:
		if not (d.get(k) is String):
			return null
	if not (d.get("night") is bool) or not (d.get("sectors") is Dictionary) or not (d.get("result") is Dictionary):
		return null
	if not (d.state in [PENDING, FIGHTING, OVER]):
		return null
	for k in ["start_minute", "end_minute", "next_minute", "turn", "reserve"]:
		if not (d.get(k) is float or d.get(k) is int):
			return null
	var b := Battle.new()
	for t in d.sectors:
		var raw = d.sectors[t]
		if not works.has(t) or not (raw is Dictionary):
			return null
		for k in ["men", "committed", "cohesion", "approach", "att_lost", "def_lost"]:
			if not (raw.get(k) is float or raw.get(k) is int) or float(raw[k]) < 0.0:
				return null
		for k in ["held", "broken", "breached"]:
			if not (raw.get(k) is bool):
				return null
		b.sectors[t] = {"men": float(raw.men), "committed": float(raw.committed), "cohesion": float(raw.cohesion),
			"held": raw.held, "broken": raw.broken, "breached": raw.breached, "approach": int(raw.approach),
			"att_lost": float(raw.att_lost), "def_lost": float(raw.def_lost)}
	b.id = d.id
	b.night = d.night
	b.victory_event = d.victory_event
	b.start_minute = int(d.start_minute)
	b.end_minute = int(d.end_minute)
	b.next_minute = int(d.next_minute)
	b.turn = int(d.turn)
	b.state = d.state
	b.reserve = float(d.reserve)
	b.result = d.result.duplicate(true)
	return b
