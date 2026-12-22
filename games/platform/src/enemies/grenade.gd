class_name Grenade
extends Node3D
## A thrown stick grenade (DESIGN §12). It flies a fixed arc to a floor point the grenadier already
## showed (LandingMark), lies there for a short fuse, then its blast fills a box for a moment. It is a
## strike target while it flies or lies fused, so a shot or a blow sets it off harmlessly in the air or
## on the floor; only the blast hurts the hero (a hazard for that moment alone). It lives beside its
## thrower and outlives them. Numbers: data/enemies.json "grenadier", or "bundle" of "mg_gunner"; looks: "grenade" and
## "landing_mark" in data/fx.json.

enum State { FLIGHT, FUSE, BLAST }

const WORLD_LAYER := 1
## The hit box for shots and blows, a little larger than the body so it can be hit.
const HIT_SIZE := 0.6

var state := State.FLIGHT
## The blast's damage in whole points.
var contact_damage := 2
## Gone without hurting anyone (shot, struck, dismissed) or finished.
var spent := false
var pogo_able := false
## Blows that set it off harmlessly; tests read it.
var hits := 0
## The floor point it is flying to, or came to rest on.
var landing: Vector2
var blast_width := 3.0
var blast_height := 2.0

var _from: Vector2
var _velocity: Vector2
var _gravity: float
var _flight: float
var _fuse: float
var _blast_time: float
var _t := 0.0
var _left := 0.0
var _radius: float
var _look: Dictionary
var _body: MeshInstance3D
var _body_material: StandardMaterial3D
var _blast_box: MeshInstance3D
var _mark: LandingMark
var _blast_rect := Rect2(Enemy.FAR, Vector2.ZERO)


## `from` is the thrower's hand, `floor_point` where it will land, `spec` the thrower's data.
func _init(from := Vector2.ZERO, floor_point := Vector2.ZERO, spec: Dictionary = {}) -> void:
	_look = Fx.load_data()["grenade"]
	_radius = float(spec.get("grenade_radius", _look["radius"]))
	_from = from
	landing = floor_point
	_gravity = float(spec.get("grenade_gravity", 14.0))
	_flight = float(spec.get("flight", 1.1))
	_fuse = float(spec.get("fuse", 0.5))
	_blast_time = float(spec.get("blast_time", 0.25))
	blast_width = float(spec.get("blast_width", blast_width))
	blast_height = float(spec.get("blast_height", blast_height))
	contact_damage = int(spec.get("blast_damage", contact_damage))
	var rest := floor_point + Vector2(0.0, _radius)
	_velocity = (rest - from) / _flight + Vector2(0.0, 0.5 * _gravity * _flight)
	position = Vector3(from.x, from.y, 0.0)


func _ready() -> void:
	add_to_group(Combat.TARGETS)
	var c: Array = _look["color"]
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = Color(c[0], c[1], c[2])
	var ball := SphereMesh.new()
	ball.radius = _radius
	ball.height = _radius * 2.0
	ball.radial_segments = 10
	ball.rings = 5
	ball.material = _body_material
	_body = MeshInstance3D.new()
	_body.mesh = ball
	add_child(_body)
	_mark = LandingMark.new(blast_width, blast_height)
	add_child(_mark)
	_mark.show_at(landing, true)


func center() -> Vector2:
	return Vector2(position.x, position.y)


## Where a shot or blow can hit it.
func combat_rect() -> Rect2:
	return Rect2(center() - Vector2.ONE * HIT_SIZE * 0.5, Vector2.ONE * HIT_SIZE)


## The blast, while it lasts; nowhere before and after.
func hazard_rect() -> Rect2:
	return _blast_rect


func is_blasting() -> bool:
	return state == State.BLAST and not spent


## A shot or a blow sets it off harmlessly.
func take_strike(_direction: Vector2, _damage: int, _origin: Vector2) -> bool:
	if spent or state == State.BLAST:
		return false
	hits += 1
	if is_inside_tree():
		var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
		if fx != null:
			fx.pop(center())
	_finish()
	return true


## Its blast landed on the hero: the blast runs its course whoever it hit.
func spend() -> void:
	pass


## Out of the game at once (its thrower was reset).
func dismiss() -> void:
	_finish()


func _physics_process(delta: float) -> void:
	if spent:
		return
	match state:
		State.FLIGHT:
			_fly(delta)
		State.FUSE:
			_left -= delta
			var on := fmod(_left, 0.16) > 0.08
			_body_material.emission_enabled = on
			if _left <= 0.0:
				_explode()
		State.BLAST:
			_left -= delta
			if _left <= 0.0:
				_finish()


func _fly(delta: float) -> void:
	_t = minf(_t + delta, _flight)
	var next := _from + Vector2(_velocity.x * _t, _velocity.y * _t - 0.5 * _gravity * _t * _t)
	var wall := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(position, Vector3(next.x, next.y, 0.0), WORLD_LAYER))
	if not wall.is_empty():
		# It strikes a wall or the underside of a ledge before the marked spot and drops there.
		var at := Vector2(wall["position"].x, wall["position"].y)
		position = Vector3(at.x, at.y, 0.0)
		landing = at - Vector2(0.0, _radius)
		_rest()
		return
	position = Vector3(next.x, next.y, 0.0)
	_body.rotation.z -= delta * 9.0
	if _t >= _flight:
		_rest()


func _rest() -> void:
	state = State.FUSE
	_left = _fuse
	_mark.show_at(landing, true)
	var c: Array = _look["blink"]
	_body_material.emission = Color(c[0], c[1], c[2])


func _explode() -> void:
	state = State.BLAST
	_left = _blast_time
	remove_from_group(Combat.TARGETS)
	add_to_group(Combat.HAZARDS)
	_blast_rect = Rect2(center().x - blast_width * 0.5, landing.y, blast_width, blast_height)
	_body.visible = false
	_mark.hide_mark()
	var c: Array = _look["blink"]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(c[0], c[1], c[2], float(_look["blast_alpha"]))
	var box := BoxMesh.new()
	box.size = Vector3(blast_width, blast_height, 0.4)
	box.material = material
	_blast_box = MeshInstance3D.new()
	_blast_box.mesh = box
	_blast_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blast_box.top_level = true
	_blast_box.position = Vector3(_blast_rect.get_center().x, _blast_rect.get_center().y, Fx.BURST_Z)
	add_child(_blast_box)
	Sfx.emit(self, "blast", center())
	var fx := Fx.of(get_tree().get_first_node_in_group(Player.GROUP))
	if fx != null:
		fx.blast(Vector2(center().x, landing.y + 0.3))


func _finish() -> void:
	if spent:
		return
	spent = true
	visible = false
	remove_from_group(Combat.TARGETS)
	remove_from_group(Combat.HAZARDS)
	_blast_rect = Rect2(Enemy.FAR, Vector2.ZERO)
	queue_free()
