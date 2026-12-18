extends "res://src/stealth/guard.gd"
## A guard type (S6, DESIGN §10): the shared S5 guard with its type's sight profile, a route
## from data/guards.json and the Quaternius guerrilla model in place of the grey stand-in.
## Each type script names itself with type_name().

const TYPES_PATH := "res://data/guards.json"
const GuardView := preload("res://src/guards/guard_view.gd")
const BLOB_SHADOW := preload("res://src/render/blob_shadow.tscn")

## A route in data/guards.json. When set, it replaces the inline route.
@export var route_id: String = ""

var type_data: Dictionary = {}
var view: Node3D

static var _types: Dictionary = {}


static func types() -> Dictionary:
	if _types.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TYPES_PATH))
		if parsed is Dictionary:
			_types = parsed
		else:
			push_error("Cannot read guard types from " + TYPES_PATH)
	return _types


## The detection profile for a type: the default profile with the type's values laid over it.
static func type_profile(type: String) -> Dictionary:
	var merged := Config.profile("default")
	merged.merge((types()["types"][type] as Dictionary).get("profile", {}), true)
	return merged


static func route_points(id: String) -> PackedVector3Array:
	var points := PackedVector3Array()
	for point: Array in (types()["routes"] as Dictionary).get(id, []):
		points.append(Vector3(float(point[0]), float(point[1]), float(point[2])))
	return points


func type_name() -> String:
	return "guerrilla"


func _ready() -> void:
	type_data = types()["types"][type_name()]
	side = str(type_data.get("side", side))
	if route_id != "":
		route = route_points(route_id)
		if route.is_empty():
			push_error("Unknown guard route " + route_id)
	super._ready()
	# The brain holds this same dictionary, so the type's values reach it too.
	profile.merge(type_data.get("profile", {}), true)


## The guerrilla model with its clip picker and a blob shadow, on the S5 collision capsule.
func _build_stand_in() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = BODY_RADIUS
	shape.height = BODY_HEIGHT
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = BODY_HEIGHT * 0.5
	add_child(collision)

	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	view = GuardView.new()
	view.name = "Visual"
	view.model = load(str(type_data["model"]))
	view.guard = self
	_body.add_child(view)
	var shadow := BLOB_SHADOW.instantiate()
	shadow.position.y = 0.02
	_body.add_child(shadow)
