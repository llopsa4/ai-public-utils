extends RefCounted

const FONT := preload("res://art/fonts/kenney_pixel_square.ttf")
const GRID := Vector2(640, 360)
const GLASS := Color("#0a1218")
const GRAPHITE := Color("#161f26")
const RULE := Color("#344750")
const MUTE := Color("#9cb3bd")
const TEXT := Color("#e6f1f3")
const TEAL := Color("#09d6fa")
const TEAL_DIM := Color("#286a7a")
const AMBER := Color("#ffb76a")


## The centered rectangle occupied by a feed presented with its aspect ratio intact.
static func fit_rect(area: Vector2, content_size: Vector2) -> Rect2:
	var fit := minf(area.x / content_size.x, area.y / content_size.y)
	var shown := content_size * fit
	return Rect2((area - shown) * 0.5, shown)


## Maps an interface rectangle to the centered, aspect-preserving window image.
static func window_rect(rect: Rect2, area: Vector2) -> Rect2:
	var feed := fit_rect(area, GRID)
	var fit := feed.size.x / GRID.x
	return Rect2(feed.position + rect.position * fit, rect.size * fit)


static func panel(canvas: CanvasItem, box: Rect2, accent: Color = TEAL_DIM) -> void:
	canvas.draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0.02, 0.04, 0.05, 0.65))
	canvas.draw_rect(box, GRAPHITE)
	for row in range(3, int(box.size.y) - 1, 4):
		canvas.draw_rect(Rect2(box.position + Vector2(1, row), Vector2(box.size.x - 2, 1)), Color("#131c23"))
	brackets(canvas, box, accent, 10)


static func brackets(canvas: CanvasItem, box: Rect2, color: Color, length: int) -> void:
	var span := minf(length, box.size.x * 0.5)
	var rise := minf(length, box.size.y * 0.5)
	for x in [box.position.x, box.end.x - span]:
		for y in [box.position.y, box.end.y - 1]:
			canvas.draw_rect(Rect2(x, y, span, 1), color)
	for x in [box.position.x, box.end.x - 1]:
		for y in [box.position.y, box.end.y - rise]:
			canvas.draw_rect(Rect2(x, y, 1, rise), color)
