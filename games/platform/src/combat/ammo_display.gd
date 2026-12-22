class_name AmmoDisplay
extends CanvasLayer
## Greybox magazine readout under the supplies: one bar per round. While reloading the bars fill in
## amber; an empty magazine shows the reload binding. Reads the gun every frame.

const BAR := Vector2(7.0, 22.0)
const GAP := 5.0
const AT := Vector2(20.0, 90.0)
const LOADED := Color(0.85, 0.7, 0.4)
const SPENT := Color(0.2, 0.2, 0.22, 0.8)
const RELOADING := Color(0.95, 0.5, 0.15)

var gun: Gun

var _bars: Array[ColorRect] = []
var _hint := Label.new()


func _init(shown: Gun) -> void:
	gun = shown
	for i in gun.magazine:
		var bar := ColorRect.new()
		bar.size = BAR
		bar.position = AT + Vector2(i * (BAR.x + GAP), 0.0)
		add_child(bar)
		_bars.append(bar)
	_hint.position = AT + Vector2(gun.magazine * (BAR.x + GAP) + 10.0, -4.0)
	_hint.add_theme_font_size_override("font_size", 20)
	add_child(_hint)


func _ready() -> void:
	_process(0.0)


func _process(_delta: float) -> void:
	var lit := lit_bars()
	for i in _bars.size():
		_bars[i].color = SPENT if i >= lit else (RELOADING if gun.is_reloading() else LOADED)
	_hint.text = hint()


## Bars shown filled: the rounds left, or the progress of a reload.
func lit_bars() -> int:
	return floori(gun.reload_progress() * gun.magazine) if gun.is_reloading() else gun.rounds


func hint() -> String:
	if gun.is_reloading():
		return "Reloading"
	return "Reload  [%s]" % Controls.binding_hint(Controls.RELOAD) if gun.rounds == 0 else ""
