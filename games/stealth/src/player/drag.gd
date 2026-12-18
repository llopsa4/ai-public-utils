extends RefCounted
## Dragging bodies (DESIGN §9): Khai drags a knocked-out or dead guard slowly, can't use a
## weapon or crawl meanwhile, and can drop him in a hiding spot from the level data, where he
## can never be found.

const WeaponsConfig := preload("res://src/weapons/weapons_config.gd")
const HidingSpot := preload("res://src/stealth/bodies_hiding_spot.gd")

var body: Node3D
var khai: CharacterBody3D


func is_dragging() -> bool:
	return body != null and is_instance_valid(body)


## True when body is a downed guard within reach that is not already hidden.
static func can_drag(from: Node3D, candidate: Node) -> bool:
	if not is_instance_valid(candidate) or candidate.call("is_active") or candidate.get("hidden"):
		return false
	var offset := (candidate as Node3D).global_position - from.global_position
	return offset.length() <= float(WeaponsConfig.section("bodies")["drag_reach"])


## The nearest body khai can drag, or null.
static func nearest(from: Node3D, guards: Array) -> Node:
	var best: Node = null
	var best_distance := INF
	for guard: Node in guards:
		if not can_drag(from, guard):
			continue
		var distance := from.global_position.distance_to((guard as Node3D).global_position)
		if distance < best_distance:
			best = guard
			best_distance = distance
	return best


## Starts dragging. A crawling Khai rises first; with no room to rise he cannot drag.
func start(dragger: CharacterBody3D, target: Node3D) -> bool:
	if is_dragging() or not can_drag(dragger, target):
		return false
	if str(dragger.get("stance")) == "crawl":
		dragger.call("cycle_stance")
		if str(dragger.get("stance")) == "crawl":
			return false
	khai = dragger
	body = target
	khai.set("speed_factor", float(WeaponsConfig.section("bodies")["drag_speed_factor"]))
	khai.set("crawl_allowed", false)
	return true


## Keeps the body trailing behind Khai. Call every physics frame while dragging.
func update() -> void:
	if not is_dragging():
		return
	if body.call("is_active"):
		release()
		return
	var yaw := float(khai.get("facing_yaw"))
	var behind := Vector3(sin(yaw), 0.0, cos(yaw)) * float(WeaponsConfig.section("bodies")["drag_distance"])
	var at := khai.global_position + behind
	at.y = body.global_position.y
	body.global_position = at
	body.set("facing_yaw", yaw)
	var model := body.get_node_or_null("Body") as Node3D
	if model != null:
		model.rotation.y = yaw
	body.call("_stand_collision", false)


## Drops the body. In a hiding spot it is hidden for good. Returns the spot, or null.
func drop() -> Node:
	if not is_dragging():
		release()
		return null
	var spot: Node = HidingSpot.spot_at(body.get_tree(), body.global_position)
	if spot == null:
		spot = HidingSpot.spot_at(body.get_tree(), khai.global_position)
	if spot != null:
		body.set("hidden", true)
		body.visible = false
	release()
	return spot


func release() -> void:
	if khai != null and is_instance_valid(khai):
		khai.set("speed_factor", 1.0)
		khai.set("crawl_allowed", true)
	body = null
	khai = null
