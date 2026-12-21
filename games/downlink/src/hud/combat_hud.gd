extends Control
## Output-resolution combat instruments on the shared glass cockpit canvas.

const Console := preload("res://art/ui/console.gd")
const Cursor := preload("res://src/input/cursor.gd")
const Hull := preload("res://src/combat/hull.gd")

enum ChargeState { EMPTY, RECHARGING, READY }
enum AirframeZone { NOSE, PORT, STARBOARD, TAIL }

const HUD_MUTE := Color("#d0e4e6")
const HUD_INK := Color(0.03, 0.06, 0.08, 0.82)
const HUD_RULE := Color(0.72, 0.91, 0.94, 0.65)
const HIT_FLASH_SECONDS := 0.45
const AIRFRAME_ZONES := ["NOSE", "PORT", "STARBOARD", "TAIL"]
const DAMAGE_RED := Color("#ff6756")

const EDGE := 14.0
const BASELINE := 310.0
const SEGMENT_SIZE := Vector2(38, 8)
const SEGMENT_GAP := 4
const HULL_SIZE := Vector2(44, 8)
const INSTRUMENT_LABEL_SIZE := 10
const INSTRUMENT_VALUE_SIZE := 13
const FLASH_SECONDS := 0.3
const GAIN_SECONDS := 1.4

@export var ship_path: NodePath

@onready var _font := get_theme_default_font()
@onready var _heading_font := get_theme_font("font", "GlassHeading")
@onready var _camera: Camera3D = $"../RoomViewport".get_camera_3d()

@onready var _settings: Dictionary = JSON.parse_string(
	FileAccess.get_file_as_string("res://data/hud.json"))

var ship: Node
var abilities: Node
var hull: Node

var _flash_left := 0.0
var _ready_left := PackedFloat32Array()
var _full_segments := 0
var _target: Node3D
var _target_left := 0.0
var _zone_damage := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _last_hit_zone := -1
var _hit_flash_left := 0.0
var _airframe: Control
var _run_state: Node
## The Salvage just gained, shown beside the counter for GAIN_SECONDS (D38).
var _gain := 0
var _gain_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_airframe = Control.new()
	_airframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_airframe.visible = false
	_airframe.draw.connect(_draw_airframe)
	add_child(_airframe)
	Cursor.install(get_window())
	_run_state = get_node_or_null("/root/RunState")
	if _run_state != null:
		_run_state.salvage_changed.connect(_on_salvage_changed)
	ship = get_node_or_null(ship_path)
	if ship == null:
		return
	abilities = ship.get_node_or_null("Abilities")
	hull = ship.get_node_or_null("Hull")
	if abilities != null:
		abilities.blocked.connect(_on_blocked)
	if hull != null:
		hull.damaged.connect(_on_hull_damaged)
		hull.repaired.connect(_on_hull_repaired)
		hull.stage_changed.connect(_on_hull_stage_changed)
	if segment_count() > 0:
		_full_segments = abilities.bar.full_segments()
		_ready_left.resize(segment_count())


func _exit_tree() -> void:
	Cursor.set_charge_ready(get_window(), false)


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	_gain_left = maxf(_gain_left - delta, 0.0)
	if _hit_flash_left > 0.0:
		_hit_flash_left = maxf(_hit_flash_left - delta, 0.0)
		if _hit_flash_left == 0.0:
			_airframe.queue_redraw()
	_airframe.visible = _in_combat()
	var count := segment_count()
	var full: int = abilities.bar.full_segments() if count > 0 else 0
	_ready_left.resize(count)
	for index in range(count):
		if index >= full:
			_ready_left[index] = 0.0
		elif index >= _full_segments:
			_ready_left[index] = float(_settings["charge_ready_flash_seconds"])
		else:
			_ready_left[index] = maxf(_ready_left[index] - delta, 0.0)
	_full_segments = full
	Cursor.set_charge_ready(get_window(), primary_ready())
	_update_target(delta)


func _physics_process(_delta: float) -> void:
	# Flight and damage telemetry tick with physics. Reuse the draw commands between ticks.
	queue_redraw()


func is_flashing() -> bool:
	return _flash_left > 0.0


func is_ready_flashing(index: int) -> bool:
	return index < _ready_left.size() and _ready_left[index] > 0.0


## True when the active primary weapon has the charge to fire (the reticle's notch).
func primary_ready() -> bool:
	if get_tree().paused or not is_instance_valid(hull) or not hull.is_alive() or segment_count() == 0 \
			or weapons_locked():
		return false
	return not abilities.is_swapping() and abilities.can_afford("primary")


## True at the base (D40): the charge cells give way to a dim WEAPONS LOCKED tag.
func weapons_locked() -> bool:
	return is_instance_valid(abilities) and abilities.locked


## The weapons the ship carries, in swap order (DESIGN §18): each mark has the weapon's name in upper
## case, whether it is active, and whether a swap under way is bringing it in. During a swap no
## weapon is active.
func weapon_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	if not is_instance_valid(abilities):
		return marks
	var incoming: RefCounted = abilities.swap_target()
	for role: RefCounted in abilities.roles:
		var primary: RefCounted = role.ability("primary")
		var weapon_name: String = primary.display_name if primary != null else role.display_name
		marks.append({"name": weapon_name.to_upper(),
			"active": role == abilities.active_role and incoming == null,
			"incoming": role == incoming})
	return marks


## The active weapon's name in upper case, or "" during a swap.
func active_weapon() -> String:
	for mark: Dictionary in weapon_marks():
		if mark["active"]:
			return mark["name"]
	return ""


## The Salvage counter's value as shown, or "" without a run state.
func salvage_text() -> String:
	return str(_run_state.salvage) if _run_state != null else ""


## The "+n" shown beside the counter after a gain, or "" once it fades.
func salvage_gain_text() -> String:
	return "+%d" % _gain if _gain_left > 0.0 else ""


func is_critical() -> bool:
	return is_instance_valid(hull) and hull.is_alive() and hull.stage == Hull.Stage.CRIPPLED


func segment_count() -> int:
	if not is_instance_valid(abilities) or abilities.bar == null:
		return 0
	return abilities.bar.segments


func segment_fill(index: int) -> float:
	return abilities.bar.segment_fill(index) if segment_count() > 0 else 0.0


func segment_state(index: int) -> ChargeState:
	if segment_count() > 0 and index < abilities.bar.full_segments():
		return ChargeState.READY
	if segment_fill(index) > 0.0:
		return ChargeState.RECHARGING
	return ChargeState.EMPTY


func segment_rect(index: int, area: Vector2 = Console.GRID) -> Rect2:
	return Console.window_rect(_segment(index), area)


func hull_rect(area: Vector2 = Console.GRID) -> Rect2:
	return Console.window_rect(_hull_track(), area)


func heading_degrees() -> int:
	var nose: Vector3 = ship.facing()
	return posmod(roundi(rad_to_deg(atan2(nose.x, -nose.z))), 360)


func ground_speed() -> float:
	var velocity: Vector3 = ship.get_real_velocity()
	return Vector2(velocity.x, velocity.z).length()


func dash_status() -> String:
	if ship.is_dashing():
		return "ACTIVE"
	return "READY" if ship.dash_ready() else "RECHARGING"


func _update_target(delta: float) -> void:
	if not _in_combat() or not is_instance_valid(_camera):
		_target = null
		_target_left = 0.0
		return

	var aim := Cursor.viewport_point(get_viewport().get_mouse_position(), size, Console.GRID)
	var nearest: Node3D
	var best_distance := float(_settings["target_radius_pixels"])
	var feed := Rect2(Vector2.ZERO, Console.GRID)
	# Convert the camera projection back to design pixels so the radius is the same at every size.
	var scale := Console.GRID / Vector2(_camera.get_viewport().size)
	for hostile: Node in Hull.hostiles_of(get_tree(), "squad"):
		var fighter: Node3D = hostile.body
		var point := _camera.unproject_position(fighter.global_position) * scale
		var distance := aim.distance_to(point)
		if feed.has_point(point) and feed.has_point(aim) and distance < best_distance:
			nearest = fighter
			best_distance = distance

	if nearest != null:
		_target = nearest
		_target_left = float(_settings["target_linger_seconds"])
		return

	_target_left -= delta
	if (not is_instance_valid(_target) or _target_left <= 0.0
			or not _target.get_node("Hull").is_alive()
			or not feed.has_point(_camera.unproject_position(_target.global_position) * scale)):
		_target = null


func _in_combat() -> bool:
	return not get_tree().paused and is_instance_valid(hull) and hull.is_alive()


func _segment(index: int) -> Rect2:
	return Rect2(EDGE + 10 + index * (SEGMENT_SIZE.x + SEGMENT_GAP),
		BASELINE + 25, SEGMENT_SIZE.x, SEGMENT_SIZE.y)


func _hull_track() -> Rect2:
	var last := _segment(segment_count() - 1)
	return Rect2(last.end.x + 17, last.position.y, HULL_SIZE.x, HULL_SIZE.y)


func _draw() -> void:
	if not _in_combat() or segment_count() == 0:
		return
	_draw_systems()
	_draw_flight()
	_draw_salvage()
	if is_instance_valid(_target):
		_draw_target()
	if is_critical():
		_draw_warning()


func _draw_systems() -> void:
	var first := _segment(0)
	var hull_track := _hull_track()
	var rail_y := BASELINE + 39
	_draw_rail(Vector2(first.position.x, rail_y), hull_track.end.x - first.position.x, false)
	var critical := is_critical()
	var hull_color := Console.AMBER if critical else Console.TEXT
	_text(hull_track.position - Vector2(0, 7), "%d%% HULL" % _hull_percent(hull),
		INSTRUMENT_LABEL_SIZE, hull_color)
	_draw_meter(hull_track, hull.fraction(), hull_color)
	if weapons_locked():
		_text(first.position + Vector2(0, 8), "WEAPONS LOCKED", INSTRUMENT_VALUE_SIZE,
			Color(HUD_MUTE, 0.5), true)
		return
	_draw_weapons(first.position - Vector2(0, 7))
	for index in range(segment_count()):
		_draw_cell(index)


## The weapon marker over the charge cells. With one weapon it reads "MISSILE CHARGE". With more,
## every weapon is named in swap order: the active one in teal, the others muted, and the one a swap
## is bringing in blinks amber.
func _draw_weapons(at: Vector2) -> void:
	var marks := weapon_marks()
	if marks.size() <= 1:
		var label: String = (marks[0]["name"] + " CHARGE") if marks.size() == 1 else "CHARGE"
		_text(at, label, INSTRUMENT_LABEL_SIZE, HUD_MUTE)
		return
	var blink := int(Time.get_ticks_msec() / 120.0) % 2 == 0
	var x := at.x
	for index in range(marks.size()):
		var mark: Dictionary = marks[index]
		if index > 0:
			_text(Vector2(x, at.y), "/", INSTRUMENT_LABEL_SIZE, HUD_RULE)
			x += _font.get_string_size("/", HORIZONTAL_ALIGNMENT_LEFT, -1, INSTRUMENT_LABEL_SIZE).x + 4
		var color := HUD_MUTE
		if mark["active"]:
			color = Console.TEAL
		elif mark["incoming"] and blink:
			color = Console.AMBER
		var font := _heading_font if mark["active"] else _font
		_text(Vector2(x, at.y), mark["name"], INSTRUMENT_LABEL_SIZE, color, mark["active"])
		x += font.get_string_size(mark["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, INSTRUMENT_LABEL_SIZE).x + 4


func _draw_flight() -> void:
	var left := Console.GRID.x - EDGE - 160
	_draw_rail(Vector2(left + 10, BASELINE + 39), 150, true)
	var status := dash_status()
	var columns := [left + 10, left + 52, left + 100]
	var labels := ["HDG", "SPEED", "DASH"]
	var values := ["%03d°" % heading_degrees(), "%.1f m/s" % ground_speed(), status]
	for index in range(columns.size()):
		_text(Vector2(columns[index], BASELINE + 13), labels[index], INSTRUMENT_LABEL_SIZE, HUD_MUTE)
		var color := Console.TEXT
		if index == 2:
			color = HUD_MUTE if status == "RECHARGING" else Console.TEAL
		_text(Vector2(columns[index], BASELINE + 29), values[index], 9 if index == 2 else INSTRUMENT_VALUE_SIZE, color, true)


## The Salvage counter, top left on its own rail (D38).
func _draw_salvage() -> void:
	if _run_state == null:
		return
	var origin := Vector2(EDGE, EDGE)
	_draw_rail(origin + Vector2(10, 39), 78, false)
	_text(origin + Vector2(10, 16), "SALVAGE", INSTRUMENT_LABEL_SIZE, HUD_MUTE)
	var value := salvage_text()
	_text(origin + Vector2(10, 32), value, INSTRUMENT_VALUE_SIZE, Console.TEXT, true)
	if _gain_left > 0.0:
		var shift := _heading_font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, INSTRUMENT_VALUE_SIZE).x
		var fade := minf(_gain_left / 0.4, 1.0)
		_text(origin + Vector2(16 + shift, 32), salvage_gain_text(), INSTRUMENT_LABEL_SIZE,
			Color(Console.TEAL, fade))


func _draw_target() -> void:
	var left := Console.GRID.x - EDGE - 126
	var box := Rect2(left, EDGE, 126, 40)
	_draw_rail(box.position + Vector2(10, 39), 116, true)
	var target_hull: Node = _target.get_node("Hull")
	var separation: Vector3 = _target.global_position - ship.global_position
	_text(box.position + Vector2(10, 16), "FIGHTER", INSTRUMENT_VALUE_SIZE, Console.AMBER, true)
	_text(box.position + Vector2(10, 32), "%d%% HULL" % _hull_percent(target_hull),
		INSTRUMENT_LABEL_SIZE, Console.TEXT)
	_text(box.position + Vector2(83, 32), "%.1f m" % separation.length(),
		INSTRUMENT_LABEL_SIZE, Console.TEXT)


func _draw_warning() -> void:
	var box := Rect2(Console.GRID.x * 0.5 - 59, EDGE, 118, 23)
	var rule_start := box.position + Vector2(8, box.size.y)
	draw_line(rule_start, rule_start + Vector2(102, 0), HUD_INK, 2.0)
	draw_line(rule_start, rule_start + Vector2(102, 0), Console.AMBER, 0.6)
	var tip := box.position + Vector2(15, 5)
	var icon := PackedVector2Array([tip, tip + Vector2(6, 12), tip + Vector2(-6, 12)])
	draw_colored_polygon(icon, Console.AMBER)
	icon.append(tip)
	draw_polyline(icon, HUD_INK, 0.9, true)
	draw_rect(Rect2(tip + Vector2(-0.5, 4), Vector2(1, 4)), Console.GLASS)
	draw_rect(Rect2(tip + Vector2(-0.5, 9), Vector2.ONE), Console.GLASS)
	_text(box.position + Vector2(28, 16), "HULL CRITICAL", 12, Console.AMBER, true)


func _draw_rail(start: Vector2, width: float, right: bool) -> void:
	var direction := -1.0 if right else 1.0
	var corner := start + Vector2(width, 0) if right else start
	var rail := PackedVector2Array([corner + Vector2(-5.0 * direction, -5.0), corner,
		corner + Vector2(width * direction, 0.0)])
	draw_polyline(rail, HUD_INK, 1.8, true)
	draw_polyline(rail, HUD_RULE, 0.65, true)


func _draw_airframe() -> void:
	# Nose-up schematic based on the leader's fuselage, twin ducts and split tail.
	var center := Vector2(46, 284)
	var nose := PackedVector2Array([Vector2(-2, -24), Vector2(2, -24), Vector2(6, -14),
		Vector2(7, -3), Vector2(-7, -3), Vector2(-6, -14), Vector2(-2, -24)])
	var tail := PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(5, 14),
		Vector2(7, 23), Vector2(3, 23), Vector2(0, 19), Vector2(-3, 23),
		Vector2(-7, 23), Vector2(-5, 14), Vector2(-7, 0)])
	_draw_airframe_polygon(center, nose, AirframeZone.NOSE)
	_draw_airframe_polygon(center, tail, AirframeZone.TAIL)
	_draw_duct(center - Vector2(15, 1), AirframeZone.PORT)
	_draw_duct(center + Vector2(15, -1), AirframeZone.STARBOARD)
	_text(Vector2(82, 280), "AIRFRAME", INSTRUMENT_LABEL_SIZE, HUD_MUTE, false, _airframe)
	if _last_hit_zone >= 0:
		_text(Vector2(82, 295), AIRFRAME_ZONES[_last_hit_zone] + " HIT",
			INSTRUMENT_LABEL_SIZE, _zone_color(_last_hit_zone), true, _airframe)


func _draw_airframe_polygon(center: Vector2, points: PackedVector2Array, zone: AirframeZone) -> void:
	for index in range(points.size()):
		points[index] += center
	var color := _zone_color(zone)
	_airframe.draw_colored_polygon(points, Color(color, 0.20 if _zone_damage[zone] == 0.0 else 0.48))
	_airframe.draw_polyline(points, HUD_INK, 1.65, true)
	_airframe.draw_polyline(points, color, 0.75, true)


func _draw_duct(center: Vector2, zone: AirframeZone) -> void:
	var color := _zone_color(zone)
	_airframe.draw_circle(center, 8.5, Color(color, 0.16 if _zone_damage[zone] == 0.0 else 0.44), true, -1, true)
	_airframe.draw_arc(center, 8.5, 0, TAU, 26, HUD_INK, 1.7, true)
	_airframe.draw_arc(center, 8.5, 0, TAU, 26, color, 0.8, true)
	_airframe.draw_arc(center, 4.5, 0, TAU, 20, color, 0.7, true)


func _zone_color(zone: int) -> Color:
	if zone == _last_hit_zone and _hit_flash_left > 0.0:
		return Console.TEXT
	if _zone_damage[zone] > 0.0:
		match hull.stage:
			Hull.Stage.CRIPPLED:
				return DAMAGE_RED
			Hull.Stage.DAMAGED:
				return Console.AMBER
		return HUD_MUTE.lerp(Console.AMBER, 0.5)
	return HUD_MUTE


func _on_hull_damaged(hit: RefCounted, remaining: float) -> void:
	# Direct hits carry the actual contact point. Generic and splash damage affect the hull total.
	if hit.kind not in ["bolt_hit", "missile_hit"]:
		return
	var contact: Vector3 = ship.to_local(hit.position)
	if absf(contact.x) > absf(contact.z):
		_last_hit_zone = AirframeZone.PORT if contact.x < 0.0 else AirframeZone.STARBOARD
	else:
		_last_hit_zone = AirframeZone.NOSE if contact.z < 0.0 else AirframeZone.TAIL
	_zone_damage[_last_hit_zone] += minf(hit.amount, hull.max_hull - remaining)
	_hit_flash_left = HIT_FLASH_SECONDS
	_airframe.queue_redraw()


func _on_hull_repaired(amount: float, remaining: float) -> void:
	var missing: float = hull.max_hull - remaining
	if missing <= 0.0:
		_zone_damage.fill(0.0)
		_last_hit_zone = -1
		_hit_flash_left = 0.0
	elif amount > 0.0:
		# A repair restores the shared hull, so fade each zone in proportion to the restored hull.
		for zone in range(_zone_damage.size()):
			_zone_damage[zone] *= missing / (missing + amount)
	_airframe.queue_redraw()


func _on_hull_stage_changed(stage: int) -> void:
	if stage == Hull.Stage.INTACT and hull.hull >= hull.max_hull:
		_zone_damage.fill(0.0)
		_last_hit_zone = -1
		_hit_flash_left = 0.0
	_airframe.queue_redraw()


func _text(at: Vector2, value: String, font_size: int, color: Color, emphasis := false,
		canvas: CanvasItem = null) -> void:
	var font := _heading_font if emphasis else _font
	var target := self if canvas == null else canvas
	target.draw_string(font, at + Vector2(0.65, 0.75), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, HUD_INK)
	target.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _hull_percent(component: Node) -> int:
	return roundi(component.fraction() * 100.0)


func _draw_meter(track: Rect2, fraction: float, color: Color) -> void:
	draw_rect(track, HUD_INK, false, 1.4)
	draw_rect(track, HUD_RULE, false, 0.55)
	var inside := track.grow(-1)
	draw_rect(inside, Color(0.05, 0.08, 0.09, 0.22))
	inside.size.x *= fraction
	draw_rect(inside, color)


func _draw_cell(index: int) -> void:
	var rect := _segment(index)
	var state := segment_state(index)
	draw_rect(rect, HUD_INK, false, 1.4)
	draw_rect(rect, Console.AMBER if is_flashing() else HUD_RULE, false, 0.55)
	var inside := rect.grow(-1)
	if state == ChargeState.READY:
		draw_rect(inside, Color("#8eeeff") if is_ready_flashing(index) else Console.TEAL)
		draw_rect(Rect2(inside.position, Vector2(inside.size.x, 1)), Console.TEXT)
	elif state == ChargeState.RECHARGING:
		inside.size.x = maxf(1, floorf(inside.size.x * segment_fill(index)))
		draw_rect(inside, Color(0.24, 0.81, 0.88, 0.51))


func _on_salvage_changed(_total: int, gained: int) -> void:
	if gained <= 0:  # a Fabricator purchase spends Salvage: the counter just drops, no "+n"
		return
	_gain =_gain + gained if _gain_left > 0.0 else gained
	_gain_left = GAIN_SECONDS


func _on_blocked(_slot: String, reason: String) -> void:
	if reason == "empty":
		_flash_left = FLASH_SECONDS
