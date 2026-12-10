class_name SelectionMarker
extends MeshInstance3D
## A translucent block laid over the selected work so the map shows what is selected. Shown with
## show_work(id) (hidden for ""); the footprint comes from WorkPicker, so it matches the click area.

const COLOR := Color(1.0, 0.85, 0.2, 0.4)

var front: Dictionary = {}


func _init() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func show_work(id: String) -> void:
	if front.is_empty():
		front = FrontMap.load_data()
	var poly := WorkPicker.footprint(id, front)
	if poly.is_empty():
		visible = false
		mesh = null
		return
	var top := float(front.wall.height) + float(front.wall.parapet_height) + 0.3
	mesh = Prism.build(poly, 0.0, top)
	visible = true
