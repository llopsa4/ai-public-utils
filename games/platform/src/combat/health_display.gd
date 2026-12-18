class_name HealthDisplay
extends CanvasLayer
## Greybox health readout, top left: one square per whole point. The hero's health counts in half
## points (Difficulty.HALVES per square), so a square can be full, half full or empty.

const PIP := 22.0
const GAP := 6.0
const FULL := Color(0.85, 0.82, 0.75)
const EMPTY := Color(0.2, 0.2, 0.22, 0.8)

## One empty square each, with its fill as the only child.
var _pips: Array[ColorRect] = []


## `points` and `max_points` in half points.
func show_health(points: int, max_points: int) -> void:
	var squares := ceili(max_points / float(Difficulty.HALVES))
	while _pips.size() < squares:
		var pip := ColorRect.new()
		pip.size = Vector2(PIP, PIP)
		pip.position = Vector2(20.0 + _pips.size() * (PIP + GAP), 20.0)
		pip.color = EMPTY
		var fill := ColorRect.new()
		fill.color = FULL
		pip.add_child(fill)
		add_child(pip)
		_pips.append(pip)
	for i in _pips.size():
		_pips[i].visible = i < squares
		var halves := clampi(points - i * Difficulty.HALVES, 0, Difficulty.HALVES)
		var fill: ColorRect = _pips[i].get_child(0)
		fill.visible = halves > 0
		fill.size = Vector2(PIP * halves / Difficulty.HALVES, PIP)


## Fill of each shown square, 0..1 (tests read it).
func fills() -> Array[float]:
	var out: Array[float] = []
	for pip: ColorRect in _pips:
		if pip.visible:
			var fill: ColorRect = pip.get_child(0)
			out.append(fill.size.x / PIP if fill.visible else 0.0)
	return out
