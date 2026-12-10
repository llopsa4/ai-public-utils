extends RefCounted

const Sim = preload("res://src/house_sim.gd")
const STRIDES := {
	"walk": 1.31, "run": 2.10, "crouch": 1.32, "crawl": 0.78, "shamble": 1.04, "chase": 1.53,
}
const PROFILES := {
	"cass": {
		"live": {"walk": 1.47, "run": 5.70, "crouch": 1.46, "crawl": 0.52},
		"authored": {"walk": 1.24, "crawl": 0.52},
		"clips": ["idle", "walk", "run", "crouch_idle", "crouch", "fall"],
	},
	"eli": {
		"live": {"walk": 1.47, "run": 5.70, "crouch": 1.46, "crawl": 0.50},
		"authored": {},
		"clips": ["idle", "walk", "run", "crouch_idle", "crouch", "fall", "crawl", "crawl_idle"],
	},
	"zombie": {
		"live": {"shamble": 1.33},
		"authored": {},
		"clips": ["idle", "shamble"],
	},
}
const LOOPS := ["idle", "crouch_idle", "crawl_idle", "walk", "run", "crouch", "crawl", "shamble", "chase"]
const SCRATCH_INTERVAL_TICKS := 110
# The simulation decides contact. The clip phase where the strike, release or grip shows:
# throw and attack peak hand reach, bite head lunge, takedown the grip before the pull-down.
# A survivor's hit reaction starts at the impact, on the bite's damage tick.
const CONTACT_PHASE := {"throw": 0.34, "attack": 0.37, "bite": 0.31, "takedown": 0.70, "hit": 0.0}
# Immediate actions take effect on their gesture tick, so the clip starts at contact and this
# short blend reads as the strike. Delayed actions (takedown) play their wind-up over the delay.
const ACTION_BLEND := 0.08
const TAKEDOWN_BLEND := 0.12
const PRONE_TAKEDOWN_BLEND := 0.24
const ACTION_EXIT_BLEND := 0.20

var player: AnimationPlayer
var _clip := ""
var _action_tick := -1
var _last_position: Vector2
var _speed := 0.0
var _phase := 0.0
var _falling := false
var _can_scratch := false
var _stride_overrides: Dictionary = {}
var _authored_clips: Array = []


func _init(animation_player: AnimationPlayer, at: Vector2, asset: String, use_quaternius: bool) -> void:
	player = animation_player
	_last_position = at
	_can_scratch = asset == "zombie" and use_quaternius
	if PROFILES.has(asset):
		var profile: Dictionary = PROFILES[asset]
		_stride_overrides = profile.live if use_quaternius else profile.authored
		if not use_quaternius:
			_authored_clips = profile.clips
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for name in LOOPS:
		player.get_animation(_animation_name(name)).loop_mode = Animation.LOOP_LINEAR
	_play("idle", 0.0)


func pose(actor: Dictionary, position: Vector2, tick: int, alpha: float, dt: float, turn := 0.0) -> void:
	var distance := position.distance_to(_last_position)
	_last_position = position
	if dt <= 0.0:
		return
	var zombie: bool = actor.side == "zombie"
	_speed = lerpf(_speed, distance / dt, 1.0 - exp(-dt * 19.0))
	if actor.hp <= 0:
		if not _falling:
			_falling = true
			_play("fall", 0.05)
		player.advance(dt)
		return
	var gesture: String = actor.gesture
	if zombie and gesture == "attack":
		gesture = "bite"
	var age_seconds := (tick - int(actor.gesture_tick) + alpha) * Sim.STEP
	if CONTACT_PHASE.has(gesture) and int(actor.gesture_tick) >= 0:
		var length := player.get_animation(gesture).length
		var delay := int(actor.get("gesture_delay", 0)) * Sim.STEP
		var clip_time := action_time(length * float(CONTACT_PHASE[gesture]), age_seconds, delay)
		if clip_time < length:
			if int(actor.gesture_tick) != _action_tick:
				_action_tick = actor.gesture_tick
				var blend := ACTION_BLEND
				if gesture == "takedown":
					blend = PRONE_TAKEDOWN_BLEND if _clip in ["crawl", "crawl_idle"] else TAKEDOWN_BLEND
				_play(gesture, blend)
			# Advance the blend while keeping the pose on the simulation clock.
			var elapsed := minf(dt, clip_time)
			player.seek(clip_time - elapsed)
			player.advance(elapsed)
			return
	var clip := _locomotion(actor, zombie, _speed)
	if clip == "idle":
		if _clip.begins_with("pivot_") and player.is_playing():
			player.advance(dt)
			return
		if absf(turn) > 0.52:
			_play("pivot_left" if turn < 0.0 else "pivot_right", 0.08)
			player.advance(dt)
			return
		if _clip == "scratch" and player.is_playing():
			player.advance(dt)
			return
		if _can_scratch and _clip == "idle" and posmod(tick + String(actor.id).hash(), SCRATCH_INTERVAL_TICKS) == 0:
			_play("scratch", 0.12)
			player.advance(dt)
			return
	if clip != _clip:
		var was_moving := STRIDES.has(_clip)
		var moving := STRIDES.has(clip)
		var blend := 0.12
		if CONTACT_PHASE.has(_clip):
			blend = ACTION_EXIT_BLEND
		elif was_moving and not moving:
			blend = 0.18
		elif not was_moving and moving:
			_phase = 0.12
			blend = 0.10
		_play(clip, blend)
		if moving:
			player.seek(_phase * player.current_animation_length, false)
	if STRIDES.has(clip):
		var stride := float(_stride_overrides.get(clip, STRIDES[clip]))
		var cycle_delta := distance / stride
		_phase = fposmod(_phase + cycle_delta, 1.0)
		# A small advance during blend-out avoids holding the outgoing action pose at a stop.
		player.advance(maxf(dt * 0.10, cycle_delta * player.current_animation_length))
	else:
		player.advance(dt)


# Clip time for an action age: the wind-up stretches over the simulation delay so the contact
# pose lands on the effect tick, then the follow-through plays at natural speed.
static func action_time(contact_time: float, age: float, delay: float) -> float:
	if delay > 0.0 and age < delay:
		return contact_time * age / delay
	return contact_time + age - delay


func _play(clip: String, blend: float) -> void:
	_clip = clip
	player.play(_animation_name(clip), blend)
	player.advance(0.0)


func _animation_name(clip: String) -> String:
	if clip in _authored_clips:
		return "authored_" + clip
	return clip


static func _locomotion(actor: Dictionary, zombie: bool, speed: float) -> String:
	var moving := speed > 0.16
	if zombie:
		if not moving:
			return "idle"
		return "chase" if actor.mode == "chase" else "shamble"
	match actor.stance:
		"crouch":
			return "crouch" if moving else "crouch_idle"
		"crawl":
			return "crawl" if moving else "crawl_idle"
	return ("run" if speed > 3.6 else "walk") if moving else "idle"
