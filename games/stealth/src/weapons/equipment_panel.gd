extends Control
## The equipment plate in the bottom-right corner (DESIGN §12): the selected item and its
## rounds left, the flashlight when it is on, and the prompt for the interaction key.

const HudConfig := preload("res://src/hud/hud_config.gd")
const HudStyle := preload("res://src/hud/hud_style.gd")
const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const Controls := preload("res://src/player/controls.gd")
const PROMPTS := {
	"takedown": "Take down",
	"drag": "Drag body",
	"drop": "Drop body",
	"hide": "Hide body",
}

var equipment: Node
var item_label: Label
var prompt_label: Label
var plate: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate = PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", HudStyle.panel())
	add_child(plate)
	var column := VBoxContainer.new()
	plate.add_child(column)
	item_label = Label.new()
	HudStyle.style_label(item_label)
	column.add_child(item_label)
	prompt_label = Label.new()
	HudStyle.style_label(prompt_label)
	prompt_label.add_theme_font_size_override("font_size", int(HudConfig.section("style")["font_size"]) - 6)
	column.add_child(prompt_label)


func _process(_delta: float) -> void:
	if not is_instance_valid(equipment) or not equipment.is_inside_tree():
		equipment = get_tree().get_first_node_in_group("equipment")
	plate.visible = equipment != null
	if equipment == null:
		return
	var current := str(equipment.call("item"))
	var rounds := int((equipment.get("ammo") as Dictionary)[current])
	var text := str(WeaponsConfig.item(current)["label"])
	if rounds >= 0:
		text += "  %d" % rounds
	if equipment.get("flashlight_on"):
		text += "   LIGHT"
	item_label.text = text
	var empty := rounds == 0
	item_label.add_theme_color_override("font_color", WeaponsConfig.color(WeaponsConfig.section("panel")["empty_color"])
		if empty else HudConfig.color(HudConfig.section("style")["text"]))
	var action := str(equipment.call("interaction"))
	prompt_label.visible = PROMPTS.has(action)
	if prompt_label.visible:
		prompt_label.text = "[%s] %s" % [Controls.interact_label(), PROMPTS[action]]
	var margin := float(HudConfig.section("style")["margin"])
	plate.reset_size()
	plate.position = Vector2(size.x - margin - plate.size.x, size.y - margin - plate.size.y)
