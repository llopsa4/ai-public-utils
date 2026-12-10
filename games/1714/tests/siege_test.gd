extends SceneTree
## P7: the siege AI. Scripted scenarios: the works advance on schedule, a wrecked parallel costs
## days, batteries open breaches, mines and countermines, the assaults fire on their days, saving
## and keyed text.

var failures: PackedStringArray = []


func _initialize() -> void:
	_test_data()
	_test_schedule()
	_test_wreck_digging()
	_test_wreck_finished()
	_test_bombardment_and_breach()
	_test_mines()
	_test_assault_rules()
	_test_campaign()
	_test_save()
	_test_text()
	if failures.is_empty():
		print("siege_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func D(text: String) -> int:
	return GameDate.parse(text)


func _new() -> Siege:
	var s := Stockpile.new()
	s.begin(D("1714-07-12"))
	var f := Fortifications.new(s)
	f.begin(s.last_day)
	var g := Siege.new(f, s)
	g.begin(s.last_day)
	return g


## Advances the works and the siege together, as the Campaign does.
func _to(g: Siege, date: String) -> void:
	var day := D(date)
	while g.last_day < day:
		g.stock.advance_to(g.last_day + 1)
		g.forts.advance_to(g.last_day + 1)
		g.advance_to(g.last_day + 1)


func _test_data() -> void:
	var cfg := Siege.load_cfg()
	var forts := Fortifications.load_cfg()
	var cal := GameClock.load_cfg()
	var works := []
	for w in forts.works:
		works.append(w.id)
	var pids := []
	for p in cfg.parallels:
		pids.append(p.id)
	_check(pids == ["first", "second", "third"], "three parallels in order")
	_check(cfg.parallels[0].plan == "1714-07-13" and cfg.parallels[1].plan == "1714-07-16",
		"first parallel done the morning of 13 Jul, second complete 16 Jul (HISTORY.md)")
	for b in cfg.batteries:
		_check(pids.has(b.parallel), "battery %s sits in a parallel" % b.id)
		_check(cfg.damage_per_gun.has(b.kind), "battery %s has a known kind" % b.id)
		for t in b.targets:
			_check(works.has(t) and t != "llevant", "battery %s fires at the Santa Clara-Portal Nou stretch" % b.id)
	for t in cfg.mines.targets:
		_check(works.has(t), "mine target %s is a work" % t)
	var beats := {}
	for b in cal.beats:
		beats[b.id] = b.date
	_check(beats.get(cfg.assaults[0].beat) == "1714-08-12", "the general assault falls on 12 Aug")
	_check(beats.get(cfg.assaults[1].beat) == "1714-08-13" and cfg.assaults[1].targets == ["santa_clara"],
		"the night attack of 13 Aug is on Santa Clara alone")
	for a in cfg.assaults:
		for t in a.targets:
			_check(works.has(t), "assault target %s is a work" % t)


func _test_schedule() -> void:
	var g := _new()
	var st := g.stock   # lambdas read the day from the stockpile: capturing the emitter would leak
	var done := {}
	var opened := {}
	g.parallel_completed.connect(func(id): done[id] = GameDate.format(st.last_day))
	g.battery_opened.connect(func(id): opened[id] = GameDate.format(st.last_day))
	_check(g.digging() == "first" and not g.is_complete("first"), "the first parallel is being dug on 12 Jul")
	_to(g, "1714-08-11")
	_check(done == {"first": "1714-07-13", "second": "1714-07-16", "third": "1714-07-26"}, "parallels on schedule: %s" % done)
	_check(opened.get("mortars") == "1714-07-14" and opened.get("santa_clara_battery") == "1714-07-17"
		and opened.get("portal_nou_battery") == "1714-07-17" and opened.get("breach_battery") == "1714-07-28",
		"batteries open after their parallels: %s" % opened)
	_check(g.digging() == "", "all parallels dug by August")


func _test_wreck_digging() -> void:
	var g := _new()
	_to(g, "1714-07-20")
	_check(is_equal_approx(g.progress("third"), 0.4), "four days into the third parallel")
	_check(is_equal_approx(g.wreck("third", 3.0), 3.0), "a sortie undoes three days of digging")
	_check(g.wreck("unknown", 1.0) == 0.0, "an unknown parallel cannot be wrecked")
	var st := g.stock
	var done := {}   # lambdas capture locals by value, so they write into a dictionary
	g.parallel_completed.connect(func(id): done[id] = st.last_day)
	_to(g, "1714-08-05")
	# Catch-up claws back one of the three days; the plan still slips by two.
	_check(done.get("third") == D("1714-07-28"), "a wrecked third parallel is finished on 28 Jul, two days late (got %s)" % GameDate.format(done.get("third", 0)))
	var g2 := _new()
	_to(g2, "1714-07-14")
	_check(g2.wreck("third", 5.0) == 0.0, "a parallel not yet begun cannot be wrecked")


func _test_wreck_finished() -> void:
	var g := _new()
	_to(g, "1714-07-20")
	_check(is_equal_approx(g.wreck("second", 2.0), 2.0), "a sortie wrecks two days' work in the finished second parallel")
	_check(not g.is_firing("santa_clara_battery") and g.is_firing("mortars"), "its batteries fall silent; the first parallel's do not")
	var before := g.forts.hp("santa_clara")
	_to(g, "1714-07-21")
	_check(not g.is_firing("portal_nou_battery"), "still silent while the repair is unfinished")
	_check(g.forts.hp("santa_clara") >= before - 3.0, "only the mortars touched Santa Clara on 21 Jul")
	_to(g, "1714-07-22")
	_check(g.is_firing("santa_clara_battery"), "the batteries fire again once the parallel is mended")
	_check(is_equal_approx(g.wreck("second", 99.0), 3.0), "damage to a parallel is capped at its whole work")
	var g2 := _new()
	var st2 := g2.stock
	var done := {}
	g2.parallel_completed.connect(func(id): done[id] = st2.last_day)
	_to(g2, "1714-07-20")
	g2.wreck("second", 2.0)
	_to(g2, "1714-08-05")
	_check(done.get("third", 0) > D("1714-07-26"), "repairs come first, so the third parallel is late (%s)" % GameDate.format(done.get("third", 0)))


func _test_bombardment_and_breach() -> void:
	var g := _new()
	var st := g.stock
	var breached := {}
	g.forts.breached.connect(func(id): breached[id] = GameDate.format(st.last_day))
	_check(g.pick_target("santa_clara_battery") == "santa_clara", "the weakest work (Santa Clara, 70%) draws the fire")
	var morale := g.stock.morale
	_to(g, "1714-07-16")
	_check(g.stock.morale < morale, "bombardment days lower morale")
	_to(g, "1714-08-11")
	_check(not breached.is_empty(), "the batteries open a breach before the assault")
	for id in breached:
		_check(id != "llevant", "no breach at Llevant, off the attack front")
	print("  breaches with no repairs: ", breached)
	# A breached work is passed over for the next weakest standing one.
	var g2 := _new()
	g2.forts.damage("santa_clara", 10000.0)
	_check(g2.pick_target("santa_clara_battery") == "curtain", "once Santa Clara is breached the battery widens the curtain")
	g2.forts.damage("curtain", 10000.0)
	_check(g2.pick_target("santa_clara_battery") != "", "with every target breached it still fires")


func _set_countermine(g: Siege, id: String) -> void:
	g.forts.items[id].level = 3
	g.forts.items[id].hp = g.forts.max_hp(id)


func _test_mines() -> void:
	var g := _new()
	var st := g.stock
	var charged := []
	g.mine_charged.connect(func(t): charged.append([t, GameDate.format(st.last_day)]))
	_to(g, "1714-08-11")
	_check(charged == [["portal_nou", "1714-08-02"]], "a mine is charged under Portal Nou eight days after the third parallel (%s)" % [charged])
	var g2 := _new()
	_set_countermine(g2, "portal_nou")
	_to(g2, "1714-07-27")
	_check(g2.mine.get("target") == "santa_clara", "the mine avoids a work with countermine galleries")
	var g3 := _new()
	var st3 := g3.stock
	var lost := []
	g3.mine_lost.connect(func(t): lost.append([t, GameDate.format(st3.last_day)]))
	_to(g3, "1714-07-27")
	_check(g3.mine.get("target") == "portal_nou", "the mine starts toward Portal Nou")
	_set_countermine(g3, "portal_nou")
	_to(g3, "1714-07-28")
	_check(lost == [["portal_nou", "1714-07-28"]], "countermines find it on its third day (%s)" % [lost])
	_to(g3, "1714-07-29")
	_check(g3.mine.get("target") == "santa_clara", "the miners start again elsewhere")


func _test_assault_rules() -> void:
	# Fired on the day itself with the works untouched: not ready, half strength, even columns.
	var g := _new()
	_check(g.launch_due(D("1714-08-11")).is_empty(), "no assault before 12 Aug")
	var a: Array = g.launch_due(D("1714-08-12"))
	_check(a.size() == 1 and a[0].id == "assault_12_aug" and a[0].date == "1714-08-12", "the general assault goes in on 12 Aug")
	_check(not a[0].ready and a[0].men == 8000, "unready: half the men (%s)" % a[0].men)
	_check(_sum(a[0].columns) == a[0].men, "columns hold every man")
	_check(g.launch_due(D("1714-08-12")).is_empty(), "an assault goes in once")
	# Breached and battered works draw more men.
	var g2 := _new()
	g2.forts.damage("santa_clara", 10000.0)
	g2.forts.damage("portal_nou", g2.forts.hp("portal_nou") - 100.0)
	var b: Dictionary = g2.launch_due(D("1714-08-12"))[0]
	_check(b.ready and b.men == 16000, "a breach makes it ready at full strength")
	var men := {}
	for c in b.columns:
		men[c.target] = c.men
	_check(men.santa_clara > men.portal_nou and men.portal_nou > men.curtain, "breach > battered > standing: %s" % men)
	_check(_sum(b.columns) == 16000, "columns hold every man")
	# The night attack of 13 Aug.
	var n: Array = g2.launch_due(D("1714-08-13"))
	_check(n.size() == 1 and n[0].night and n[0].columns.size() == 1 and n[0].columns[0].target == "santa_clara"
		and n[0].reserve == 6000, "13 Aug: a night attack on Santa Clara with men in the trenches behind")


func _sum(columns: Array) -> int:
	var t := 0
	for c in columns:
		t += int(c.men)
	return t


func _test_campaign() -> void:
	var dir := "user://p7_test_saves"
	_wipe(dir)
	var camp := Campaign.new(dir)
	camp.start_new()
	var assaults := []
	camp.siege.assault_launched.connect(func(a): assaults.append([a.id, camp.clock.date(), a.mines]))
	camp.clock.set_speed(1)
	while camp.clock.date() != "1714-08-11":
		camp._physics_process(camp.clock.seconds_per_day)
	_check(assaults.is_empty(), "no assault through 11 Aug")
	_check(camp.siege.is_complete("third"), "the clock drives the siege")
	camp._physics_process(camp.clock.seconds_per_day)
	_check(assaults.size() == 1 and assaults[0][0] == "assault_12_aug" and assaults[0][1] == "1714-08-12",
		"the assault fires on 12 Aug through the clock (%s)" % [assaults])
	_check(assaults.size() == 1 and assaults[0][2] == ["portal_nou"], "it opens with the mine at Portal Nou")
	var beat_save: Dictionary = camp.saves.read("auto_beat")
	_check(beat_save.has("siege") and not beat_save.siege.launched.has("assault_12_aug"), "the save before the beat is taken before the assault")
	camp.clock.set_speed(0)
	_check(camp.load_slot("auto_beat"), "load the save before the beat")
	_check(assaults.size() == 2 and assaults[1][0] == "assault_12_aug", "loading it sends the assault in again")
	camp.clock.set_speed(1)
	camp._physics_process(camp.clock.seconds_per_day)
	_check(assaults.size() == 3 and assaults[2][0] == "santa_clara_battle" and assaults[2][1] == "1714-08-13",
		"the night attack fires on 13 Aug")
	camp.free()
	_wipe(dir)


func _test_save() -> void:
	var g := _new()
	_to(g, "1714-07-30")
	g.wreck("third", 1.0)
	var saved := g.to_dict()
	var json_round: Dictionary = JSON.parse_string(JSON.stringify(saved))
	var g2 := _new()
	_check(g2.from_dict(json_round), "a saved siege loads after a JSON round trip")
	_check(g2.to_dict() == g.to_dict(), "the loaded siege matches")
	_check(not g2.from_dict({"begun": true}), "a broken section is refused")
	var bad := json_round.duplicate(true)
	bad.parallels.third.progress = 999
	_check(not g2.from_dict(bad), "impossible progress is refused")
	bad = json_round.duplicate(true)
	bad.mine = {"target": "nowhere", "days": 1, "charged": false}
	_check(not g2.from_dict(bad), "a mine under an unknown work is refused")
	_check(g2.to_dict() == g.to_dict(), "a refused load changes nothing")
	# Saved and loaded, it plays on exactly as the original.
	_to(g, "1714-08-11")
	_to(g2, "1714-08-11")
	_check(g2.to_dict() == g.to_dict(), "a loaded siege replays the same days")


func _test_text() -> void:
	Loc.reload()
	var g := _new()
	var ca := Loc.table("ca")
	var en := Loc.table("en")
	for k in g.text_keys():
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
