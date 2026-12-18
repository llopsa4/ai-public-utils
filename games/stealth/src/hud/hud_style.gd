extends RefCounted
## The look shared by the HUD's panels: a dark plate with a light border and outlined text.

const HudConfig := preload("res://src/hud/hud_config.gd")


## A bordered plate. Pass the background colour, or a transparent one to use the standard dark.
static func panel(background: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style_data: Dictionary = HudConfig.section("style")
	var box := StyleBoxFlat.new()
	box.bg_color = background if background.a > 0.0 else HudConfig.color(style_data["panel_bg"])
	box.border_color = HudConfig.color(style_data["panel_border"])
	var width := int(style_data["border_width"])
	box.set_border_width_all(width)
	box.set_corner_radius_all(0)
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	return box


static func style_label(label: Label) -> void:
	var style_data: Dictionary = HudConfig.section("style")
	label.add_theme_font_size_override("font_size", int(style_data["font_size"]))
	label.add_theme_color_override("font_color", HudConfig.color(style_data["text"]))
	label.add_theme_color_override("font_outline_color", HudConfig.color(style_data["text_outline"]))
	label.add_theme_constant_override("outline_size", 4)
