extends SceneTree
## P10: the slice as a whole. Data and keyed text, decrees, the inner-defense helper, win and loss,
## the HUD's orders, restart, saving the outcome, and two scripted playthroughs (a city left alone
## must still reach the 12 August assault; a scripted commander plays the slice to its end).
## It does not tune or measure difficulty: the user judges that by playing.

const DIR := "user://test_saves_scenario"

var failures: PackedStringArray = []


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_test_data()
	_test_text()
	_test_decrees()
	_test_orders()
	_test_outcomes()
	_test_hud()
	_test_hud_density()
	_test_restart_and_save()
	_test_unattended()
	_test_scripted_play()


## The picking test needs a camera inside the running tree, so it runs on the first frame and ends the run.
func _process(_delta: float) -> bool:
	_test_picking()
	if failures.is_empty():
		print("scenario_test: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		quit(1)
	return true


func D(text: String) -> int:
	return GameDate.parse(text)


func _new() -> Array:
	_wipe(DIR)
	var camp := Campaign.new(DIR)
	var scn := Scenario.new(camp)
	scn.start()
	return [camp, scn]


## Runs the clock in hourly steps until `date` starts, the slice ends, or the guard runs out.
## `orders` (optional) is called with (camp, scn, date) at the start of each new day.
func _play(camp: Campaign, scn: Scenario, date: String, orders: Callable = Callable()) -> void:
	var target := D(date)
	var step := camp.clock.seconds_per_day / 24.0
	var seen := -1
	camp.clock.set_speed(1)
	var guard := 40 * 24
	while camp.clock.day < target and not scn.is_over() and guard > 0:
		if camp.clock.day != seen:
			seen = camp.clock.day
			if orders.is_valid():
				orders.call(camp, scn, camp.clock.date())
		camp._physics_process(step)
		guard -= 1


func _test_data() -> void:
	var cfg := Scenario.load_cfg()
	_check(cfg.has("decrees") and cfg.has("resources") and cfg.has("outcome"), "scenario file has its parts")
	_check(Army.load_cfg().sector_x.has(str(cfg.outcome.key_sector)), "the key sector exists")
	var beats := []
	for b in GameClock.load_cfg().beats:
		beats.append(b.id)
	_check(beats.has(str(cfg.outcome.key_battle)), "the key battle is a calendar beat")
	var ids := {}
	for d in cfg.decrees:
		_check(not ids.has(d.id), "decree id unique: " + str(d.id))
		ids[d.id] = true
		_check(d.kind in ["mobilise", "toggle", "grant"], "known decree kind: " + str(d.id))
		if d.has("event"):
			_check(Stockpile.load_cfg().events.has(d.event), "decree event is a morale event: " + str(d.event))
	var pair := _new()
	var camp: Campaign = pair[0]
	_check(camp.resources.food == float(cfg.resources.start.food), "the slice starts with its own food")
	_check(camp.clock.is_paused(), "the slice starts paused")
	_check(camp.clock.date() == "1714-07-12", "the slice starts on 12 July 1714")


func _test_text() -> void:
	Loc.reload()
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var keys := PackedStringArray()
	keys.append_array(Hud.TEXT_KEYS)
	keys.append_array(scn.text_keys())
	keys.append_array(camp.resources.text_keys())
	keys.append_array(camp.forts.text_keys())
	keys.append_array(camp.siege.text_keys())
	keys.append_array(camp.army.text_keys())
	for lang in ["ca", "en"]:
		var table := Loc.table(lang)
		for k in keys:
			_check(table.has(k), "%s has key %s" % [lang, k])
	Loc.language = ""


func _test_decrees() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var st := camp.resources
	var day := camp.clock.day
	_check(scn.decrees.can_enact("nope", day) == "decree_unknown", "unknown decree refused")
	# Rationing: a quarter less food a day and a morale cost, saved with the stock.
	var need := st.daily_food_need()
	_check(scn.enact("rationing") == "", "rationing enacted")
	_check(st.rationed and absf(st.daily_food_need() - need * 0.75) < 0.01, "rationing cuts the daily need")
	var snap := st.to_dict()
	var other := Stockpile.new()
	_check(other.from_dict(JSON.parse_string(JSON.stringify(snap))) and other.rationed, "rationing is saved")
	var m := st.morale
	st.advance_to(day + 1)
	_check(st.morale < m + 0.4 - 0.2, "rationing costs morale each day")
	_check(scn.enact("rationing") == "" and not st.rationed, "a second order ends rationing")
	# Requisition: once.
	var f := st.food
	var mo := st.morale
	_check(scn.enact("requisition") == "" and st.food == f + 70000.0 and st.morale < mo, "requisition gives food for morale")
	_check(scn.enact("requisition") == "decree_used", "requisition only once")
	# Workshops: costs materials, cooldown.
	var mat := st.materials
	var pw := st.powder
	_check(scn.enact("workshops") == "" and st.materials == mat - 120.0 and st.powder == pw + 500.0, "workshops turn materials into powder")
	_check(scn.enact("workshops") == "decree_cooling", "workshops wait their cooldown")
	_check(scn.decrees.cooldown_left("workshops", day) == 10, "cooldown counts days")
	_check(scn.decrees.can_enact("workshops", day + 10) == "", "workshops are ready after the cooldown")
	st.materials = 10.0
	_check(scn.decrees.can_enact("workshops", day + 10) == "decree_cost", "workshops need the materials")
	# Mobilisation.
	var men := st.manpower
	var res := st.reserve_men
	_check(scn.enact("mobilise") == "" and st.manpower == men + 1500 and st.reserve_men == res - 1500, "mobilisation moves men into service")
	st.reserve_men = 0
	_check(scn.enact("mobilise") == "decree_no_men", "nobody left to call up")
	# Saving.
	var d := scn.decrees.to_dict()
	var copy := Decrees.new(st, Scenario.load_cfg().decrees)
	_check(copy.from_dict(JSON.parse_string(JSON.stringify(d))) and JSON.stringify(copy.to_dict()) == JSON.stringify(d), "decrees round-trip")
	_check(not copy.from_dict({"used": {"nope": 1}}), "an unknown decree in a save is refused")


func _test_orders() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var f := camp.forts
	var x := float(camp.army.cfg.sector_x.santa_clara)
	var mat := camp.resources.materials
	_check(Orders.build_behind(f, "retrenchment", x) == "", "a retrenchment is built behind Santa Clara")
	_check(camp.resources.materials < mat, "it cost materials")
	var made := f.active_ids("retrenchment").size() + f.items.size() - 4
	_check(made >= 1, "the item exists")
	_check(camp.army.inner_defenses_at("santa_clara") == 0, "it counts once finished")
	camp.clock.set_speed(1)
	camp._physics_process(camp.clock.seconds_per_day * 4.0)
	_check(camp.army.inner_defenses_at("santa_clara") == 1, "a finished retrenchment helps the sector it stands in")
	# A second one goes beside it, not on top of it.
	_check(Orders.build_behind(f, "retrenchment", x) == "", "a second one fits beside the first")
	camp.resources.materials = 0.0
	_check(Orders.build_behind(f, "retrenchment", x) == "no_materials", "no materials, no work")
	_check(Orders.build_behind(f, "palisade", x) == "unknown_type", "unknown type refused")
	_check(Orders.post_all(camp.army, ["reg_diputacio", "reg_barcelona"], "santa_clara") == "", "squads are posted")
	_check(camp.army.squads.reg_barcelona.post == "santa_clara", "the post is kept")
	_check(Orders.post_all(camp.army, ["reg_diputacio", "nope"], "curtain") == "unknown_squad", "the first refusal is returned")


func _test_outcomes() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var seen: Array = []
	scn.finished.connect(func(o): seen.append(o))
	camp.clock.set_speed(1)
	camp.army.battle_ended.emit({"id": "assault_12_aug", "repelled": ["curtain"], "lost": [], "att_lost": 10, "def_lost": 5})
	_check(not scn.is_over(), "repelling the first assault does not end the slice")
	camp.army.battle_ended.emit({"id": "santa_clara_battle", "repelled": ["santa_clara"], "lost": [], "att_lost": 10, "def_lost": 5})
	_check(scn.result() == "won" and scn.outcome.reason == "santa_clara_held", "holding Santa Clara in the night battle wins")
	_check(camp.clock.is_paused() and seen.size() == 1, "the clock stops and the end is announced once")
	camp.army.battle_ended.emit({"id": "santa_clara_battle", "repelled": [], "lost": ["santa_clara"], "att_lost": 1, "def_lost": 1})
	_check(scn.result() == "won" and seen.size() == 1, "the outcome does not change afterwards")
	_check(scn.enact("rationing") == "game_over", "no orders after the end")
	# Santa Clara lost in the first assault ends it at once.
	pair = _new()
	camp = pair[0]
	scn = pair[1]
	camp.army.lost_sectors.append("santa_clara")
	camp.army.battle_ended.emit({"id": "assault_12_aug", "repelled": [], "lost": ["santa_clara"], "att_lost": 1, "def_lost": 1})
	_check(scn.result() == "lost" and scn.outcome.reason == "santa_clara_lost", "losing Santa Clara loses")
	# Collapse.
	pair = _new()
	camp = pair[0]
	scn = pair[1]
	camp.resources.casualties(999999)
	_check(scn.result() == "lost" and scn.outcome.reason == "collapse_manpower", "too few men loses")
	# The slice cannot end without a verdict.
	pair = _new()
	camp = pair[0]
	scn = pair[1]
	camp.clock.calendar_ended.emit()
	_check(scn.result() == "won" and scn.outcome.reason == "calendar_end", "the end of the calendar with Santa Clara ours is a win")


func _test_picking() -> void:
	var front := FrontMap.load_data()
	var wall_ids := ["llevant", "santa_clara", "curtain", "portal_nou"]
	for id in wall_ids:
		_check(not WorkPicker.footprint(id, front).is_empty(), "footprint exists: " + id)
	_check(WorkPicker.footprint("montjuic", front).is_empty(), "unknown work has no footprint")
	_check(WorkPicker.work_at(Vector2(-190, 50), front) == "santa_clara", "the Santa Clara salient is Santa Clara")
	_check(WorkPicker.work_at(Vector2(-490, 10), front) == "llevant", "Llevant")
	_check(WorkPicker.work_at(Vector2(190, 10), front) == "portal_nou", "Portal Nou")
	_check(WorkPicker.work_at(Vector2(0, -5), front) == "curtain", "the wall between Santa Clara and Portal Nou is the curtain")
	_check(WorkPicker.work_at(Vector2(-340, -5), front) == "", "the wall between Llevant and Santa Clara is no sector")
	_check(WorkPicker.work_at(Vector2(0, 200), front) == "", "open ground is no work")
	_check(WorkPicker.work_at(Vector2(-190, 140), front) == "", "beyond the salient is no work")
	# Every sector the army knows can be clicked.
	for s in Army.load_cfg().sector_x:
		_check(wall_ids.has(s), "sector is clickable: " + s)
	# Screen to ground and back, through the real camera.
	var cam := IsoCamera.new()
	root.add_child(cam)
	cam.setup(IsoCamera.load_cfg(), Rect2(-800, -500, 1500, 1500))
	cam.focus = Vector2(-100, 20)
	cam._refresh()
	var top := float(front.wall.height)
	for case in [[Vector2(-190, 60), "santa_clara"], [Vector2(0, -5), "curtain"], [Vector2(190, 40), "portal_nou"], [Vector2(-490, 40), "llevant"]]:
		var screen := cam.unproject_position(Vector3(case[0].x, top, case[0].y))
		var back = WorkPicker.ground_point(cam, screen, top)
		_check(back != null and back.distance_to(case[0]) < 0.5, "screen position maps back to the ground point " + str(case[0]))
		if back != null:
			_check(WorkPicker.work_at(back, front) == case[1], "clicking the %s on screen picks it" % case[1])
	var pair := _new()
	var hud := Hud.new()
	hud.bind(pair[0], pair[1])
	var seen: Array = []
	hud.work_selected.connect(func(id): seen.append(id))
	var sc := cam.unproject_position(Vector3(-190, top, 60))
	hud.click_map(cam, sc)
	_check(hud._selected_work() == "santa_clara" and seen == ["santa_clara"], "a click on the map selects the work in the list")
	_check(hud._drawer.visible and hud._drawer_pages.works.visible, "a map click opens the Works drawer")
	hud.click_map(cam, cam.unproject_position(Vector3(0, top, 400)))
	_check(hud._selected_work() == "" and seen == ["santa_clara", ""], "a click on bare ground clears the selection")
	hud._on_repair()
	_check(pair[0].forts.job_of("santa_clara").is_empty(), "with nothing selected the buttons do nothing")
	var marker := SelectionMarker.new()
	marker.show_work("curtain")
	_check(marker.visible and marker.mesh != null, "the marker shows the selected work")
	marker.show_work("")
	_check(not marker.visible, "and hides for no selection")
	marker.free()
	hud.free()
	cam.free()


func _test_hud() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var hud := Hud.new()
	hud.bind(camp, scn)
	_check(hud._date.text.contains("1714-07-12"), "the HUD shows the date")
	_check(hud._res_labels.food.text.contains("900,000"), "the HUD shows the food with thousands separators (%s)" % hud._res_labels.food.text)
	_check(not hud._overlay.visible and not hud._banner.visible, "no end screen or battle banner at the start")
	_check(hud._unit_ids.size() == camp.army.squads.size(), "every squad is listed")
	# Works: select Santa Clara and repair it.
	hud._works.select(1)
	hud.refresh()
	hud._on_repair()
	_check(not camp.forts.job_of("santa_clara").is_empty(), "the repair button starts a repair")
	hud._on_repair()
	_check(hud._log.get_parsed_text().contains(Loc.t("refusal.busy")), "a refused order is explained in the log")
	hud._on_build("barricade")
	_check(camp.forts.items.size() == 5, "the build button places a barricade behind the selected work")
	# Units: select two and post them.
	var idx := hud._unit_ids.find("reg_diputacio")
	var idx2 := hud._unit_ids.find("reg_barcelona")
	hud._units.select(idx, false)
	hud._units.select(idx2, false)
	hud._on_post("santa_clara")
	_check(camp.army.squads.reg_diputacio.post == "santa_clara" and camp.army.squads.reg_barcelona.post == "santa_clara", "selected units are posted")
	_check(hud._selected_units().size() == 2, "the selection survives the refresh")
	hud._on_decree("rationing")
	_check(camp.resources.rationed, "a decree button enacts the decree")
	hud._on_raise()
	_check(camp.army.squads.has("raised_1"), "the levy button raises a company")
	# Speed and pause.
	hud._set_speed(4)
	_check(camp.clock.speed == 4, "the speed buttons set the speed")
	hud._set_speed(0)
	hud.save_game()
	_check(camp.saves.exists("manual_1"), "saving works while paused")
	# The end screen.
	camp.army.battle_ended.emit({"id": "santa_clara_battle", "repelled": ["santa_clara"], "lost": [], "att_lost": 1, "def_lost": 1})
	_check(hud._overlay.visible and hud._overlay_title.text == Loc.t("outcome.won"), "the end screen shows the verdict")
	hud._set_speed(2)
	_check(camp.clock.is_paused(), "the speed buttons do nothing after the end")
	hud.restart()
	_check(not hud._overlay.visible and not scn.is_over(), "restart clears the end screen")
	hud.free()


func _test_hud_density() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var hud := Hud.new()
	hud.bind(camp, scn)
	# Nothing selected: no work orders, no posting, no raids, no decrees list.
	_check(not hud._drawer.visible, "the opening map has no drawer")
	_check(hud._res_labels.food.text == "900,000" and hud._res_labels.food.icon != null, "resource strip is icons and values")
	hud._focus_resource("food")
	_check(hud._resource_help.text.contains(Loc.t("resource.food.name")), "keyboard focus exposes resource details")
	hud._focus_resource("")
	_check(hud._selected_work() == "", "no work is selected at the start")
	_check(not hud._work_actions.visible, "Repair, Upgrade and Build are hidden with no work selected")
	_check(not hud._post_box.visible and not hud._sortie_box.visible, "posting and raids are hidden with no squad selected")
	_check(not hud._decrees_panel.visible and hud._decrees_button.text == Loc.t("ui.decrees"), "the decrees list is closed and unmarked at the start")
	hud._works.select(1)
	hud.refresh()
	_check(hud._work_actions.visible, "the work orders show once a work is selected")
	hud._works.deselect_all()
	hud.refresh()
	_check(not hud._work_actions.visible, "and hide again when the selection is cleared")
	# A squad selected: posting shows; a raid shows only against a parallel that exists.
	hud._units.select(hud._unit_ids.find("reg_diputacio"), false)
	hud.refresh()
	_check(hud._post_box.visible, "posting shows with a squad selected")
	_check(not hud._sortie_box.visible, "no raid button while no parallel exists")
	_play(camp, scn, "1714-07-14")
	hud.refresh()
	var first := str(camp.siege.cfg.parallels[0].id)
	_check(hud._sortie_buttons[first].visible and hud._sortie_box.visible, "the raid button appears once its parallel is being dug")
	var last := str(camp.siege.cfg.parallels[camp.siege.cfg.parallels.size() - 1].id)
	_check(not hud._sortie_buttons[last].visible, "a parallel that does not exist yet has no raid button")
	hud._units.deselect_all()
	hud.refresh()
	_check(not hud._post_box.visible and not hud._sortie_box.visible, "posting and raids hide when the squad is deselected")
	# The decrees list: one button, a marker for a newly usable decree, cleared on opening.
	hud._decree_new["rationing"] = true
	hud.refresh()
	_check(hud._decrees_button.text == Loc.t("ui.decrees_new"), "a newly usable decree marks the Decrees button")
	hud._toggle_drawer("decrees")
	_check(hud._decrees_panel.visible and hud._decree_new.is_empty() and hud._decrees_button.text == Loc.t("ui.decrees"), "opening the list shows it and clears the marker")
	hud._toggle_drawer("decrees")
	_check(not hud._decrees_panel.visible, "the Decrees button closes the list again")
	# Switching tabs replaces the current contents and shows the log on demand.
	hud._toggle_drawer("units")
	hud._toggle_drawer("log")
	_check(hud._drawer_pages.log.visible and not hud._drawer_pages.units.visible, "events replace squads in a single drawer")
	hud._close_drawer()
	_check(not hud._drawer.visible, "close brings the map back")
	camp.resources.food = 1
	camp.resources.powder = 0
	camp.forts.damage("santa_clara", camp.forts.max_hp("santa_clara"))
	camp.army.start_battle({"id": "assault_12_aug", "date": "1714-08-12", "night": false,
		"columns": [{"target": "santa_clara", "men": 600, "breached": true}]})
	hud.refresh()
	_check(hud._banner.visible and hud._shortage_alert.visible and hud._breach_alert.visible and hud._assault_alert.visible,
		"shortages, breaches and assaults are discoverable with the drawer closed")
	hud._assault_alert.pressed.emit()
	_check(hud._drawer_pages.enemy.visible and hud._battle_detail.visible, "assault opens Enemy details")
	hud._breach_alert.pressed.emit()
	_check(hud._drawer_pages.works.visible and hud._selected_work() == "santa_clara", "breach opens and selects the affected work")
	# One menu for Save and Load.
	hud._set_speed(0)
	hud._on_menu(Hud.MENU_SAVE)
	_check(camp.saves.exists("manual_1"), "the menu's Save entry saves the game")
	hud._on_menu(Hud.MENU_LOAD)
	_check(hud._log.get_parsed_text().contains(Loc.t("ui.loaded")), "the menu's Load entry loads it")
	hud.free()


func _test_restart_and_save() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_1"), "a save while playing")
	camp.clock.set_speed(1)
	camp.army.lost_sectors.append("santa_clara")
	camp.army.battle_ended.emit({"id": "santa_clara_battle", "repelled": [], "lost": ["santa_clara"], "att_lost": 1, "def_lost": 1})
	_check(scn.result() == "lost", "ended")
	camp.clock.set_speed(0)
	_check(camp.save_manual("manual_2"), "the verdict is saved")
	_check(camp.load_slot("manual_1") and not scn.is_over(), "loading an earlier save resumes the slice")
	_check(camp.load_slot("manual_2") and scn.result() == "lost", "loading the later save brings the verdict back")
	scn.restart()
	_check(not scn.is_over() and camp.clock.date() == "1714-07-12" and camp.army.lost_sectors.is_empty(), "restart returns to 12 July")
	_check(camp.resources.food == float(Scenario.load_cfg().resources.start.food), "restart restores the start stores")
	_check(scn.decrees.used.is_empty(), "restart clears the decrees")
	# A broken scenario section is refused and changes nothing.
	var snap := camp.snapshot()
	snap.scenario = {"outcome": {"result": "maybe", "reason": "x", "date": "y"}}
	camp.saves.write("manual_3", snap, "bad")
	_check(not camp.load_slot("manual_3"), "a broken scenario section refuses the load")
	_check(camp.clock.date() == "1714-07-12", "and changes nothing")


## The balance gap P8 left: a city that does nothing about its food must still reach the assault.
func _test_unattended() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	_play(camp, scn, "1714-08-12")
	_check(camp.clock.date() == "1714-08-12" and not scn.is_over(), "a city left alone reaches 12 August (ended: %s)" % [scn.outcome])
	_play(camp, scn, "1714-08-15")
	_check(scn.is_over(), "the slice always reaches a verdict (date %s)" % camp.clock.date())


## A scripted commander: repairs, inner defenses, postings, one raid and the food decrees.
func _scripted(camp: Campaign, scn: Scenario, date: String) -> void:
	var f := camp.forts
	var a := camp.army
	match date:
		"1714-07-12":
			f.repair("santa_clara")
			f.repair("curtain")
			Orders.build_behind(f, "traverse", float(a.cfg.sector_x.santa_clara))
			Orders.build_behind(f, "retrenchment", float(a.cfg.sector_x.curtain))
		"1714-07-14":
			f.repair("llevant")
			f.repair("portal_nou")
			Orders.build_behind(f, "traverse", float(a.cfg.sector_x.portal_nou))
		"1714-07-18":
			Orders.sortie(a, ["cav_sant_miquel", "cav_la_fe"], "second")
		"1714-07-20":
			f.upgrade("santa_clara")
		"1714-07-28":
			Orders.sortie(a, ["reg_santa_eulalia"], "third")
		"1714-08-01":
			scn.enact("requisition")
		"1714-08-04":
			scn.enact("workshops")
			scn.enact("rationing")
		"1714-08-11":
			Orders.post_all(a, ["reg_diputacio"], "portal_nou")
			Orders.post_all(a, ["reg_barcelona"], "curtain")
			Orders.post_all(a, ["reg_santa_eulalia", "cor_concepcio"], "santa_clara")
		"1714-08-13":
			Orders.post_all(a, ["reg_diputacio", "reg_barcelona", "reg_santa_eulalia", "cor_concepcio", "cor_merce"], "santa_clara")
	for id in f.items:
		if f.is_breached(id) and f.job_of(id).is_empty():
			f.repair(id)


func _test_scripted_play() -> void:
	var pair := _new()
	var camp: Campaign = pair[0]
	var scn: Scenario = pair[1]
	var ended: Array = []
	camp.army.battle_ended.connect(func(r): ended.append(r.id))
	_play(camp, scn, "1714-08-15", _scripted)
	_check(ended.has("assault_12_aug") and ended.has("santa_clara_battle"), "both assaults were fought (%s)" % [ended])
	_check(scn.is_over(), "the slice reached its end (date %s)" % camp.clock.date())
	_check(scn.result() == "won", "the scripted commander holds Santa Clara (outcome %s, lost %s)" % [scn.outcome, camp.army.lost_sectors])
	scn.restart()
	_check(not scn.is_over() and camp.clock.date() == "1714-07-12", "and the slice can be started again")


func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for file in d.get_files():
		d.remove(file)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)
