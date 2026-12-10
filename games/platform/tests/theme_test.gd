extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var theme := load("res://art/ui/menu_theme.tres") as Theme
	if theme == null:
		printerr("FAIL: menu theme could not be loaded")
		quit(1)
		return

	var panel := PanelContainer.new()
	panel.theme = theme
	root.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.theme_type_variation = &"MenuTitle"
	title.text = "Platform"
	column.add_child(title)
	var button := Button.new()
	button.text = "Start"
	column.add_child(button)
	button.grab_focus()

	var failures := PackedStringArray()
	var font := button.get_theme_font("font")
	if font.get_font_name() != "EB Garamond" or not font.has_char(0x00d7):
		failures.append("menu controls inherit EB Garamond, including the resolution separator")
	if title.get_theme_font_size("font_size") <= button.get_theme_font_size("font_size"):
		failures.append("menu titles are larger than button labels")
	var background := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if background == null or background.bg_color.a >= 1.0 or background.bg_color.a <= 0.0:
		failures.append("menu panel has a translucent background")
	var focus := button.get_theme_stylebox("focus") as StyleBoxFlat
	if focus == null or focus.draw_center or focus.border_width_left == 0:
		failures.append("focused buttons have a visible accent edge over the button background")
	elif focus.border_color != button.get_theme_color("font_focus_color"):
		failures.append("focused buttons use one accent for the edge and label")
	if not button.has_focus():
		failures.append("menu buttons can take focus")

	for failure in failures:
		printerr("FAIL: ", failure)
	print("Theme tests: %s" % ("PASS" if failures.is_empty() else "%d failed" % failures.size()))
	quit(0 if failures.is_empty() else 1)
