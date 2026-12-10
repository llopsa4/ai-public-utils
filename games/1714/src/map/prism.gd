class_name Prism
extends RefCounted
## Builds a flat-shaded vertical prism from a ground polygon (x, z): a top face at y1 and, when
## y1 > y0, side walls down to y0. Used for the greybox ground, ramparts and landmarks.


static func build(polygon: PackedVector2Array, y0: float, y1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx := Geometry2D.triangulate_polygon(polygon)
	for i in range(0, idx.size(), 3):
		_tri(st, _v(polygon[idx[i]], y1), _v(polygon[idx[i + 1]], y1), _v(polygon[idx[i + 2]], y1), Vector3.UP)
	if y1 > y0:
		var ccw := signed_area(polygon) > 0.0
		var n := polygon.size()
		for i in n:
			var a := polygon[i]
			var b := polygon[(i + 1) % n]
			var e := b - a
			if e.length_squared() < 0.0001:
				continue
			var out := Vector2(e.y, -e.x) if ccw else Vector2(-e.y, e.x)
			var nrm := Vector3(out.x, 0.0, out.y).normalized()
			_tri(st, _v(a, y0), _v(b, y0), _v(b, y1), nrm)
			_tri(st, _v(a, y0), _v(b, y1), _v(a, y1), nrm)
	return st.commit()


static func signed_area(polygon: PackedVector2Array) -> float:
	var s := 0.0
	var n := polygon.size()
	for i in n:
		var a := polygon[i]
		var b := polygon[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Godot treats clockwise triangles (seen from the normal's side) as front faces.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)
