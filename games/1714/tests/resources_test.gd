extends SceneTree
## P5: resource rules (consumption, shortage, morale, collapse, convoys, saving) and keyed text.

var failures: PackedStringArray = []
var _log: Array = []


func _initialize() -> void:
	_test_data()
	_test_daily_rules()
	_test_levels_and_morale()
	_test_starvation_and_collapse()
	_test_spending_and_events()
	_test_convoys()
	_test_save()
	_test_campaign()
	_test_text()
	if failures.is_empty():
		print("resources_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func _new() -> Stockpile:
	var s := Stockpile.new()
	s.begin(GameDate.parse("1714-07-12"))
	return s


func _day(s: Stockpile, n: int = 1) -> void:
	s.advance_to(s.last_day + n)


func _test_data() -> void:
	var cfg := Stockpile.load_cfg()
	_check(cfg.resources == Array(Stockpile.RESOURCES), "data lists the five resources in code order")
	for r in Stockpile.RESOURCES:
		_check(cfg.start.has(r), "start value for " + r)
	_check(float(cfg.start.morale) > cfg.morale.min and float(cfg.start.morale) < cfg.morale.max, "start morale inside its range")


func _test_daily_rules() -> void:
	var s := _new()
	var need := s.daily_food_need()
	_check(is_equal_approx(need, (6500 + 8000) * 1.0 + 20000 * 0.75), "daily need = men and reserve at 1, dependents at 0.75")
	var f0 := s.food
	var m0 := s.materials
	_day(s)
	_check(is_equal_approx(s.food, f0 - need), "one day eats one day's need")
	_check(is_equal_approx(s.materials, m0 + 20.0), "materials income arrives daily")
	_check(s.hungry_days == 0 and s.manpower == 6500, "a fed day starves nobody")
	_check(is_equal_approx(s.morale, 70.4), "calm day raises morale by calm_recovery (got %s)" % s.morale)

	# advance_to catches up several days; asking for a past or the same day does nothing.
	var s2 := _new()
	s2.advance_to(s2.last_day + 3)
	_check(is_equal_approx(s2.food, f0 - 3.0 * need), "three days eat three days")
	var f2 := s2.food
	s2.advance_to(s2.last_day)
	s2.advance_to(s2.last_day - 2)
	_check(s2.food == f2, "no day is processed twice")

	# Nothing happens before begin().
	var s3 := Stockpile.new()
	s3.advance_to(100000)
	_check(s3.food == float(s3.cfg.start.food), "no consumption before begin")

	# Morale cannot pass the maximum.
	var s4 := _new()
	s4.morale = 99.8
	_day(s4)
	_check(s4.morale == 100.0, "morale clamps at 100")


func _test_levels_and_morale() -> void:
	var s := _new()
	var need := s.daily_food_need()
	s.food = need * 20.0
	_check(s.food_level() == "ok", "20 days is ok")
	s.food = need * 10.0
	_check(s.food_level() == "low", "10 days is low")
	s.food = need * 3.0
	_check(s.food_level() == "critical", "3 days is critical")
	s.food = 0.0
	_check(s.food_level() == "empty", "none is empty")

	var changes: Array = []
	var s2 := _new()
	s2.shortage_changed.connect(func(r, lv): changes.append("%s:%s" % [r, lv]))
	s2.food = need * 14.5
	s2.morale = 50.0
	_day(s2)   # eats one day -> 13.5 days left: low
	_check(changes == ["food:low"], "crossing into low is announced once: %s" % [changes])
	_check(is_equal_approx(s2.morale, 49.5), "low food costs 0.5 morale (got %s)" % s2.morale)
	_day(s2)
	_check(changes == ["food:low"], "staying low is not announced again")
	s2.food = need * 5.5
	_day(s2)   # 4.5 days left: critical
	_check(changes == ["food:low", "food:critical"], "critical announced: %s" % [changes])
	_check(is_equal_approx(s2.morale, 49.5 - 0.5 - 2.0), "critical food costs 2 morale (got %s)" % s2.morale)

	# Powder shortages.
	var s3 := _new()
	s3.morale = 50.0
	s3.powder = 500.0
	_day(s3)
	_check(s3.powder_level() == "low" and is_equal_approx(s3.morale, 49.5), "low powder costs 0.5 morale")
	s3.powder = 0.0
	_day(s3)
	_check(s3.powder_level() == "empty" and is_equal_approx(s3.morale, 47.5), "no powder costs 2 morale")
	# Food and powder shortages add up.
	s3.food = need * 3.0
	s3.morale = 50.0
	_day(s3)
	_check(is_equal_approx(s3.morale, 50.0 - 2.0 - 2.0), "critical food plus no powder: -4 (got %s)" % s3.morale)


func _test_starvation_and_collapse() -> void:
	var s := _new()
	var reasons: Array = []
	s.collapsed.connect(func(r): reasons.append(r))
	var reports: Array = []
	s.daily_report.connect(func(r): reports.append(r))
	s.food = 0.0
	_day(s)
	_check(s.hungry_days == 1 and reports[0].starving, "an unfed day is a hungry day")
	_check(s.manpower == 6500 - 130 and s.reserve_men == 8000 - 160 and s.dependents == 20000 - 600, "starvation costs men, reserve and dependents")
	_check(is_equal_approx(s.morale, 70.0 - 5.0), "empty larder costs 5 morale (got %s)" % s.morale)
	# A fed day resets the hungry streak.
	s.food = s.daily_food_need() * 30.0
	_day(s)
	_check(s.hungry_days == 0, "a fed day clears the hungry streak")

	# Seven hungry days in a row: the food collapse, reported once.
	var s2 := _new()
	s2.morale = 100.0
	var r2: Array = []
	s2.collapsed.connect(func(r): r2.append(r))
	s2.food = 0.0
	_day(s2, 6)
	_check(r2.is_empty() and s2.collapse == "", "six hungry days do not collapse")
	_day(s2)
	_check(r2 == ["food"] and s2.collapse == "food", "seventh hungry day collapses (got %s)" % [r2])
	_day(s2, 3)
	_check(r2 == ["food"], "collapse is reported once")

	# Morale collapse.
	var s3 := _new()
	var r3: Array = []
	s3.collapsed.connect(func(r): r3.append(r))
	s3.morale = 5.0
	_check(s3.morale_event("sector_lost") and r3 == ["morale"], "morale to zero collapses")
	# Manpower collapse through casualties.
	var s4 := _new()
	var r4: Array = []
	s4.collapsed.connect(func(r): r4.append(r))
	_check(s4.casualties(5000) == 5000 and r4.is_empty(), "1500 men left is fine")
	s4.casualties(1100)
	_check(r4 == ["manpower"], "fewer than 500 men collapses")
	_check(s4.casualties(99999) == s4.cfg.start.manpower - 6100 and s4.manpower == 0, "casualties cannot exceed the men left")


func _test_spending_and_events() -> void:
	var s := _new()
	_check(s.spend({"materials": 100, "powder": 10}) and is_equal_approx(s.materials, 1400.0) and is_equal_approx(s.powder, 2990.0), "affordable cost is paid")
	var before := s.to_dict()
	_check(not s.spend({"materials": 100, "powder": 99999}) and s.to_dict() == before, "an unaffordable cost pays nothing")
	_check(not s.spend({"gold": 1}), "unknown resource refused")
	_check(not s.spend({"morale": 1}), "morale cannot be spent")
	_check(not s.spend({"materials": -50}) and s.materials == before.materials, "negative cost refused")
	_check(s.can_afford({}), "empty cost is affordable")
	_check(s.gain("materials", 50) and is_equal_approx(s.materials, 1450.0), "gain adds")
	_check(not s.gain("materials", -5) and not s.gain("morale", 5), "bad gain refused")

	# Mobilisation.
	var m0 := s.morale
	_check(s.mobilise(1000) == 1000 and s.manpower == 7500 and s.reserve_men == 7000, "mobilise moves men from the reserve")
	_check(is_equal_approx(s.morale, m0 - 10.0), "1000 men cost 10 morale")
	_check(s.mobilise(99999) == 7000 and s.reserve_men == 0, "mobilise is capped by the reserve")
	_check(s.mobilise(10) == 0, "nobody left to mobilise")

	# Events.
	var s2 := _new()
	s2.morale = 50.0
	_check(s2.morale_event("santa_clara_victory") and s2.morale == 65.0, "victory raises morale by 15")
	_check(s2.morale_event("bombardment_day", 3) and s2.morale == 62.0, "an event can repeat")
	_check(not s2.morale_event("nonsense") and s2.morale == 62.0, "unknown event refused")
	s2.morale = 95.0
	s2.morale_event("santa_clara_victory")
	_check(s2.morale == 100.0, "events clamp at 100")


func _test_convoys() -> void:
	var cfg := Stockpile.load_cfg().duplicate(true)
	cfg.convoys = [{"date": "1714-07-14", "food": 1000, "powder": 50, "materials": 10}]
	var s := Stockpile.new(cfg)
	s.begin(GameDate.parse("1714-07-12"))
	var got: Array = []
	s.convoy_arrived.connect(func(c): got.append(c.date))
	var need := s.daily_food_need()
	s.advance_to(GameDate.parse("1714-07-14"))
	_check(got == ["1714-07-14"], "convoy arrives on its date")
	_check(is_equal_approx(s.food, 600000.0 - 2.0 * need + 1000.0), "convoy food added (got %s)" % s.food)
	_check(is_equal_approx(s.powder, 3050.0), "convoy powder added")
	_check(is_equal_approx(s.morale, 70.4 * 0.0 + 70.0 + 0.4 * 2.0 + 3.0), "arrival lifts morale by 3 (got %s)" % s.morale)

	var s2 := Stockpile.new(cfg)
	s2.begin(GameDate.parse("1714-07-12"))
	var lost: Array = []
	s2.convoy_lost.connect(func(c): lost.append(c.date))
	s2.set_route_cut(true)
	s2.advance_to(GameDate.parse("1714-07-14"))
	_check(lost == ["1714-07-14"] and is_equal_approx(s2.powder, 3000.0), "a cut route loses the convoy")


func _test_save() -> void:
	var s := _new()
	_day(s, 5)
	s.spend({"powder": 7})
	s.mobilise(300)
	var d := s.to_dict()
	var r := Stockpile.new()
	_check(r.from_dict(JSON.parse_string(JSON.stringify(d))), "restores from a JSON round trip")
	var same := true
	var rd := r.to_dict()
	for k in d:
		if d[k] is float or d[k] is int:
			same = same and is_equal_approx(float(rd[k]), float(d[k]))   # JSON text trims float digits
		else:
			same = same and rd[k] == d[k]
	_check(same, "restored state equals the saved state")
	var snap := r.to_dict()
	_check(not r.from_dict({"food": 1}), "incomplete data refused")
	var bad := d.duplicate()
	bad.food = -5
	_check(not r.from_dict(bad) and r.to_dict() == snap, "negative stock refused, state kept")
	bad = d.duplicate()
	bad.morale = 500
	_check(not r.from_dict(bad), "morale out of range refused")
	bad = d.duplicate()
	bad.manpower = "many"
	_check(not r.from_dict(bad), "wrong type refused")


func _test_campaign() -> void:
	var dir := "user://test_saves_p5"
	_wipe(dir)
	var camp := Campaign.new(dir)
	camp.start_new()
	var need := camp.resources.daily_food_need()
	_check(camp.resources.food == 600000.0, "first day eats nothing")
	_check(camp.saves.read("auto_day").has("resources"), "autosave holds a resources section")
	camp.clock.set_speed(1)
	camp._physics_process(camp.clock.seconds_per_day + 0.001)
	_check(camp.clock.date() == "1714-07-13" and is_equal_approx(camp.resources.food, 600000.0 - need), "a clock day eats one day")
	var auto := camp.saves.read("auto_day")
	_check(is_equal_approx(float(auto.resources.food), 600000.0 - need), "the day's autosave already includes the day's meal")
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_1"), "manual save")
	camp.resources.spend({"materials": 500})
	camp.clock.set_speed(1)
	camp._physics_process(camp.clock.seconds_per_day * 2.0)
	_check(camp.load_slot("manual_1"), "load")
	_check(is_equal_approx(camp.resources.food, 600000.0 - need) and is_equal_approx(camp.resources.materials, 1520.0), "load restores the stockpile")
	camp.clock.set_speed(1)
	camp._physics_process(camp.clock.seconds_per_day + 0.001)
	_check(is_equal_approx(camp.resources.food, 600000.0 - 2.0 * need), "after loading, the next day eats exactly one day")
	camp.start_new()
	_check(camp.resources.food == 600000.0 and camp.resources.last_day == camp.clock.day, "start_new resets the stockpile")
	camp.free()
	_wipe(dir)


func _test_text() -> void:
	Loc.reload()
	var idx := Loc.index()
	_check(Loc.languages() == ["ca", "en"] and idx.default == "ca", "Catalan is the default of two languages")
	var s := _new()
	var keys := s.text_keys()
	var ca := Loc.table("ca")
	var en := Loc.table("en")
	for k in keys:
		_check(ca.has(k), "ca has key " + k)
		_check(en.has(k), "en has key " + k)
	var ca_keys := ca.keys()
	ca_keys.sort()
	var en_keys := en.keys()
	en_keys.sort()
	_check(ca_keys == en_keys, "ca and en define the same keys")
	for k in ca:
		_check(_placeholders(str(ca[k])) == _placeholders(str(en.get(k, ""))), "same placeholders in both languages: " + k)
		_check(str(ca[k]).strip_edges() != "" and str(en.get(k, "")).strip_edges() != "", "no empty text: " + k)

	_check(Loc.current() == "ca", "default language is Catalan")
	_check(Loc.t("resource.food.name") == "Queviures", "Catalan text")
	_check(Loc.t("shortage.food.low", {"days": 12}) == "Els queviures s'acaben: en queden per 12 dies.", "placeholder filled")
	_check(Loc.set_language("en") and Loc.t("resource.food.name") == "Food", "switch to English")
	_check(not Loc.set_language("xx") and Loc.current() == "en", "unlisted language refused")
	_check(Loc.t("no.such.key") == "no.such.key", "missing key shows the key")
	Loc.language = ""


func _placeholders(text: String) -> Array:
	var out: Array = []
	var rx := RegEx.create_from_string("\\{(\\w+)\\}")
	for m in rx.search_all(text):
		out.append(m.get_string(1))
	out.sort()
	return out


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
