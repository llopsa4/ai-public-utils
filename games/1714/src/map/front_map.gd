class_name FrontMap
extends Node3D
## Greybox of the Besòs-side front, built from data/front.json: ground, sea, glacis, ditch, the
## rampart with its bastions, a parapet and a few landmark blocks. Each bastion also gets a
## Marker3D at its salient, named by its id, for later units to find.

const DATA_PATH := "res://data/front.json"

var data: Dictionary = {}
var trace := PackedVector2Array()


func _ready() -> void:
	if data.is_empty():
		build(load_data())


static func load_data() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("FrontMap: cannot open " + DATA_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


## Ground rectangle in (x, z).
func ground_rect() -> Rect2:
	var g: Dictionary = data.ground
	var mn := Vector2(g.min[0], g.min[1])
	var mx := Vector2(g.max[0], g.max[1])
	return Rect2(mn, mx - mn)


## The outer line of the wall, from the sea end to the Jonqueres end, bastions included.
static func make_trace(d: Dictionary) -> PackedVector2Array:
	var shape: Dictionary = d.bastion_shape
	var gh: float = shape.gorge_half
	var fl: float = shape.flank
	var sa: float = shape.salient
	var line := PackedVector2Array([Vector2(d.trace_ends[0], 0)])
	var xs: Array = []
	for b in d.bastions:
		xs.append(float(b.x))
	xs.sort()
	for x in xs:
		line.append_array([Vector2(x - gh, 0), Vector2(x - gh, fl), Vector2(x, sa), Vector2(x + gh, fl), Vector2(x + gh, 0)])
	line.append(Vector2(d.trace_ends[1], 0))
	return line


func build(d: Dictionary) -> void:
	data = d
	trace = make_trace(d)
	var rect := ground_rect()
	var w: Dictionary = d.wall
	var x0: float = d.trace_ends[0]
	var x1: float = d.trace_ends[1]

	_add("Ground", [_rect_poly(rect.position, rect.end)], -2.0, 0.0, "ground")
	var sea_x: float = d.sea_x
	_add("Sea", [_rect_poly(rect.position, Vector2(sea_x, rect.end.y))], 0.0, 0.03, "sea")

	var inside := trace.duplicate()
	inside.append_array([Vector2(x1, rect.position.y), Vector2(x0, rect.position.y)])
	_add("City", [inside], 0.0, 0.01, "city")

	var glacis_w: float = float(d.ditch_width) + float(d.glacis_width)
	_add("Glacis", _outside_band(inside, glacis_w), 0.0, 0.02, "glacis")
	_add("Ditch", _outside_band(inside, float(d.ditch_width)), 0.0, 0.04, "ditch")

	var rampart := trace.duplicate()
	rampart.append_array([Vector2(x1, -float(w.rampart_depth)), Vector2(x0, -float(w.rampart_depth))])
	_add("Rampart", [rampart], 0.0, float(w.height), "rampart")

	var parapet: Array = []
	for band in Geometry2D.offset_polyline(trace, float(w.parapet_depth), Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
		parapet.append_array(Geometry2D.intersect_polygons(band, rampart))
	_add("Parapet", parapet, float(w.height), float(w.height) + float(w.parapet_height), "parapet")

	for lm in d.landmarks:
		var c := Vector2(lm.pos[0], lm.pos[1])
		var half := Vector2(lm.size[0], lm.size[2]) * 0.5
		_add(_node_name(lm.id), [_rect_poly(c - half, c + half)], 0.0, float(lm.size[1]), "landmark")

	var sa: float = d.bastion_shape.salient
	for b in d.bastions:
		var m := Marker3D.new()
		m.name = _node_name(b.id)
		m.position = Vector3(b.x, float(w.height), sa)
		add_child(m)


func _outside_band(inside: PackedVector2Array, width: float) -> Array:
	var out: Array = []
	for band in Geometry2D.offset_polyline(trace, width, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
		out.append_array(Geometry2D.clip_polygons(band, inside))
	return out


func _add(node_name: String, polys: Array, y0: float, y1: float, color_key: String) -> void:
	var mat := StandardMaterial3D.new()
	var c: Array = data.colors[color_key]
	mat.albedo_color = Color(c[0], c[1], c[2])
	mat.roughness = 1.0
	var holder := Node3D.new()
	holder.name = node_name
	add_child(holder)
	for p in polys:
		var poly: PackedVector2Array = p
		if poly.size() < 3:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = Prism.build(poly, y0, y1)
		mi.material_override = mat
		holder.add_child(mi)


static func _rect_poly(mn: Vector2, mx: Vector2) -> PackedVector2Array:
	return PackedVector2Array([mn, Vector2(mx.x, mn.y), mx, Vector2(mn.x, mx.y)])


static func _node_name(id: String) -> String:
	return id.to_pascal_case()
