extends SceneTree
## P4: date maths, clock and speed rules, beats, autosaves, manual saves and a save round trip.

var failures: PackedStringArray = []
var _events: Array = []


func _initialize() -> void:
	_test_dates()
	_test_clock()
	_test_campaign_saves()
	if failures.is_empty():
		print("calendar_save_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)


func _test_dates() -> void:
	_check(GameDate.to_days(1970, 1, 1) == 0, "epoch is day 0")
	_check(GameDate.format(GameDate.parse("1714-07-12")) == "1714-07-12", "1714 date round-trips")
	_check(GameDate.parse("1714-08-14") - GameDate.parse("1714-07-12") == 33, "12 Jul to 14 Aug is 33 days")
	_check(GameDate.parse("1714-09-11") - GameDate.parse("1713-07-25") == 413, "siege length 25 Jul 1713 to 11 Sep 1714")
	_check(GameDate.parse("1713-02-30") == -1000000000, "30 Feb is rejected")
	_check(GameDate.parse("1712-02-29") != -1000000000, "1712 is a leap year")
	_check(GameDate.parse("1714-02-29") == -1000000000, "1714 is not a leap year")
	_check(GameDate.parse("nonsense") == -1000000000, "garbage is rejected")
	_check(GameDate.format(GameDate.parse("1714-07-31") + 1) == "1714-08-01", "month rolls over")


func _make_clock() -> GameClock:
	var c := GameClock.new()
	c.setup(GameClock.load_cfg())
	return c


func _test_clock() -> void:
	var c := _make_clock()
	var spd: float = c.seconds_per_day
	_check(c.date() == "1714-07-12" and c.speed == 1, "starts on 12 Jul at 1x")

	# 1x: one day takes seconds_per_day of fixed steps.
	var days_seen := []
	c.day_started.connect(func(_d, date): days_seen.append(date))
	var steps := int(spd * 60.0) + 1   # one extra step absorbs float rounding
	for i in steps:
		c.advance(1.0 / 60.0)
	_check(c.date() == "1714-07-13", "one day of 1x steps moves to 13 Jul (got %s)" % c.date())
	_check(days_seen == ["1714-07-13"], "day_started fired once")

	# Pause stops time; speeds scale it.
	c.set_speed(0)
	c.advance(1000.0)
	_check(c.date() == "1714-07-13", "paused clock does not move")
	_check(c.set_speed(4) and c.speed == 4, "4x accepted")
	_check(not c.set_speed(3), "3x refused")
	c.advance(spd / 4.0)
	_check(c.date() == "1714-07-14", "4x runs a day in a quarter of the time (got %s)" % c.date())
	c.toggle_pause()
	_check(c.is_paused(), "toggle pauses")
	c.toggle_pause()
	_check(c.speed == 4, "toggle resumes at the previous speed")

	# Beats: pending before reached, in date order, with day_started first.
	var c2 := _make_clock()
	_events.clear()
	c2.day_started.connect(func(_d, date): _events.append("day " + date))
	c2.beat_pending.connect(func(b): _events.append("pending " + b.id))
	c2.beat_reached.connect(func(b): _events.append("reached " + b.id))
	c2.begin()
	_check(_events == ["day 1714-07-12", "pending first_parallel", "reached first_parallel"], "begin announces day and its beat: %s" % [_events])
	_events.clear()
	c2.set_speed(4)
	c2.advance(spd * 31.0 / 4.0 + 0.001)   # 12 Jul + 31 days = 12 Aug
	var i_day := _events.find("day 1714-08-12")
	var i_pend := _events.find("pending assault_12_aug")
	var i_reach := _events.find("reached assault_12_aug")
	_check(i_day >= 0 and i_day < i_pend and i_pend < i_reach, "12 Aug: day, then pending, then reached: %s" % [_events.slice(-4)])
	_check(not _events.has("day 1714-08-14"), "13 Aug beat reached but not 14 Aug yet")

	# The calendar ends after the last day and pauses.
	var ended := [0]
	c2.calendar_ended.connect(func(): ended[0] += 1)
	c2.advance(spd * 10.0)
	_check(c2.ended and c2.is_paused() and ended[0] == 1 and c2.date() == "1714-08-14", "ends once on 14 Aug, paused")
	c2.set_speed(1)
	c2.advance(spd * 10.0)
	_check(c2.date() == "1714-08-14" and ended[0] == 1, "ended clock stays put")

	# to_dict / from_dict.
	var c3 := _make_clock()
	c3.set_speed(2)
	c3.advance(spd * 5.3 / 2.0)
	var d := c3.to_dict()
	var c4 := _make_clock()
	_check(c4.from_dict(JSON.parse_string(JSON.stringify(d))), "clock restores from JSON round trip")
	_check(c4.date() == c3.date() and is_equal_approx(c4.day_time, c3.day_time) and c4.speed == 2, "restored clock matches")
	_check(not c4.from_dict({"day": 1}), "incomplete data refused")
	var bad := d.duplicate()
	bad.day = 0
	_check(not c4.from_dict(bad), "out-of-range day refused")


func _test_campaign_saves() -> void:
	var dir := "user://test_saves_p4"
	_wipe(dir)
	var camp := Campaign.new(dir)
	var state := {"gold": 7}   # lambdas copy locals, so the section mutates this dictionary in place
	camp.add_section("test", func(): return state.duplicate(), func(d):
		if not d.has("gold"):
			return false
		state.gold = d.gold
		return true)
	camp.start_new()
	_check(camp.saves.exists("auto_day"), "autosave at the start of the first day")
	_check(not camp.saves.exists("auto_beat"), "no beat autosave for a beat marked autosave:false")

	# Manual saves refused while running, allowed when paused, slot names checked.
	_check(not camp.save_manual("manual_1"), "manual save refused while running")
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_1"), "manual save allowed when paused")
	_check(not camp.save_manual("manual_9"), "unknown slot refused")
	_check(not camp.save_manual("auto_day"), "cannot manually overwrite an autosave slot")

	# Run to the day before the 12 Aug assault, then into it: autosave before the beat.
	camp.clock.set_speed(4)
	camp._physics_process(camp.clock.seconds_per_day * 31.0 / 4.0 + 0.001)
	_check(camp.clock.date() == "1714-08-12", "reached 12 Aug")
	_check(camp.saves.exists("auto_beat"), "auto_beat written for the 12 Aug assault")
	var beat_sections := camp.saves.read("auto_beat")
	_check(beat_sections.calendar.date == "1714-08-12", "auto_beat holds the day of the beat")

	# Round trip: change everything, load manual_1, get the early state back, paused.
	state.gold = 999
	_check(camp.load_slot("manual_1"), "manual_1 loads")
	_check(camp.clock.date() == "1714-07-12" and camp.clock.is_paused(), "calendar restored, game paused")
	_check(int(state.gold) == 7, "other section restored")

	# Loading a damaged slot changes nothing.
	camp.clock.set_speed(2)
	var f := FileAccess.open(dir + "/manual_2.json", FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	_check(not camp.load_slot("manual_2"), "corrupt slot refused")
	_check(not camp.load_slot("manual_3"), "empty slot refused")
	_check(camp.clock.speed == 2, "failed load leaves the game as it was")
	var f2 := FileAccess.open(dir + "/manual_3.json", FileAccess.WRITE)
	f2.store_string(JSON.stringify({"version": 1, "sections": {"calendar": {"day": 1}, "test": {"gold": 1}}}))
	f2.close()
	_check(not camp.load_slot("manual_3") and int(state.gold) == 7 and camp.clock.speed == 2, "unusable section rolls everything back")

	var listed := camp.saves.list()
	var slots := listed.map(func(e): return e.slot)
	_check(slots.has("auto_day") and slots.has("auto_beat") and slots.has("manual_1") and not slots.has("manual_2"), "list shows readable slots only: %s" % [slots])
	camp.free()
	_wipe(dir)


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
