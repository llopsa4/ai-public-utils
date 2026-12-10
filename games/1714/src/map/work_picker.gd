class_name WorkPicker
extends RefCounted
## Finds the work (bastion or curtain) under a point of the map, for clicking on the 3D view. The
## footprints come from data/front.json, the same numbers FrontMap builds the greybox from, so what
## you click is what you see. Work ids match the Fortifications works: the bastions' ids and "curtain",
## the wall between the Santa Clara and Portal Nou bastions.

const CURTAIN := "curtain"
const CURTAIN_FROM := "santa_clara"
const CURTAIN_TO := "portal_nou"
## The curtain's footprint reaches this far in front of the wall line (the parapet side), metres.
const CURTAIN_FRONT := 4.0


## The ground polygon (x, z) of a work, or an empty array for an unknown id.
static func footprint(id: String, front: Dictionary) -> PackedVector2Array:
	var shape: Dictionary = front.bastion_shape
	var gh: float = shape.gorge_half
	var fl: float = shape.flank
	var sa: float = shape.salient
	var back: float = -float(front.wall.rampart_depth)
	var xs := {}
	for b in front.bastions:
		xs[str(b.id)] = float(b.x)
	if xs.has(id):
		var x: float = xs[id]
		return PackedVector2Array([Vector2(x - gh, back), Vector2(x - gh, fl), Vector2(x, sa), Vector2(x + gh, fl), Vector2(x + gh, back)])
	if id == CURTAIN and xs.has(CURTAIN_FROM) and xs.has(CURTAIN_TO):
		var x0: float = float(xs[CURTAIN_FROM]) + gh
		var x1: float = float(xs[CURTAIN_TO]) - gh
		return PackedVector2Array([Vector2(x0, back), Vector2(x0, CURTAIN_FRONT), Vector2(x1, CURTAIN_FRONT), Vector2(x1, back)])
	return PackedVector2Array()


## The work at ground point (x, z), or "" if the point is on no work.
static func work_at(point: Vector2, front: Dictionary) -> String:
	var ids: Array = [CURTAIN]
	for b in front.bastions:
		ids.append(str(b.id))
	for id in ids:
		var poly := footprint(id, front)
		if not poly.is_empty() and Geometry2D.is_point_in_polygon(point, poly):
			return id
	return ""


## Where the ray through a screen position meets the horizontal plane at height `y`, as (x, z); null
## if it never does. The camera must be in the scene tree.
static func ground_point(cam: Camera3D, screen_pos: Vector2, y: float) -> Variant:
	var hit = Plane(Vector3.UP, y).intersects_ray(cam.project_ray_origin(screen_pos), cam.project_ray_normal(screen_pos))
	if hit == null:
		return null
	return Vector2(hit.x, hit.z)
