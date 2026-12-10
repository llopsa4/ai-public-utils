extends SceneTree
## P6: placement, cost, labour, damage, repair, upgrade rules, saving and keyed text of the works.

var failures: PackedStringArray = []
var _events: Array = []


func _initialize() -> void:
	_test_data()
	_test_start()
	_test_placement()
	_test_costs_and_labour()
	_test_building_days()
	_test_damage()
	_test_repair()
	_test_upgrade()
	_test_demolish()
	_test_save()
	_test_campaign()
	_test_text()
	if failures.is_empty():
		print("structures_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func _new() -> Fortifications:
	var s := Stockpile.new()
	s.begin(GameDate.parse("1714-07-12"))
	var f := Fortifications.new(s)
	f.begin(s.last_day)
	return f


func _day(f: Fortifications, n: int = 1) -> void:
	f.advance_to(f.last_day + n)


func _test_data() -> void:
	var cfg := Fortifications.load_cfg()
	var front := FrontMap.load_data()
	var ids := []
	for w in cfg.works:
		ids.append(w.id)
		_check(cfg.types.has(w.type) and cfg.types[w.type].kind == "work", "work %s has a work type" % w.id)
	var bastion_ids := []
	for b in front.bastions:
		bastion_ids.append(b.id)
	for b in bastion_ids:
		_check(ids.has(b), "front bastion %s is a work" % b)
	_check(ids.has("curtain"), "the curtain is a work")
	for t in cfg.types:
		var prev := 0.0
		for lv in cfg.types[t].levels:
			_check(float(lv.max_hp) >= prev, "levels of %s never lose hit points" % t)
			prev = float(lv.max_hp)
		_check(cfg.types[t].has("repair"), "%s can be repaired" % t)


func _test_start() -> void:
	var f := _new()
	_check(f.items.size() == 4 and f.has_item("santa_clara"), "the four works exist at the start")
	_check(is_equal_approx(f.hp("santa_clara"), 700.0) and f.max_hp("santa_clara") == 1000.0, "Santa Clara starts weaker (70%)")
	_check(is_equal_approx(f.hp_frac("curtain"), 0.8), "the curtain starts at 80%")
	_check(f.active_ids("bastion").size() == 3 and f.active_ids().size() == 4, "all works are active")
	_check(f.free_labour() == 6500, "all fit men are free at first")
	var idle := Fortifications.new(Stockpile.new())
	_check(idle.place("barricade", Vector2i(0, -10)) == "", "nothing is placed before begin()")


func _test_placement() -> void:
	var f := _new()
	_check(f.cell_of(Vector2(12, -33)) == Vector2i(2, -7), "cell_of floors toward minus infinity")
	_check(f.can_place("traverse", Vector2i(0, -10)) == "", "a traverse fits behind the curtain")
	_check(f.can_place("nope", Vector2i(0, -10)) == "unknown_type", "unknown type refused")
	_check(f.can_place("bastion", Vector2i(0, -10)) == "not_buildable", "works cannot be built")
	_check(f.can_place("barricade", Vector2i(0, 0)) == "outside_zone", "the wall side of the zone is closed")
	_check(f.can_place("barricade", Vector2i(0, -4)) == "outside_zone", "closer than z = -20 is closed (row -4 ends at -15)")
	_check(f.can_place("barricade", Vector2i(0, -5)) == "", "the first allowed row is z -25..-20")
	_check(f.can_place("barricade", Vector2i(0, -31)) == "outside_zone", "beyond z = -150 is closed")
	_check(f.can_place("barricade", Vector2i(-121, -10)) == "outside_zone", "west of the sea edge is closed")
	_check(f.can_place("traverse", Vector2i(95, -10)) == "outside_zone", "a long piece must fit wholly inside (x to 480)")
	_check(f.can_place("traverse", Vector2i(92, -10)) == "", "the last fitting position at the east edge")
	_check(f.can_place("traverse", Vector2i(0, -10), 1) == "", "rotated piece fits")
	_check(f.cells_of("traverse", Vector2i(0, 0), 1).size() == 4 and f.cells_of("traverse", Vector2i(0, 0), 1)[3] == Vector2i(0, 3), "rotation turns the footprint")
	# The Santa Clara convent covers x -220..-160, z -95..-55.
	_check(f.can_place("barricade", Vector2i(-40, -17)) == "blocked_landmark", "a landmark blocks building")
	_check(f.can_place("barricade", Vector2i(-45, -17)) == "", "beside the landmark is free")
	var id := f.place("barricade", Vector2i(0, -10))
	_check(id == "s1" and f.has_item(id), "place returns the id")
	_check(f.can_place("barricade", Vector2i(0, -10)) == "occupied", "same cell is occupied")
	_check(f.can_place("traverse", Vector2i(-3, -10)) == "occupied", "an overlapping footprint is occupied")
	_check(f.can_place("traverse", Vector2i(1, -10)) == "", "the next cell is free")
	_check(f.place("barricade", Vector2i(0, -10)) == "", "place refuses an occupied cell")
	_check(f.place("barricade", Vector2i(1, -10)) == "s2", "ids count up")


func _test_costs_and_labour() -> void:
	var f := _new()
	var m0 := f.stock.materials
	var id := f.place("traverse", Vector2i(0, -10))
	_check(is_equal_approx(f.stock.materials, m0 - 60.0), "the traverse costs 60 materials up front")
	_check(f.reserved_labour() == 40 and f.free_labour() == 6460, "building commits 40 men")
	_check(f.stock.manpower == 6500, "labour is committed, not spent")
	_check(not f.is_active(id), "unfinished work is not active")

	f.stock.materials = 5.0
	_check(f.can_place("barricade", Vector2i(10, -10)) == "no_materials", "refused without materials")
	f.stock.materials = 1000.0
	f.stock.manpower = 45
	_check(f.can_place("barricade", Vector2i(10, -10)) == "no_labour", "refused without free labour (45 men, 40 busy)")
	_check(f.place("barricade", Vector2i(10, -10)) == "", "place also refuses it")
	f.stock.manpower = 50
	_check(f.place("barricade", Vector2i(10, -10)) != "", "10 free men are enough for a barricade")
	_check(f.free_labour() == 0, "no free men left")


func _test_building_days() -> void:
	var f := _new()
	var id := f.place("traverse", Vector2i(0, -10))
	_events.clear()
	f.job_done.connect(func(i, k): _events.append([i, k]))
	_day(f, 2)
	_check(not f.is_active(id) and _events.is_empty(), "a 3-day build is not done after 2 days")
	_day(f)
	_check(f.is_active(id) and _events == [[id, "build"]], "done on the 3rd day, with one signal")
	_check(f.reserved_labour() == 0, "labour comes back when the job ends")
	_check(f.hp(id) == 400.0, "built at full hit points")
	var b := f.place("barricade", Vector2i(10, -10))
	_day(f)
	_check(f.is_active(b), "a 1-day barricade is done the next day")


func _test_damage() -> void:
	var f := _new()
	var id := f.place("barricade", Vector2i(0, -10))
	_day(f)
	_events.clear()
	f.destroyed.connect(func(i): _events.append(["destroyed", i]))
	f.breached.connect(func(i): _events.append(["breached", i]))
	_check(f.damage(id, 100.0) == 100.0 and f.hp(id) == 50.0, "damage lowers hit points")
	_check(f.damage("santa_clara", 0.0) == 0.0 and f.damage("santa_clara", -5.0) == 0.0 and f.damage("nope", 5.0) == 0.0, "no-op damage")
	_check(f.damage("santa_clara", 5000.0) == 700.0, "damage is capped at the hit points left")
	_check(f.is_breached("santa_clara") and not f.is_active("santa_clara"), "a work at 0 is breached and not active")
	_check(f.has_item("santa_clara") and _events == [["breached", "santa_clara"]], "a breached work stays, one signal")
	f.damage("santa_clara", 10.0)
	_check(_events.size() == 1, "no second breach signal")
	_check(f.damage(id, 500.0) == 50.0 and not f.has_item(id) and _events[1] == ["destroyed", id], "an inner defense at 0 is destroyed")

	# Destroying a piece under construction frees its labour.
	var g := _new()
	var t := g.place("traverse", Vector2i(0, -10))
	_check(g.reserved_labour() == 40, "labour committed")
	g.damage(t, 9999.0)
	_check(g.reserved_labour() == 0 and not g.has_item(t), "a destroyed unfinished piece releases its men")
	_check(g.can_place("traverse", Vector2i(0, -10)) == "", "and its cells")


func _test_repair() -> void:
	var f := _new()
	var m0 := f.stock.materials
	_check(f.repair("nope") == "unknown", "repair of nothing")
	_check(f.repair("portal_nou", 0.0) == "", "default repairs everything missing (150 hp)")
	# 150 missing at 0.25 per hp = 37.5 -> 38 materials; 150 / 60 per day = 3 days; 80 men.
	_check(is_equal_approx(f.stock.materials, m0 - 38.0), "repair cost rounds up (38)")
	_check(f.reserved_labour() == 80, "repair commits 80 men")
	_check(f.repair("portal_nou") == "busy", "one job at a time")
	_check(f.upgrade("portal_nou") == "busy", "no upgrade during a repair")
	_day(f, 2)
	_check(is_equal_approx(f.hp("portal_nou"), 850.0), "nothing is restored before the end")
	_day(f)
	_check(is_equal_approx(f.hp("portal_nou"), 1000.0) and f.reserved_labour() == 0, "full repair after 3 days")
	_check(f.repair("portal_nou") == "intact", "nothing to repair")

	# Partial repair, capped by what is missing; damage during the job is kept.
	var g := _new()
	_check(g.repair("santa_clara", 100.0) == "", "partial repair of 100")
	g.damage("santa_clara", 200.0)
	_day(g, 2)
	_check(is_equal_approx(g.hp("santa_clara"), 600.0), "100 restored on top of the damage taken meanwhile (700-200+100)")
	_check(g.repair("santa_clara", 99999.0) == "", "an oversized amount is capped at the missing hp")
	_check(g.job_of("santa_clara").hp == 400.0, "missing hp was 400")

	# A breach can be repaired.
	var h := _new()
	h.damage("curtain", 99999.0)
	_check(h.repair("curtain", 120.0) == "" and h.job_of("curtain").days_left == 2, "a breached work can be repaired (120 hp = 2 days)")
	_day(h, 2)
	_check(h.is_active("curtain") and not h.is_breached("curtain"), "after repair the breach is closed")

	# Resource limits.
	var k := _new()
	k.stock.materials = 10.0
	_check(k.repair("curtain") == "no_materials" and k.reserved_labour() == 0, "no materials, nothing reserved")
	k.stock.materials = 500.0
	k.stock.manpower = 50
	_check(k.repair("curtain") == "no_labour" and is_equal_approx(k.stock.materials, 500.0), "no labour, nothing paid")
	var barr := _new()
	var b := barr.place("barricade", Vector2i(0, -10))
	_check(barr.repair(b) == "unfinished", "cannot repair what is still being built")


func _test_upgrade() -> void:
	var f := _new()
	var m0 := f.stock.materials
	_check(f.upgrade("santa_clara") == "", "stone-facing starts")
	_check(is_equal_approx(f.stock.materials, m0 - 400.0) and f.reserved_labour() == 150, "400 materials and 150 men")
	_day(f, 7)
	_check(int(f.items.santa_clara.level) == 1, "8 days, not 7")
	_day(f)
	_check(int(f.items.santa_clara.level) == 2 and f.max_hp("santa_clara") == 1500.0, "level 2 has 1500 max hp")
	_check(is_equal_approx(f.hp("santa_clara"), 1200.0), "the new masonry adds its 500 hp to the 700 left")
	_check(f.flags("santa_clara").is_empty(), "no countermine yet")
	_check(f.upgrade("santa_clara") == "", "level 3 starts")
	_day(f, 6)
	_check(int(f.items.santa_clara.level) == 3 and "countermine" in f.flags("santa_clara"), "level 3 grants the countermine flag")
	_check(f.upgrade("santa_clara") == "max_level", "no level 4")
	_check(f.upgrade("barricade_none") == "unknown", "unknown id")

	f.damage("llevant", 99999.0)
	_check(f.upgrade("llevant") == "breached", "a breached work must be repaired first")
	var g := _new()
	var t := g.place("traverse", Vector2i(0, -10))
	_check(g.upgrade(t) == "unfinished", "cannot upgrade unfinished work")
	_day(g, 3)
	_check(g.upgrade(t) == "" and g.upgrade(t) == "busy", "traverse upgrade starts once")
	_day(g, 2)
	_check(int(g.items[t].level) == 2 and g.max_hp(t) == 650.0 and g.hp(t) == 650.0, "revetted traverse: 650 hp")
	var poor := _new()
	poor.stock.materials = 100.0
	_check(poor.upgrade("curtain") == "no_materials", "upgrade needs materials")


func _test_demolish() -> void:
	var f := _new()
	var id := f.place("traverse", Vector2i(0, -10))
	var m := f.stock.materials
	_check(f.demolish("curtain") == "not_demolishable", "walls cannot be demolished")
	_check(f.demolish("nope") == "unknown", "unknown id")
	_check(f.demolish(id) == "" and not f.has_item(id), "an unfinished piece can be taken down")
	_check(f.stock.materials == m and f.reserved_labour() == 0, "no refund before it is built, men released")
	var b := f.place("traverse", Vector2i(0, -10))
	_day(f, 3)
	f.upgrade(b)
	_day(f, 2)
	m = f.stock.materials
	f.demolish(b)
	_check(f.stock.materials == m + 50.0, "refund is half of the 60 + 40 materials spent")


func _test_save() -> void:
	var f := _new()
	var t := f.place("traverse", Vector2i(3, -12), 1)
	_day(f, 2)
	f.damage("curtain", 50.0)
	f.repair("santa_clara", 120.0)
	var snap := JSON.parse_string(JSON.stringify(f.to_dict())) as Dictionary   # through real JSON, like a file
	var g := _new()
	_check(g.from_dict(snap), "a snapshot restores")
	_check(g.to_dict() == f.to_dict(), "and equals the original")
	_check(g.items[t].cell == [3, -12] and int(g.items[t].rot) == 1 and g.job_of(t).days_left == 1, "cells, rotation and jobs survive")
	_check(g.reserved_labour() == f.reserved_labour(), "reserved labour survives")
	_day(g)
	_day(f)
	_check(g.to_dict() == f.to_dict(), "the restored copy plays on identically")
	_check(g.place("barricade", Vector2i(3, -12)) == "", "cells stay occupied after loading (traverse rotated)")
	_check(g.place("barricade", Vector2i(10, -10)) == "s2", "the id counter survives")

	var before := g.to_dict()
	var bad: Array = []
	var a := snap.duplicate(true)
	a.items[t].type = "ghost"
	bad.append(a)
	a = snap.duplicate(true)
	a.items.curtain.hp = 99999
	bad.append(a)
	a = snap.duplicate(true)
	a.items[t].cell = null
	bad.append(a)
	a = snap.duplicate(true)
	a.items.curtain.level = 9
	bad.append(a)
	a = snap.duplicate(true)
	a.items.curtain.job = {"kind": "dance", "days_left": 1, "labour": 1, "hp": 0}
	bad.append(a)
	a = snap.duplicate(true)
	a.erase("next_id")
	bad.append(a)
	bad.append({})
	for d in bad:
		_check(not g.from_dict(d) and g.to_dict() == before, "an unusable snapshot changes nothing")


func _test_campaign() -> void:
	var dir := "user://p6_test_saves"
	_wipe(dir)
	var camp := Campaign.new(dir)
	camp.start_new()
	camp.forts.place("traverse", Vector2i(0, -10))
	camp.forts.damage("curtain", 100.0)
	_check(camp.snapshot().has("structures"), "the campaign saves a structures section")
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_1"), "manual save while paused")
	var hp_saved := camp.forts.hp("curtain")
	camp.forts.damage("curtain", 300.0)
	camp.forts.demolish("s1")
	_check(camp.load_slot("manual_1"), "load restores every section")
	_check(camp.forts.has_item("s1") and is_equal_approx(camp.forts.hp("curtain"), hp_saved), "works and pieces are back")
	camp.free()
	# Days reach the works through the clock.
	var c2 := Campaign.new(dir)
	c2.start_new()
	var id := c2.forts.place("barricade", Vector2i(0, -10))
	c2.clock.set_speed(1)
	c2._physics_process(c2.clock.seconds_per_day + 0.001)
	_check(c2.clock.date() == "1714-07-13" and c2.forts.is_active(id), "a clock day finishes the 1-day barricade")
	_check(c2.saves.read("auto_day").has("structures"), "the day's autosave holds a structures section")
	c2.free()
	_wipe(dir)


func _test_text() -> void:
	Loc.reload()
	var f := _new()
	var ca := Loc.table("ca")
	var en := Loc.table("en")
	for k in f.text_keys():
		_check(ca.has(k), "ca has key " + k)
		_check(en.has(k), "en has key " + k)
	var ca_keys := ca.keys()
	ca_keys.sort()
	var en_keys := en.keys()
	en_keys.sort()
	_check(ca_keys == en_keys, "ca and en define the same keys")
	_check(Loc.t("refusal.no_materials") == "No hi ha prou materials.", "Catalan refusal text")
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
