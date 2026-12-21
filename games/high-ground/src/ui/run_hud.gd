class_name RunHud
extends CanvasLayer
## Shows the run and relays the player's choices: elapsed time, movement mode, the three robot slots (variant,
## selection, post state, dash readiness, weapon and earned upgrades), the squad upgrades earned, the destruction
## total, the choice panel (recruit, upgrade, then recipient for an individual upgrade) and the results panel.
## It owns no run logic: it reads `Run`, `Squad` and `Targets`, and calls the run's `choose*()` methods and
## `Run.restart()`. `refresh()` redraws everything and is also called each frame.

const ACTIVE_COLOR := Color(1.0, 0.95, 0.45, 1)
const IDLE_COLOR := Color(0.82, 0.9, 0.95, 1)
const EMPTY_COLOR := Color(0.5, 0.58, 0.62, 1)

@export var run_path: NodePath
@export var squad_path: NodePath
@export var targets_path: NodePath

var run: Run
var squad: Squad
var targets: Targets
var slot_labels: Array[Label] = []
## The buttons of the open choice: offers in order, or one per roster slot while picking a recipient.
var offer_buttons: Array[Button] = []
var back_button: Button = null

@onready var _time: Label = $Top/Row/TimeLabel
@onready var _mode: Label = $Top/Row/ModeLabel
@onready var _squad_upgrades: Label = $Top/Row/SquadLabel
@onready var _destroyed: Label = $Top/Row/DestroyedLabel
@onready var _world_scale: Button = $Top/Row/WorldScale
@onready var _slots: HBoxContainer = $Bottom/Slots
@onready var _dim: ColorRect = $Dim
@onready var _choice: Control = $Choice
@onready var _choice_title: Label = $Choice/Panel/Box/Title
@onready var _choice_hint: Label = $Choice/Panel/Box/Hint
@onready var _offers: VBoxContainer = $Choice/Panel/Box/Offers
@onready var _results: Control = $Results
@onready var _results_body: Label = $Results/Panel/Box/Body
@onready var _restart: Button = $Results/Panel/Box/Restart


func _ready() -> void:
	run = get_node_or_null(run_path) as Run
	squad = get_node_or_null(squad_path) as Squad
	targets = get_node_or_null(targets_path) as Targets
	for slot in Squad.SLOT_COUNT:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(label)
		_slots.add_child(panel)
		slot_labels.append(label)
	_restart.pressed.connect(_on_restart_pressed)
	_world_scale.pressed.connect(_toggle_world_scale)
	if run != null:
		run.state_changed.connect(_on_state_changed)
		run.choice_changed.connect(_on_choice_changed)
	refresh()


func set_world_scale(percent: int, locked := false) -> void:
	get_viewport().scaling_3d_scale = percent / 100.0
	_world_scale.text = "3D %d%%" % percent
	_world_scale.disabled = locked


func _toggle_world_scale() -> void:
	set_world_scale(67 if is_equal_approx(get_viewport().scaling_3d_scale, 1.0) else 100)


func _process(_delta: float) -> void:
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if run == null or event.is_echo():
		return
	if run.state == Run.State.CHOOSING:
		if run.choice == Run.Choice.RECIPIENT and event.is_action_pressed("ui_cancel"):
			run.back_to_offers()
			get_viewport().set_input_as_handled()
			return
		for index in Squad.SLOT_COUNT:
			if event.is_action_pressed("select_%d" % (index + 1)):
				if _pick(index):
					get_viewport().set_input_as_handled()
				return
	elif run.state == Run.State.RESULTS and event.is_action_pressed("ui_accept"):
		run.restart()
		get_viewport().set_input_as_handled()


## Redraw the status line, the slots and which panel is open.
func refresh() -> void:
	if run == null or squad == null:
		return
	_time.text = "%s / %s" % [format_time(run.elapsed), format_time(run.duration)]
	_mode.text = "Squad move" if squad.squad_mode else "Solo"
	_squad_upgrades.text = squad_text()
	_destroyed.text = "Destroyed %d" % (targets.destroyed_total if targets != null else 0)
	for slot in slot_labels.size():
		_refresh_slot(slot)
	var choosing := run.state == Run.State.CHOOSING
	var showing_results := run.state == Run.State.RESULTS
	_dim.visible = choosing or showing_results
	_choice.visible = choosing
	_results.visible = showing_results
	if showing_results:
		_results_body.text = "Targets destroyed: %d" % (targets.destroyed_total if targets != null else 0)


## "m:ss" for a number of seconds, rounded down.
static func format_time(seconds: float) -> String:
	var whole := int(floorf(seconds + 0.0001))
	return "%d:%02d" % [whole / 60, whole % 60]


## The squad upgrades earned so far.
func squad_text() -> String:
	if run.squad_upgrades.is_empty():
		return ""
	var names: Array[String] = []
	for id in run.squad_upgrades:
		names.append(run.upgrade_info("squad", id).get("name", id))
	return "Squad: " + ", ".join(names)


## A robot's weapon as its slot shows it, upgrades included.
static func weapon_text(robot: Robot) -> String:
	return "Dmg %d  Rng %.1f m  Shot %.2f s" % [robot.damage, robot.weapon_range, robot.shot_interval]


## What a robot's post state reads as in its slot.
static func post_text(robot: Robot) -> String:
	if robot.transitioning:
		return "Boosting"
	if robot.posted:
		return "Perch post" if robot.perch != null else "Ground post"
	return "Mobile"


## What a robot's dash reads as in its slot.
static func dash_text(robot: Robot) -> String:
	if not robot.is_mobile():
		return "Dash locked"
	if robot.is_dashing():
		return "Dashing"
	if robot.cooldown_left > 0.0:
		return "Dash %.1fs" % robot.cooldown_left
	return "Dash ready"


func _refresh_slot(slot: int) -> void:
	var label := slot_labels[slot]
	var robot := squad.get_robot(slot)
	if robot == null:
		label.text = "%d  Empty" % (slot + 1)
		label.modulate = EMPTY_COLOR
		return
	var active := slot == squad.active_slot
	label.text = "%d  %s%s\n%s\n%s\n%s" % [slot + 1, robot.variant_name, "  (active)" if active else "",
			post_text(robot), dash_text(robot), weapon_text(robot)]
	var personal := run.personal_ids(slot)
	if not personal.is_empty():
		var names: Array[String] = []
		for id in personal:
			names.append(run.upgrade_info("individual", id).get("name", id))
		label.text += "\n" + ", ".join(names)
	label.modulate = ACTIVE_COLOR if active else IDLE_COLOR


func _on_state_changed(_state: int) -> void:
	refresh()
	if run.state == Run.State.RESULTS:
		_restart.grab_focus.call_deferred()


func _on_choice_changed(kind: int) -> void:
	for button in offer_buttons:
		button.queue_free()
	offer_buttons.clear()
	if back_button != null:
		back_button.queue_free()
		back_button = null
	match kind:
		Run.Choice.RECRUIT:
			_build_recruit_offers()
		Run.Choice.UPGRADE:
			_build_upgrade_offers()
		Run.Choice.RECIPIENT:
			_build_recipients()
	refresh()
	for button in offer_buttons:
		if not button.disabled:
			button.grab_focus.call_deferred()
			break


# Take choice number `index` (0-based) of the open step with a number key. Returns whether it was valid.
func _pick(index: int) -> bool:
	match run.choice:
		Run.Choice.RECRUIT:
			return run.choose(index) != null
		Run.Choice.UPGRADE:
			return run.choose_upgrade(index)
		Run.Choice.RECIPIENT:
			return run.choose_recipient(index)
	return false


func _build_recruit_offers() -> void:
	_choice_title.text = "Recruit a robot"
	_choice_hint.text = "Click, or press the number shown."
	var variants: Dictionary = Robot.load_data().get("variants", {})
	for index in run.offers.size():
		var variant: Dictionary = variants.get(run.offers[index], {})
		var text := "[%d] %s\nrange %s m, damage %d, shot every %s s" % [index + 1,
				variant.get("name", run.offers[index]), variant.get("range", 0), int(variant.get("damage", 0)),
				variant.get("shot_interval", 0)]
		_add_offer(text, run.choose.bind(index))


func _build_upgrade_offers() -> void:
	_choice_title.text = "Choose an upgrade"
	_choice_hint.text = "Click, or press the number shown. A squad upgrade also reaches later recruits."
	for index in run.upgrade_offers.size():
		var offer := run.upgrade_offers[index]
		var scope := "Squad" if offer["scope"] == "squad" else "One robot"
		_add_offer("[%d] %s: %s\n%s" % [index + 1, scope, offer["name"], offer["text"]],
				run.choose_upgrade.bind(index))


func _build_recipients() -> void:
	var offer := run.pending_upgrade
	_choice_title.text = "%s: which robot?" % offer.get("name", "Upgrade")
	_choice_hint.text = "Click, or press the robot's number. Esc goes back."
	for slot in Squad.SLOT_COUNT:
		var robot := squad.get_robot(slot)
		if robot == null:
			var empty := _add_offer("%d  Empty" % (slot + 1), run.choose_recipient.bind(slot))
			empty.disabled = true
			continue
		_add_offer("[%d] %s\n%s" % [slot + 1, robot.variant_name, recipient_text(robot, offer)],
				run.choose_recipient.bind(slot))
	back_button = Button.new()
	back_button.text = "Back (Esc)"
	back_button.pressed.connect(run.back_to_offers)
	_offers.add_child(back_button)


## What an individual upgrade would do to this robot: the stat before and after.
func recipient_text(robot: Robot, offer: Dictionary) -> String:
	var scale := float(offer.get("scale", 1.0))
	if offer.get("stat", "") == "shot_interval":
		return "Shot every %.2f s, then %.2f s" % [robot.shot_interval, robot.shot_interval * scale]
	if offer.get("stat", "") == "dash_cooldown":
		return "Dash cooldown %.2f s, then %.2f s" % [robot.dash_cooldown, robot.dash_cooldown * scale]
	return weapon_text(robot)


func _add_offer(text: String, callable: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callable)
	_offers.add_child(button)
	offer_buttons.append(button)
	return button


func _on_restart_pressed() -> void:
	if run != null:
		run.restart()
