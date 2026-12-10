class_name HealthDisplay
extends CanvasLayer
## Greybox health readout: one square per point, top left.

const PIP := 22.0
const GAP := 6.0
const FULL := Color(0.85, 0.82, 0.75)
const EMPTY := Color(0.2, 0.2, 0.22, 0.8)

var _pips: Array[ColorRect] = []


func show_health(points: int, max_points: int) -> void:
	while _pips.size() < max_points:
		var pip := ColorRect.new()
		pip.size = Vector2(PIP, PIP)
		pip.position = Vector2(20.0 + _pips.size() * (PIP + GAP), 20.0)
		add_child(pip)
		_pips.append(pip)
	for i in _pips.size():
		_pips[i].visible = i < max_points
		_pips[i].color = FULL if i < points else EMPTY
