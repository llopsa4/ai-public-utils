class_name Hud
extends CanvasLayer
## The slice's interface (PLAN P10, DESIGN §1, §11, §12): date and speed bar, the five resources, the
## works with repair, upgrade and inner defenses, the squads with posts, night raids and levies, the
## decrees, an event log, the siege's progress, the state of an assault, and the end screen with
## restart. Built in code so it needs no scene editing. Every shown string comes from Loc by key
## (DESIGN §14). It reads the systems through the Campaign and the Scenario and sends orders back
## through their own functions; a refused order is explained in the log.

## Keys the HUD itself uses (the tests check each exists in every language).
const TEXT_KEYS := [
	"ui.date", "ui.speed.0", "ui.speed.1", "ui.speed.2", "ui.speed.4",
	"ui.food", "ui.amount", "ui.manpower", "ui.morale", "ui.save", "ui.load",
	"ui.saved", "ui.save_paused", "ui.loaded", "ui.no_save",
	"ui.works", "ui.units", "ui.enemy", "ui.decrees", "ui.log",
	"ui.repair", "ui.upgrade", "ui.build", "ui.build_hint", "ui.work.row", "ui.work.detail", "ui.work.job",
	"ui.work.breached", "ui.raise", "ui.raised", "ui.post_hint", "ui.sortie_hint",
	"ui.unit.row", "ui.unit.row.sortie", "ui.unit.row.routed", "ui.unit.detail", "ui.unit.none",
	"ui.unit.many", "ui.siege.parallel", "ui.siege.done", "ui.siege.wrecked", "ui.siege.battery",
	"ui.siege.firing", "ui.siege.silent", "ui.siege.next", "ui.battle.pending", "ui.battle.row",
	"ui.battle.held", "ui.battle.broken", "ui.battle.reserve", "ui.decree.on", "ui.decree.off",
	"ui.decree.used", "ui.decree.cooling", "ui.restart", "ui.load_auto", "ui.no_autosave",
	"ui.menu", "ui.decrees_new", "ui.log_more", "ui.log_less",
	"sector.llevant", "sector.santa_clara", "sector.curtain", "sector.portal_nou",
]

## The work selected in the list or by clicking on the map ("" for none).
signal work_selected(id: String)

const REFRESH_SECONDS := 0.25
const LOG_LINES := 200
## Height of the event log panel, collapsed to the last few lines or expanded (DESIGN §20 density pass).
const LOG_COLLAPSED := 84.0
const LOG_EXPANDED := 260.0
const MENU_SAVE := 0
const MENU_LOAD := 1
const MENU_LOAD_AUTO := 2

var campaign: Campaign
var scenario: Scenario
var front: Dictionary = {}

var _acc: float = 0.0
var _root: Control
var _date: Label
var _speed_buttons: Dictionary = {}    ## speed -> Button
var _res_labels: Dictionary = {}       ## resource id -> Label
var _works: ItemList
var _work_ids: Array = []
var _work_detail: Label
var _enemy: Label
var _units: ItemList
var _unit_ids: Array = []
var _unit_rows: String = ""
var _unit_detail: Label
var _decree_buttons: Dictionary = {}   ## decree id -> Button
var _log: RichTextLabel
var _log_expanded: bool = false
var _log_toggle: Button
var _menu: MenuButton
var _decrees_button: Button
var _decrees_panel: PanelContainer
var _decree_known: Dictionary = {}     ## decree id -> true once seen usable
var _decree_new: Dictionary = {}       ## decrees that became usable since the list was last opened
var _decrees_primed: bool = false
var _left: PanelContainer
var _right: PanelContainer
var _bottom: PanelContainer
var _work_actions: Control             ## Repair, Upgrade and Build: only with a work selected
var _post_box: Control                 ## posting buttons: only with a squad selected
var _sortie_box: Control               ## night raids: only with a squad selected and a parallel dug
var _sortie_buttons: Dictionary = {}   ## parallel id -> Button
var _banner: PanelContainer
var _banner_label: Label
var _overlay: Control
var _overlay_title: Label
var _overlay_reason: Label


func bind(the_campaign: Campaign, the_scenario: Scenario) -> void:
	campaign = the_campaign
	scenario = the_scenario
	front = FrontMap.load_data()
	_build()
	_connect()
	refresh()
	work_selected.emit(_selected_work())


func _process(delta: float) -> void:
	if campaign == null:
		return
	_acc += delta
	if _acc >= REFRESH_SECONDS:
		_acc = 0.0
		refresh()


func _unhandled_input(event: InputEvent) -> void:
	if campaign == null or not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			click_map(cam, mb.position)


## A left click on the 3D view: selects the work under it, or clears the selection on bare ground.
## Points are taken on the wall-top plane, where the player sees the rampart they click.
func click_map(cam: Camera3D, screen_pos: Vector2) -> void:
	var p = WorkPicker.ground_point(cam, screen_pos, float(front.wall.height))
	select_work("" if p == null else WorkPicker.work_at(p, front))


## Selects a work in the list (and on the map); "" clears the selection.
func select_work(id: String) -> void:
	var i := _work_ids.find(id)
	if i < 0:
		_works.deselect_all()
	else:
		_works.select(i)
	work_selected.emit(_selected_work())
	refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if campaign == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_SPACE:
			campaign.clock.toggle_pause()
			refresh()
		KEY_F5:
			save_game()
		KEY_F9:
			load_game()


# --- building ------------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 14
	_root.theme = theme
	add_child(_root)
	_build_top()
	_build_left()
	_build_right()
	_build_bottom()
	_build_banner()
	_build_overlay()
	_layout()


func _panel(l: float, t: float, r: float, b: float, al: float, at: float, ar: float, ab: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.anchor_left = al
	p.anchor_top = at
	p.anchor_right = ar
	p.anchor_bottom = ab
	p.offset_left = l
	p.offset_top = t
	p.offset_right = r
	p.offset_bottom = b
	_root.add_child(p)
	return p


func _label(text: String = "") -> Label:
	var l := Label.new()
	l.text = text
	return l


func _button(text: String, handler: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(handler)
	return b


func _build_top() -> void:
	var p := _panel(0, 0, 0, 40, 0, 0, 1, 0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	_date = _label()
	_date.custom_minimum_size = Vector2(150, 0)
	h.add_child(_date)
	var group := ButtonGroup.new()
	for s in campaign.clock.speeds:
		var b := Button.new()
		b.text = Loc.t("ui.speed.%d" % s)
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(_set_speed.bind(int(s)))
		h.add_child(b)
		_speed_buttons[int(s)] = b
	for r in Stockpile.RESOURCES:
		var l := _label()
		h.add_child(l)
		_res_labels[r] = l
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)
	_decrees_button = _button(Loc.t("ui.decrees"), _toggle_decrees)
	h.add_child(_decrees_button)
	_menu = MenuButton.new()
	_menu.text = Loc.t("ui.menu")
	_menu.tooltip_text = "F5 / F9"
	var popup := _menu.get_popup()
	popup.add_item(Loc.t("ui.save"), MENU_SAVE)
	popup.add_item(Loc.t("ui.load"), MENU_LOAD)
	popup.add_item(Loc.t("ui.load_auto"), MENU_LOAD_AUTO)
	popup.id_pressed.connect(_on_menu)
	h.add_child(_menu)


func _build_left() -> void:
	var p := _panel(8, 48, 340, -156, 0, 0, 0, 1)
	_left = p
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label(Loc.t("ui.works")))
	_works = ItemList.new()
	_works.custom_minimum_size = Vector2(0, 112)
	_works.item_selected.connect(func(_i): work_selected.emit(_selected_work()); refresh())
	v.add_child(_works)
	for w in campaign.forts.cfg.works:
		_work_ids.append(str(w.id))
		_works.add_item("")
	_work_detail = _label()
	_work_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_work_detail.custom_minimum_size = Vector2(0, 80)
	v.add_child(_work_detail)
	var actions := VBoxContainer.new()
	_work_actions = actions
	v.add_child(actions)
	var row := HFlowContainer.new()
	row.add_child(_button(Loc.t("ui.repair"), _on_repair))
	row.add_child(_button(Loc.t("ui.upgrade"), _on_upgrade))
	actions.add_child(row)
	var build := HFlowContainer.new()
	build.tooltip_text = Loc.t("ui.build_hint")
	for t in campaign.forts.cfg.types:
		if campaign.forts.type_def(t).kind == "inner":
			var bb := _button(Loc.t("ui.build", {"name": Loc.t("structure.%s.name" % t)}), _on_build.bind(str(t)))
			bb.tooltip_text = Loc.t("ui.build_hint")
			build.add_child(bb)
	actions.add_child(build)
	v.add_child(HSeparator.new())
	v.add_child(_label(Loc.t("ui.enemy")))
	_enemy = _label()
	_enemy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_enemy)


func _build_right() -> void:
	var p := _panel(-430, 48, -8, -156, 1, 0, 1, 1)
	_right = p
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(_label(Loc.t("ui.units")))
	_units = ItemList.new()
	_units.select_mode = ItemList.SELECT_MULTI
	_units.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_units.multi_selected.connect(func(_i, _s): _show_unit_detail(); _refresh_actions())
	v.add_child(_units)
	_unit_detail = _label()
	_unit_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unit_detail.custom_minimum_size = Vector2(0, 64)
	v.add_child(_unit_detail)
	var posts := HFlowContainer.new()
	posts.tooltip_text = Loc.t("ui.post_hint")
	_post_box = posts
	for s in campaign.army.sectors():
		var pb := _button(Loc.t("sector." + str(s)), _on_post.bind(str(s)))
		pb.tooltip_text = Loc.t("ui.post_hint")
		posts.add_child(pb)
	var rb := _button(Loc.t("post.reserve"), _on_post.bind(Army.RESERVE))
	rb.tooltip_text = Loc.t("ui.post_hint")
	posts.add_child(rb)
	v.add_child(posts)
	var raids := HFlowContainer.new()
	raids.tooltip_text = Loc.t("ui.sortie_hint")
	_sortie_box = raids
	for pl in campaign.siege.cfg.parallels:
		var sb := _button(Loc.t("siege.parallel." + str(pl.id)), _on_sortie.bind(str(pl.id)))
		sb.tooltip_text = Loc.t("ui.sortie_hint")
		raids.add_child(sb)
		_sortie_buttons[str(pl.id)] = sb
	v.add_child(raids)
	var raise := HFlowContainer.new()
	raise.add_child(_button(Loc.t("ui.raise"), _on_raise))
	v.add_child(raise)


func _build_bottom() -> void:
	_bottom = _panel(8, -148, -8, -8, 0, 1, 1, 1)
	var v := VBoxContainer.new()
	_bottom.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _label(Loc.t("ui.log"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_log_toggle = _button(Loc.t("ui.log_more"), _toggle_log)
	head.add_child(_log_toggle)
	_log = RichTextLabel.new()
	_log.scroll_following = true
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_log)
	# The decrees list floats above the log; the top bar's Decrees button opens it.
	_decrees_panel = _panel(348, 0, 618, 0, 0, 1, 0, 1)   # between the left and right panels
	_decrees_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_decrees_panel.visible = false
	var dv := VBoxContainer.new()
	_decrees_panel.add_child(dv)
	dv.add_child(_label(Loc.t("ui.decrees")))
	for id in scenario.decrees.ids():
		var b := _button(Loc.t("decree.%s.name" % id), _on_decree.bind(str(id)))
		b.tooltip_text = Loc.t("decree.%s.desc" % id)
		b.custom_minimum_size = Vector2(250, 0)
		dv.add_child(b)
		_decree_buttons[str(id)] = b


## Sizes the log and everything that sits above it for its collapsed or expanded height.
func _layout() -> void:
	var h := LOG_EXPANDED if _log_expanded else LOG_COLLAPSED
	_bottom.offset_top = -(h + 8.0)
	_left.offset_bottom = -(h + 16.0)
	_right.offset_bottom = -(h + 16.0)
	_decrees_panel.offset_top = -(h + 16.0)
	_decrees_panel.offset_bottom = -(h + 16.0)
	_log_toggle.text = Loc.t("ui.log_less" if _log_expanded else "ui.log_more")


func _toggle_log() -> void:
	_log_expanded = not _log_expanded
	_layout()


func _toggle_decrees() -> void:
	_decrees_panel.visible = not _decrees_panel.visible
	if _decrees_panel.visible:
		_decree_new.clear()
	refresh()


func _on_menu(id: int) -> void:
	match id:
		MENU_SAVE:
			save_game()
		MENU_LOAD:
			load_game()
		MENU_LOAD_AUTO:
			load_autosave()


func _build_banner() -> void:
	_banner = _panel(-260, 48, 260, 48, 0.5, 0, 0.5, 0)
	_banner.grow_vertical = Control.GROW_DIRECTION_END
	_banner_label = _label()
	_banner.add_child(_banner_label)
	_banner.visible = false


func _build_overlay() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	_overlay = dim
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(c)
	var p := PanelContainer.new()
	c.add_child(p)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_overlay_title = _label()
	_overlay_title.add_theme_font_size_override("font_size", 28)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_overlay_title)
	_overlay_reason = _label()
	_overlay_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_overlay_reason)
	v.add_child(_button(Loc.t("ui.restart"), restart))
	v.add_child(_button(Loc.t("ui.load_auto"), load_autosave))
	dim.visible = false


func _connect() -> void:
	var f := campaign.forts
	f.breached.connect(func(id): _say(Loc.t("fort.breached", {"name": _item_name(id)})))
	f.destroyed.connect(func(id): _say(Loc.t("fort.destroyed", {"name": _item_name(id)})))
	f.job_done.connect(func(id, kind): _say(Loc.t("fort.job_done", {"job": Loc.t("job." + str(kind)), "name": _item_name(id)})))
	var g := campaign.siege
	g.parallel_completed.connect(func(id): _say(Loc.t("siege.event.parallel_completed", {"name": Loc.t("siege.parallel." + str(id))})))
	g.battery_opened.connect(func(id): _say(Loc.t("siege.event.battery_opened", {"name": Loc.t("siege.battery." + str(id))})))
	g.mine_lost.connect(func(t): _say(Loc.t("siege.event.mine_lost", {"name": _sector_name(str(t))})))
	g.mine_blown.connect(func(t, _hp): _say(Loc.t("siege.event.mine_blown", {"name": _sector_name(str(t))})))
	var a := campaign.army
	a.battle_started.connect(func(id): _say(Loc.t("battle.started", {"name": Loc.t("siege.assault." + str(id))})))
	a.sector_taken.connect(func(t): _say(Loc.t("battle.sector_taken", {"name": _sector_name(str(t))})))
	a.sector_retaken.connect(func(t): _say(Loc.t("battle.sector_retaken", {"name": _sector_name(str(t))})))
	a.column_broken.connect(func(t): _say(Loc.t("battle.column_broken", {"name": _sector_name(str(t))})))
	a.squad_routed.connect(func(id): _say(Loc.t("battle.squad_routed", {"name": _squad_name(str(id))})))
	a.squad_destroyed.connect(func(id): _say(Loc.t("battle.squad_destroyed", {"name": _squad_name(str(id))})))
	a.battle_ended.connect(_on_battle_ended)
	a.sortie_returned.connect(_on_sortie_returned)
	var s := campaign.resources
	s.shortage_changed.connect(_on_shortage)
	s.convoy_arrived.connect(func(c): _say(Loc.t("convoy.arrived", {"food": int(c.get("food", 0)), "powder": int(c.get("powder", 0)), "materials": int(c.get("materials", 0))})))
	s.convoy_lost.connect(func(_c): _say(Loc.t("convoy.lost")))
	scenario.decrees.enacted.connect(_on_decree_enacted)
	scenario.finished.connect(func(_o): refresh())
	campaign.loaded.connect(func(_slot): refresh())


# --- text helpers --------------------------------------------------------------------------------

func _say(text: String) -> void:
	_log.append_text("%s  %s\n" % [campaign.clock.date(), text])
	if _log.get_paragraph_count() > LOG_LINES:
		_log.remove_paragraph(0)


func _sector_name(id: String) -> String:
	return Loc.t("post.reserve") if id == Army.RESERVE else Loc.t("sector." + id)


func _squad_name(id: String) -> String:
	if campaign.army.squads.has(id):
		var type: String = campaign.army.squads[id].type
		if id.begins_with("raised_"):
			return "%s %s" % [Loc.t("squad.raised"), id.substr(7)]
		var key := "squad." + id
		return Loc.t(key) if Loc.has_key(key) else Loc.t("unit.%s.name" % type)
	if id.begins_with("raised_"):
		return "%s %s" % [Loc.t("squad.raised"), id.substr(7)]
	return Loc.t("squad." + id)


func _item_name(id: String) -> String:
	if campaign.forts.items.has(id):
		var t: String = campaign.forts.items[id].type
		return Loc.t("structure.%s.name" % t) if campaign.forts.type_def(t).kind == "inner" else Loc.t("work.%s.name" % id)
	return Loc.t("work.%s.name" % id)


func _fmt(v: float) -> String:
	var s := str(int(round(v)))
	var out := ""
	var n := s.length()
	for i in n:
		if i > 0 and (n - i) % 3 == 0:
			out += ","
		out += s[i]
	return out


func _refuse(code: String) -> void:
	_say(Loc.t("refusal." + code))


# --- refresh -------------------------------------------------------------------------------------

func refresh() -> void:
	if campaign == null:
		return
	var clk := campaign.clock
	_date.text = Loc.t("ui.date", {"n": clk.day_index() + 1, "date": clk.date()})
	for s in _speed_buttons:
		_speed_buttons[s].set_pressed_no_signal(int(s) == clk.speed)
	_refresh_resources()
	_refresh_works()
	_refresh_units()
	_refresh_actions()
	_refresh_enemy()
	_refresh_decrees()
	_refresh_banner()
	_refresh_overlay()


func _refresh_resources() -> void:
	var st := campaign.resources
	_res_labels["food"].text = Loc.t("ui.food", {"name": Loc.t("resource.food.name"), "amount": _fmt(st.food),
		"days": "%d" % int(minf(st.food_days(), 999.0))})
	_res_labels["powder"].text = Loc.t("ui.amount", {"name": Loc.t("resource.powder.name"), "amount": _fmt(st.powder)})
	_res_labels["materials"].text = Loc.t("ui.amount", {"name": Loc.t("resource.materials.name"), "amount": _fmt(st.materials)})
	_res_labels["manpower"].text = Loc.t("ui.manpower", {"name": Loc.t("resource.manpower.name"), "free": _fmt(maxi(0, campaign.forts.free_labour())),
		"total": _fmt(st.manpower), "reserve": _fmt(st.reserve_men)})
	_res_labels["morale"].text = Loc.t("ui.morale", {"name": Loc.t("resource.morale.name"), "amount": int(round(st.morale))})


func _refresh_works() -> void:
	var f := campaign.forts
	for i in _work_ids.size():
		var id: String = _work_ids[i]
		var state := ""
		if f.is_breached(id):
			state = Loc.t("ui.work.breached")
		var job := f.job_of(id)
		if not job.is_empty():
			state = Loc.t("ui.work.job", {"job": Loc.t("job." + str(job.kind)), "days": int(job.days_left)})
		_works.set_item_text(i, Loc.t("ui.work.row", {"name": _sector_name(id), "pct": int(round(f.hp_frac(id) * 100.0)), "state": state}))
	var sel := _selected_work()
	if sel == "":
		_work_detail.text = ""
		return
	var it: Dictionary = f.items[sel]
	_work_detail.text = Loc.t("ui.work.detail", {"name": Loc.t("work.%s.name" % sel),
		"level": Loc.t("structure.%s.level.%d" % [it.type, int(it.level)]),
		"hp": int(f.hp(sel)), "max": int(f.max_hp(sel)),
		"inner": campaign.army.inner_defenses_at(sel)})


func _selected_work() -> String:
	var sel := _works.get_selected_items()
	return "" if sel.is_empty() else str(_work_ids[sel[0]])


func _post_rank(post: String) -> int:
	var i := campaign.army.sectors().find(post)
	return 99 if i < 0 else i


func _refresh_units() -> void:
	var a := campaign.army
	var ids: Array = a.ids()
	ids.sort_custom(func(x, y):
		var rx := _post_rank(str(a.squads[x].post))
		var ry := _post_rank(str(a.squads[y].post))
		return rx < ry or (rx == ry and str(x) < str(y)))
	var rows := PackedStringArray()
	for id in ids:
		var sq: Dictionary = a.squads[id]
		var key := "ui.unit.row"
		if str(sq.sortie) != "":
			key = "ui.unit.row.sortie"
		elif bool(sq.routed):
			key = "ui.unit.row.routed"
		rows.append(Loc.t(key, {"name": _squad_name(str(id)), "post": _sector_name(str(sq.post)), "men": int(ceil(float(sq.men))),
			"coh": int(round(float(sq.cohesion))), "parallel": Loc.t("siege.parallel." + str(sq.sortie)) if str(sq.sortie) != "" else ""}))
	var joined := "\n".join(rows)
	if joined == _unit_rows and ids == _unit_ids:
		return
	var keep: Array = _selected_units()
	_unit_rows = joined
	_unit_ids = ids
	_units.clear()
	for i in ids.size():
		_units.add_item(rows[i])
		_units.set_item_tooltip(i, rows[i])
		if keep.has(ids[i]):
			_units.select(i, false)
	_show_unit_detail()


func _selected_units() -> Array:
	var out: Array = []
	for i in _units.get_selected_items():
		if i < _unit_ids.size():
			out.append(_unit_ids[i])
	return out


func _show_unit_detail() -> void:
	var sel := _selected_units()
	var a := campaign.army
	if sel.is_empty():
		_unit_detail.text = Loc.t("ui.unit.none")
	elif sel.size() == 1 and a.squads.has(sel[0]):
		var sq: Dictionary = a.squads[sel[0]]
		_unit_detail.text = Loc.t("ui.unit.detail", {"name": _squad_name(str(sel[0])), "type": Loc.t("unit.%s.name" % sq.type),
			"men": int(ceil(float(sq.men))), "coh": int(round(float(sq.cohesion))), "eff": int(round(a.eff(str(sel[0])) * 100.0)),
			"post": _sector_name(str(sq.post))})
	else:
		var n := 0.0
		for id in sel:
			if a.squads.has(id):
				n += float(a.squads[id].men)
		_unit_detail.text = Loc.t("ui.unit.many", {"count": sel.size(), "men": int(ceil(n))})


func _refresh_enemy() -> void:
	var g := campaign.siege
	var lines := PackedStringArray()
	for p in g.cfg.parallels:
		var name := Loc.t("siege.parallel." + str(p.id))
		if g.is_complete(p.id):
			var line := Loc.t("ui.siege.done", {"name": name})
			if float(g.parallels[p.id].debt) > 0.0:
				line += " " + Loc.t("ui.siege.wrecked")
			lines.append(line)
		else:
			lines.append(Loc.t("ui.siege.parallel", {"name": name, "pct": int(round(g.progress(p.id) * 100.0))}))
	for b in g.cfg.batteries:
		if g.is_open(b.id):
			lines.append(Loc.t("ui.siege.battery", {"name": Loc.t("siege.battery." + str(b.id)),
				"state": Loc.t("ui.siege.firing" if g.is_firing(b.id) else "ui.siege.silent")}))
	for asl in g.cfg.assaults:
		if not g.launched.has(asl.beat):
			var left := g.assault_day(asl.beat) - campaign.clock.day
			lines.append(Loc.t("ui.siege.next", {"name": Loc.t("siege.assault." + str(asl.beat)), "days": maxi(0, left)}))
			break
	_enemy.text = "\n".join(lines)


## Shows an action only when it applies (DESIGN §20): work orders with a work selected, posting with a
## squad selected, a night raid only against a parallel that exists.
func _refresh_actions() -> void:
	_work_actions.visible = _selected_work() != ""
	var any_units := not _selected_units().is_empty()
	_post_box.visible = any_units
	var any_raid := false
	for id in _sortie_buttons:
		var g := campaign.siege
		var exists: bool = g.parallels.has(id) and (g.is_complete(id) or g.progress(id) > 0.0)
		_sortie_buttons[id].visible = exists
		any_raid = any_raid or exists
	_sortie_box.visible = any_units and any_raid


func _refresh_decrees() -> void:
	var d := scenario.decrees
	var day := campaign.clock.day
	for id in _decree_buttons:
		var usable := d.can_enact(id, day) == ""
		if not usable:
			_decree_known.erase(id)
			_decree_new.erase(id)
		elif not _decree_known.has(id):
			_decree_known[id] = true
			if _decrees_primed and not _decrees_panel.visible:
				_decree_new[id] = true
		var base := Loc.t("decree.%s.name" % id)
		var def := d.def(id)
		var suffix := ""
		if str(def.kind) == "toggle":
			suffix = " (%s)" % Loc.t("ui.decree.on" if campaign.resources.rationed else "ui.decree.off")
		elif d.used.has(id):
			if bool(def.get("once", false)):
				suffix = " (%s)" % Loc.t("ui.decree.used")
			elif d.cooldown_left(id, day) > 0:
				suffix = " (%s)" % Loc.t("ui.decree.cooling", {"days": d.cooldown_left(id, day)})
		_decree_buttons[id].text = base + suffix
	_decrees_primed = true
	_decrees_button.text = Loc.t("ui.decrees_new" if not _decree_new.is_empty() else "ui.decrees")


func _refresh_banner() -> void:
	var b := campaign.army.battle
	if b == null or b.is_over():
		_banner.visible = false
		return
	var title := Loc.t("siege.assault." + b.id)
	var lines := PackedStringArray()
	if b.state == Battle.PENDING:
		lines.append(Loc.t("ui.battle.pending", {"name": title}))
	else:
		lines.append(title)
		for t in b.sectors:
			var s: Dictionary = b.sectors[t]
			var state := ""
			if bool(s.broken):
				state = Loc.t("ui.battle.broken")
			elif bool(s.held):
				state = Loc.t("ui.battle.held")
			lines.append(Loc.t("ui.battle.row", {"name": _sector_name(str(t)), "men": int(ceil(float(s.men))), "state": state}))
		lines.append(Loc.t("ui.battle.reserve", {"men": int(ceil(b.reserve))}))
	_banner_label.text = "\n".join(lines)
	_banner.visible = true


func _refresh_overlay() -> void:
	_overlay.visible = scenario.is_over()
	if scenario.is_over():
		_overlay_title.text = Loc.t("outcome." + scenario.result())
		_overlay_reason.text = Loc.t("outcome." + str(scenario.outcome.reason))


# --- orders --------------------------------------------------------------------------------------

func _set_speed(s: int) -> void:
	if scenario.is_over():
		refresh()
		return
	campaign.clock.set_speed(s)
	refresh()


func save_game() -> void:
	if campaign.save_manual("manual_1"):
		_say(Loc.t("ui.saved"))
	else:
		_say(Loc.t("ui.save_paused"))


func load_game() -> void:
	_load("manual_1", "ui.no_save")


func load_autosave() -> void:
	for slot in ["auto_beat", "auto_day"]:
		if campaign.saves.exists(slot):
			_load(slot, "ui.no_autosave")
			return
	_say(Loc.t("ui.no_autosave"))


func _load(slot: String, missing_key: String) -> void:
	if campaign.load_slot(slot):
		_say(Loc.t("ui.loaded"))
		refresh()
	else:
		_say(Loc.t(missing_key))


func restart() -> void:
	scenario.restart()
	_log.clear()
	refresh()


func _on_repair() -> void:
	var w := _selected_work()
	if w != "":
		var why := campaign.forts.repair(w)
		if why != "":
			_refuse(why)
	refresh()


func _on_upgrade() -> void:
	var w := _selected_work()
	if w != "":
		var why := campaign.forts.upgrade(w)
		if why != "":
			_refuse(why)
	refresh()


func _on_build(type: String) -> void:
	var w := _selected_work()
	if w != "":
		var why := Orders.build_behind(campaign.forts, type, float(campaign.army.cfg.sector_x[w]))
		if why != "":
			_refuse(why)
	refresh()


func _on_post(to: String) -> void:
	var why := Orders.post_all(campaign.army, _selected_units(), to)
	if why != "":
		_refuse(why)
	_unit_rows = ""
	refresh()


func _on_sortie(parallel: String) -> void:
	var why := Orders.sortie(campaign.army, _selected_units(), parallel)
	if why != "":
		_refuse(why)
	_unit_rows = ""
	refresh()


func _on_raise() -> void:
	var id := campaign.army.raise_squad("coronela")
	if id == "":
		_refuse(campaign.army.can_raise("coronela"))
	else:
		_say(Loc.t("ui.raised"))
	refresh()


func _on_decree(id: String) -> void:
	var why := scenario.enact(id)
	if why != "":
		_refuse(why)
	refresh()


# --- reports -------------------------------------------------------------------------------------

func _on_decree_enacted(id: String) -> void:
	var key := "decree.%s.done" % id
	if str(scenario.decrees.def(id).kind) == "toggle" and not campaign.resources.rationed:
		key = "decree.%s.off" % id
	_say(Loc.t(key))


func _on_battle_ended(r: Dictionary) -> void:
	var args := {"def_lost": int(r.def_lost), "att_lost": int(r.att_lost)}
	if r.lost.is_empty():
		_say(Loc.t("battle.repelled", args))
	else:
		var names := PackedStringArray()
		for t in r.lost:
			names.append(_sector_name(str(t)))
		args["names"] = ", ".join(names)
		_say(Loc.t("battle.lost", args))
	refresh()


func _on_sortie_returned(rep: Dictionary) -> void:
	var args := {"name": Loc.t("siege.parallel." + str(rep.parallel)), "days": rep.days_wrecked,
		"men_lost": int(rep.men_lost), "enemy_lost": int(rep.enemy_lost)}
	_say(Loc.t("sortie.report.won" if bool(rep.success) else "sortie.report.lost", args))


func _on_shortage(res: String, level: String) -> void:
	if level == "ok":
		return
	var key := "shortage.%s.%s" % [res, level]
	if Loc.has_key(key):
		_say(Loc.t(key, {"days": int(minf(campaign.resources.food_days(), 999.0))}))
