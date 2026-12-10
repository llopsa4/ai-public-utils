extends SceneTree
## P8: defenders and combat. Orders, the bombardment trickle, sorties, the assaults (held, lost,
## a sector taken and retaken), mines, the campaign clock, saving and keyed text.

var failures: PackedStringArray = []


func _initialize() -> void:
	_test_data()
	_test_orders()
	_test_labour_and_raising()
	_test_bombardment()
	_test_sortie()
	_test_assault_held()
	_test_assault_lost()
	_test_counterattack()
	_test_mine()
	_test_campaign()
	_test_save()
	_test_text()
	if failures.is_empty():
		print("combat_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func D(text: String) -> int:
	return GameDate.parse(text)


func _new() -> Army:
	var s := Stockpile.new()
	s.begin(D("1714-07-12"))
	var f := Fortifications.new(s)
	f.begin(s.last_day)
	var g := Siege.new(f, s)
	g.begin(s.last_day)
	var a := Army.new(f, g, s)
	a.begin(s.last_day)
	return a


## Advances every system a day at a time, in the Campaign's order.
func _to(a: Army, date: String) -> void:
	var day := D(date)
	while a.last_day < day:
		var d := a.last_day + 1
		a.stock.advance_to(d)
		a.forts.advance_to(d)
		a.advance_to(d)
		a.siege.advance_to(d)


## An assault as the siege emits it, with each column's breach state read from the works.
func _assault(a: Army, id: String, date: String, night: bool, cols: Dictionary, reserve: int = 0, mines: Array = []) -> Dictionary:
	var columns: Array = []
	var men := 0
	for t in cols:
		columns.append({"target": t, "men": cols[t], "breached": a.forts.is_breached(t)})
		men += int(cols[t])
	return {"id": id, "date": date, "night": night, "men": men, "reserve": reserve, "ready": true, "mines": mines, "columns": columns}


func _finish(a: Army) -> void:
	a.advance_battle_to(a.battle.end_minute)


func _all_to_reserve(a: Army) -> void:
	for id in a.squads:
		a.post(id, Army.RESERVE)


func _test_data() -> void:
	var cfg := Army.load_cfg()
	var siege := Siege.load_cfg()
	var forts := Fortifications.load_cfg()
	var works := []
	for w in forts.works:
		works.append(w.id)
	_check(works.size() == cfg.sector_x.size(), "one sector per work")
	for w in works:
		_check(cfg.sector_x.has(w), "sector for work " + w)
	var ids := {}
	for s in cfg.squads:
		_check(not ids.has(s.id), "squad id unique: " + s.id)
		ids[s.id] = true
		_check(cfg.types.has(s.type), "squad %s has a known type" % s.id)
		_check(s.post == Army.RESERVE or cfg.sector_x.has(s.post), "squad %s has a valid post" % s.id)
		_check(float(s.men) > 0.0, "squad %s has men" % s.id)
	for a in siege.assaults:
		_check(cfg.assaults.has(a.beat), "timing for assault " + a.beat)
	for p in siege.parallels:
		_check(cfg.sortie.guard.has(p.id) and cfg.sortie.reach.has(p.id), "sortie numbers for parallel " + p.id)
	# The sourced garrison of Santa Clara on the night of 13 Aug: about 170 men of two companies.
	var sc := 0.0
	for s in cfg.squads:
		if s.id in ["cor_fusters", "cor_escudellers"]:
			sc += float(s.men)
	_check(sc == 170.0, "carpenters and bowl-makers are 170 men")


func _test_orders() -> void:
	var a := _new()
	_check(a.post("nobody", "curtain") == "unknown_squad", "unknown squad refused")
	_check(a.post("reg_diputacio", "montjuic") == "unknown_sector", "unknown sector refused")
	_check(a.post("reg_diputacio", "santa_clara") == "", "post to a work")
	_check(a.squads_at("santa_clara").has("reg_diputacio"), "the squad is there")
	_check(a.squads.reg_diputacio.arrive == 0, "outside an assault a move is instant")
	_check(a.post("reg_diputacio", Army.RESERVE) == "", "back to reserve")
	# During an assault a move takes rounds.
	a.start_battle(_assault(a, "assault_12_aug", "1714-07-12", false, {"curtain": 2000}))
	a.advance_battle_to(a.battle.start_minute)
	_check(a.battle.is_fighting(), "the battle starts at its hour")
	_check(a.post("reg_diputacio", "curtain") == "", "reinforce during the assault")
	var arrive := int(a.squads.reg_diputacio.arrive)
	_check(arrive == a.battle.turn + int(a.cfg.combat.move_rounds), "reinforcements arrive after the move rounds")
	_check(not a.fighters_at("curtain", a.battle.turn).has("reg_diputacio"), "not fighting before arriving")
	_check(a.fighters_at("curtain", arrive).has("reg_diputacio"), "fighting once arrived")
	_check(a.sortie(["cav_la_fe"], "first") == "in_battle", "no sortie during an assault")
	a.squads.cor_trinitat.routed = true
	_check(a.post("cor_trinitat", "curtain") == "routed", "a routed squad cannot go back in")
	_check(a.post("cor_trinitat", Army.RESERVE) == "", "a routed squad can go to the reserve")
	_finish(a)
	_check(a.battle.is_over(), "the battle ends")
	_check(not a.squads.cor_trinitat.routed, "routs are cleared after the assault")
	a.lost_sectors.append("portal_nou")
	_check(a.post("reg_barcelona", "portal_nou") == "sector_lost", "a lost sector is refused")


func _test_labour_and_raising() -> void:
	var a := _new()
	var soldiers := a.soldiers()
	_check(soldiers > 0 and soldiers < a.stock.manpower, "squads hold part of the fit men")
	_check(a.forts.free_labour() == a.stock.manpower - soldiers, "labour gangs are the fit men outside squads")
	_check(a.can_raise("regular") == "cannot_raise", "regulars cannot be raised")
	_check(a.can_raise("hussars") == "unknown_unit_type", "unknown type refused")
	var id := a.raise_squad("coronela")
	_check(id != "" and a.squads.has(id), "raise a Coronela levy company")
	_check(a.soldiers() == soldiers + int(a.cfg.types.coronela.raise_men), "its men leave the labour gangs")
	_check(a.squads[id].post == Army.RESERVE and float(a.squads[id].cohesion) < float(a.cfg.cohesion.max), "a levy starts in reserve, not steady")
	a.stock.manpower = a.soldiers() + 10
	_check(a.can_raise("coronela") == "no_men" and a.raise_squad("coronela") == "", "no levy without free men")


func _test_bombardment() -> void:
	var a := _new()
	var posted := float(a.squads.cor_fusters.men)
	var reserve := float(a.squads.reg_diputacio.men)
	var men := a.stock.manpower
	a.siege.bombarded.emit("santa_clara", 50.0)
	a.siege.bombarded.emit("santa_clara", 50.0)
	_check(float(a.squads.cor_fusters.men) < posted, "squads on a bombarded work lose men")
	_check(float(a.squads.cor_fusters.cohesion) < float(a.cfg.cohesion.max), "and cohesion")
	_check(float(a.squads.reg_diputacio.men) == reserve, "the reserve is safe")
	_check(float(a.squads.cor_sant_sever.men) == 300.0, "other works are untouched")
	_check(a.stock.manpower <= men and a.stock.manpower >= men - 2, "the losses leave the Stockpile")
	var coh := float(a.squads.cor_fusters.cohesion)
	_to(a, "1714-07-13")
	_check(float(a.squads.cor_fusters.cohesion) > coh or float(a.squads.cor_fusters.cohesion) == float(a.cfg.cohesion.max), "cohesion recovers on a new day")


func _test_sortie() -> void:
	var a := _new()
	_check(a.sortie([], "first") == "no_squads", "a sortie needs squads")
	_check(a.sortie(["cav_la_fe"], "third") == "no_target", "no raid on a parallel not yet begun")
	_check(a.sortie(["cav_la_fe"], "nowhere") == "no_target", "no raid on an unknown parallel")
	_to(a, "1714-07-20")
	_check(a.siege.is_complete("first") and a.siege.is_open("mortars"), "the mortars fire from the first parallel")
	_check(a.sortie(["art_curtain"], "first") == "cannot_sortie", "gunners do not raid")
	a.squads.cor_merce.cohesion = 10.0
	_check(a.sortie(["cor_merce"], "first") == "shaken", "a shaken squad does not raid")
	var reports: Array = []
	a.sortie_returned.connect(func(r): reports.append(r))
	_check(a.sortie(["cav_la_fe", "cav_sant_miquel", "reg_barcelona"], "first") == "", "send a raid")
	_check(a.squads_at(Army.RESERVE).has("cav_la_fe") == false, "raiders are out, not in the reserve")
	var men := a.stock.manpower
	_to(a, "1714-07-21")
	_check(reports.size() == 1, "the raid comes back with a report")
	var r: Dictionary = reports[0]
	_check(r.success and float(r.days_wrecked) > 0.0, "a strong raid wrecks days of work (%s)" % [r])
	_check(float(a.siege.parallels.first.debt) > 0.0 or a.siege.digging() != "first", "the wrecked parallel owes repairs")
	_check(a.stock.manpower < men, "the raid costs men")
	_check(a.squads.cav_la_fe.sortie == "" and a.squads.cav_la_fe.post == Army.RESERVE, "raiders return to the reserve")
	# A weak raid on the best-guarded parallel is driven back.
	_to(a, "1714-08-01")
	_check(a.siege.progress("third") > 0.0, "the third parallel is being dug")
	_check(a.sortie(["cor_gerrers"], "third") == "", "send a weak raid")
	_to(a, "1714-08-02")
	_check(reports.size() == 2 and not reports[1].success, "a weak raid fails (%s)" % [reports])
	# Cancelled before night, a raid does not go out.
	_check(a.sortie(["cav_la_fe"], "second") == "" and a.cancel_sortie("cav_la_fe") == "", "cancel a raid")
	_to(a, "1714-08-03")
	_check(reports.size() == 2, "a cancelled raid sends no report")


func _test_assault_held() -> void:
	# Works standing (not breached) and the starting garrisons in place: the 12 Aug assault breaks.
	var a := _new()
	a.stock.morale = 60.0
	var ended: Array = []
	a.battle_ended.connect(func(r): ended.append(r))
	a.start_battle(_assault(a, "assault_12_aug", "1714-08-12", false, {"santa_clara": 5333, "curtain": 5333, "portal_nou": 5334}))
	_check(a.battle.state == Battle.PENDING, "the battle waits for its hour")
	a.advance_battle_to(a.battle.start_minute - 1)
	_check(a.battle.turn == 0, "no round before the start hour")
	_finish(a)
	_check(ended.size() == 1, "the battle ends once")
	var r: Dictionary = ended[0]
	_check(r.lost.is_empty() and r.repelled.size() == 3, "standing works and their garrisons hold (%s)" % [r])
	_check(int(r.att_lost) > int(r.def_lost), "attackers lose more at the walls")
	_check(a.stock.morale > 60.0, "a repelled assault raises morale")
	_check(a.lost_sectors.is_empty(), "nothing is lost")


func _test_assault_lost() -> void:
	# Breached works and nobody on them: every column takes its sector and holds it.
	var a := _new()
	a.stock.morale = 60.0
	for w in ["santa_clara", "curtain", "portal_nou"]:
		a.forts.damage(w, 99999.0)
	_all_to_reserve(a)
	var taken: Array = []
	a.sector_taken.connect(func(t): taken.append(t))
	a.start_battle(_assault(a, "assault_12_aug", "1714-08-12", false, {"santa_clara": 5333, "curtain": 5333, "portal_nou": 5334}))
	_finish(a)
	_check(taken.size() == 3, "undefended breaches are taken")
	_check(a.battle.result.lost.size() == 3, "and lost when the assault ends")
	_check(a.lost_sectors.size() == 3, "the army records the lost sectors")
	_check(a.stock.morale < 60.0, "losing sectors costs morale")
	_check(a.post("reg_diputacio", "curtain") == "sector_lost", "no posting to a lost sector")


func _test_counterattack() -> void:
	# The night of 13 Aug: 8,200 men against Santa Clara, breached, held by the 170 of the
	# carpenters and bowl-makers with their gunners. Without help the bastion falls.
	for help in [false, true]:
		var a := _new()
		a.stock.morale = 60.0
		a.forts.damage("santa_clara", 99999.0)
		var events: Array = []
		a.sector_taken.connect(func(t): events.append("taken"))
		a.sector_retaken.connect(func(t): events.append("retaken"))
		a.start_battle(_assault(a, "santa_clara_battle", "1714-08-13", true, {"santa_clara": 8200}, 6000))
		a.advance_battle_to(a.battle.start_minute + 10 * int(a.cfg.combat.round_minutes))
		_check(events == ["taken"], "the 170 lose Santa Clara (help=%s, %s)" % [help, events])
		_check(a.battle.held_sectors() == PackedStringArray(["santa_clara"]), "the enemy holds it")
		var reserve_before := a.battle.reserve
		a.advance_battle_to(a.battle.next_minute)
		_check(a.battle.reserve < reserve_before, "the enemy feeds reserves into a held sector")
		if help:
			for id in ["reg_diputacio", "reg_barcelona", "reg_santa_eulalia", "cor_concepcio"]:
				_check(a.post(id, "santa_clara") == "", "counterattack with " + id)
		var morale := a.stock.morale
		_finish(a)
		if help:
			_check(events == ["taken", "retaken"], "the counterattack retakes the bastion (%s)" % [events])
			_check(a.battle.result.lost.is_empty(), "the assault is repelled")
			_check(a.stock.morale - morale >= float(a.stock.cfg.events.santa_clara_victory) - 0.01, "victory at Santa Clara lifts morale")
		else:
			_check(a.battle.result.lost == ["santa_clara"], "without a counterattack it is lost at dawn")
			_check(a.lost_sectors == ["santa_clara"], "and recorded as lost")


func _test_mine() -> void:
	var a := _new()
	var at := a.men_of(a.squads_at("portal_nou"))
	var elsewhere := a.men_of(a.squads_at("santa_clara"))
	a.start_battle(_assault(a, "assault_12_aug", "1714-08-12", false, {"portal_nou": 3000}, 0, ["portal_nou"]))
	_check(a.men_of(a.squads_at("portal_nou")) < at, "a mine kills men posted on its work")
	_check(float(a.squads.cor_sastres.cohesion) < float(a.cfg.cohesion.max), "and shakes them")
	_check(a.men_of(a.squads_at("santa_clara")) == elsewhere, "other works are untouched")


func _test_campaign() -> void:
	var dir := "user://test_saves_combat"
	DirAccess.make_dir_recursive_absolute(dir)
	_wipe(dir)
	var camp := Campaign.new(dir)
	camp.start_new()
	var started: Array = []
	var ended: Array = []
	camp.army.battle_started.connect(func(id): started.append(id))
	camp.army.battle_ended.connect(func(r): ended.append(r))
	camp.resources.morale = 60.0
	while camp.clock.date() != "1714-08-12":
		camp._physics_process(camp.clock.seconds_per_day)
		camp.resources.morale = maxf(camp.resources.morale, 60.0)   # P5's food numbers are not tuned yet
	_check(camp.army.battle != null and camp.army.battle.id == "assault_12_aug", "the siege's assault becomes a battle")
	_check(started.is_empty(), "it waits for its hour")
	# Advance in small steps through the day: the rounds follow the clock.
	var step := camp.clock.seconds_per_day / 48.0
	for i in 12:
		camp._physics_process(step)
	_check(started == ["assault_12_aug"], "the battle starts at its hour (%s)" % [started])
	_check(camp.army.battle.turn > 0 and not camp.army.battle.is_over(), "rounds are fought as the clock runs")
	_check(camp.snapshot().has("units"), "the army is saved with the campaign")
	# A mid-battle state saved and loaded fights on exactly as the original.
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_1"), "save mid-battle")
	camp.clock.set_speed(1)
	while ended.is_empty():
		camp._physics_process(step)
	var first: Dictionary = ended[0]
	camp.clock.set_speed(0)
	_check(camp.load_slot("manual_1"), "load the mid-battle save")
	_check(camp.army.battle != null and not camp.army.battle.is_over(), "the battle is back in progress")
	camp.clock.set_speed(1)
	while ended.size() < 2:
		camp._physics_process(step)
	_check(ended[1] == first, "the reloaded battle ends the same way (%s vs %s)" % [first, ended[1]])
	camp.free()
	_wipe(dir)


func _test_save() -> void:
	var a := _new()
	_to(a, "1714-07-20")
	a.raise_squad("coronela")
	a.post("reg_diputacio", "curtain")
	a.sortie(["cav_la_fe"], "first")
	a.start_battle(_assault(a, "assault_12_aug", "1714-08-12", false, {"curtain": 3000}))
	a.advance_battle_to(a.battle.start_minute + 30)
	var saved := a.to_dict()
	var json_round: Dictionary = JSON.parse_string(JSON.stringify(saved))
	var b := _new()
	_to(b, "1714-07-20")
	_check(b.from_dict(json_round), "a saved army loads after a JSON round trip")
	_check(JSON.stringify(b.to_dict()) == JSON.stringify(a.to_dict()), "the loaded army matches")
	_check(not b.from_dict({"squads": {}}), "a broken section is refused")
	var bad := json_round.duplicate(true)
	bad.squads.reg_diputacio.post = "montjuic"
	_check(not b.from_dict(bad), "an unknown post is refused")
	bad = json_round.duplicate(true)
	bad.battle.sectors["nowhere"] = bad.battle.sectors.curtain
	_check(not b.from_dict(bad), "a battle at an unknown work is refused")
	_check(JSON.stringify(b.to_dict()) == JSON.stringify(a.to_dict()), "a refused load changes nothing")


func _test_text() -> void:
	Loc.reload()
	var a := _new()
	var ca := Loc.table("ca")
	var en := Loc.table("en")
	for k in a.text_keys():
		_check(ca.has(k), "ca has key " + k)
		_check(en.has(k), "en has key " + k)
	Loc.language = ""


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for file in d.get_files():
		d.remove(file)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
