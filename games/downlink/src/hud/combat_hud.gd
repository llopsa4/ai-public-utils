extends Control
## The leader's charge bar and hull (DESIGN §5, §11), drawn at window resolution so they stay crisp
## over the pixelated room. Sizes are in pixels for a 1080-pixel-high window and scale with it.
## Full segments glow amber, the refilling one fills dimly, and the frames flash red when a shot
## is refused for lack of charge.

const SEGMENT_SIZE := Vector2(132, 24)
const SEGMENT_GAP := 10.0
const BOTTOM_MARGIN := 56.0
const HULL_HEIGHT := 10.0
const HULL_GAP := 10.0
const FRAME_WIDTH := 2.0
const FLASH_SECONDS := 0.3

const FULL := Color(1.0, 0.74, 0.28)
const FILLING := Color(1.0, 0.74, 0.28, 0.38)
const EMPTY := Color(0.06, 0.07, 0.08, 0.82)
const FRAME := Color(0.86, 0.87, 0.89, 0.92)
const WARNING := Color(0.97, 0.32, 0.26)
const HULL_FILL := Color(0.45, 0.86, 0.74)

@export var ship_path: NodePath

var ship: Node
var abilities: Node
var hull: Node

var _flash_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	ship = get_node_or_null(ship_path)
	if ship == null:
		return
	abilities = ship.get_node_or_null("Abilities")
	hull = ship.get_node_or_null("Hull")
	if abilities != null:
		abilities.blocked.connect(_on_blocked)


func _process(delta: float) -> void:
	_flash_left = maxf(_flash_left - delta, 0.0)
	queue_redraw()


func is_flashing() -> bool:
	return _flash_left > 0.0


func segment_count() -> int:
	if not is_instance_valid(abilities) or abilities.bar == null:
		return 0
	return abilities.bar.segments


func segment_fill(index: int) -> float:
	return abilities.bar.segment_fill(index) if segment_count() > 0 else 0.0


func segment_rect(index: int, area: Vector2 = size) -> Rect2:
	var unit := area.y / 1080.0
	var count := segment_count()
	var width := SEGMENT_SIZE.x * unit
	var gap := SEGMENT_GAP * unit
	var total := count * width + maxi(count - 1, 0) * gap
	var left := (area.x - total) / 2.0
	var top := area.y - (BOTTOM_MARGIN + SEGMENT_SIZE.y) * unit
	return Rect2(left + index * (width + gap), top, width, SEGMENT_SIZE.y * unit)


func hull_rect(area: Vector2 = size) -> Rect2:
	var unit := area.y / 1080.0
	var first := segment_rect(0, area)
	var last := segment_rect(segment_count() - 1, area)
	var height := HULL_HEIGHT * unit
	return Rect2(first.position.x, first.position.y - (HULL_GAP * unit) - height, last.end.x - first.position.x, height)


func _draw() -> void:
	if segment_count() == 0:
		return
	var unit := size.y / 1080.0
	var frame_color := WARNING if is_flashing() else FRAME
	for index in range(segment_count()):
		var rect := segment_rect(index)
		var fill := segment_fill(index)
		draw_rect(rect, EMPTY)
		if fill >= 1.0:
			draw_rect(rect, FULL)
		elif fill > 0.0:
			draw_rect(Rect2(rect.position, Vector2(rect.size.x * fill, rect.size.y)), FILLING)
		draw_rect(rect, frame_color, false, FRAME_WIDTH * unit)
	if is_instance_valid(hull):
		var rect := hull_rect()
		draw_rect(rect, EMPTY)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * hull.fraction(), rect.size.y)), HULL_FILL)
		draw_rect(rect, FRAME, false, FRAME_WIDTH * unit * 0.75)


func _on_blocked(_slot: String, reason: String) -> void:
	if reason == "empty":
		_flash_left = FLASH_SECONDS
