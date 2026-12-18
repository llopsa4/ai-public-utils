extends Control
## Khai's health bar in the top-left corner (DESIGN §13). It reads the level's Vitals node and
## turns red when health is low.

const HudConfig := preload("res://src/hud/hud_config.gd")
const HudStyle := preload("res://src/hud/hud_style.gd")

var vitals: Node
var label: Label
var plate: PanelContainer

var _bar: Dictionary = {}
var _health: Dictionary = {}
var _fill := ColorRect.new()
var _back := ColorRect.new()
var _text := Label.new()


func _ready() -> void:
	_bar = HudConfig.section("health_bar")
	_health = HudConfig.section("health")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	plate = PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margin := float(HudConfig.section("style")["margin"])
	plate.position = Vector2(margin, margin)
	plate.add_theme_stylebox_override("panel", HudStyle.panel())
	add_child(plate)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	plate.add_child(row)
	label = Label.new()
	label.text = str(_bar["label"])
	HudStyle.style_label(label)
	row.add_child(label)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(float(_bar["width"]), float(_bar["height"]))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.color = HudConfig.color(_bar["back_color"])
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_back)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_fill)
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	HudStyle.style_label(_text)
	_text.add_theme_font_size_override("font_size", int(HudConfig.section("style")["font_size"]) - 6)
	holder.add_child(_text)


func _process(_delta: float) -> void:
	if vitals == null or not is_instance_valid(vitals):
		vitals = get_tree().get_first_node_in_group("vitals")
	var fraction := 1.0
	var shown := 0
	if vitals != null:
		fraction = float(vitals.call("fraction"))
		shown = ceili(float(vitals.get("health")))
	_fill.position = Vector2.ZERO
	_fill.size = Vector2(float(_bar["width"]) * clampf(fraction, 0.0, 1.0), float(_bar["height"]))
	_fill.color = HudConfig.color(_bar["low_color"] if fraction <= float(_health["low_fraction"]) else _bar["fill_color"])
	_text.text = str(shown) if vitals != null else ""
