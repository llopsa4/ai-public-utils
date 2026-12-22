class_name WorldDisplay
extends CanvasLayer
## Greybox readouts: carried supplies under the health pips, a rest prompt near an aid station, and a
## short message line ("Rested", "Pack recovered").

const MESSAGE_TIME := 2.5

var _currency := Label.new()
var _prompt := Label.new()
var _message := Label.new()
var _message_left := 0.0


func _ready() -> void:
	_currency.position = Vector2(20.0, 54.0)
	_currency.add_theme_font_size_override("font_size", 20)
	add_child(_currency)
	for l: Label in [_prompt, _message]:
		l.anchor_left = 0.0
		l.anchor_right = 1.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 22)
		add_child(l)
	_prompt.anchor_top = 0.82
	_prompt.anchor_bottom = 0.82
	_prompt.visible = false
	_message.anchor_top = 0.2
	_message.anchor_bottom = 0.2
	_message.modulate.a = 0.0


func _process(delta: float) -> void:
	_message_left = maxf(_message_left - delta, 0.0)
	_message.modulate.a = clampf(_message_left, 0.0, 1.0)


func show_currency(amount: int) -> void:
	_currency.text = "Supplies  %d" % amount


func show_prompt(text: String) -> void:
	_prompt.visible = text != ""
	_prompt.text = text


func show_message(text: String) -> void:
	_message.text = text
	_message_left = MESSAGE_TIME
