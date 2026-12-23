extends Node3D
## One tennis player on court: running, stamina, serving, swinging and contact.
## human.gd and ai.gd decide what to do; this does it.

const Court := preload("res://scripts/rules/court.gd")
const Physics := preload("res://scripts/rules/ball_physics.gd")
const Shots := preload("res://scripts/rules/shots.gd")
const Model := preload("res://scripts/players/player_model.gd")
const Ball := preload("res://scripts/match/ball.gd")

signal struck(who: Node3D, info: Dictionary)
signal released(rating: Dictionary)

const RUN := 5.3
const SPRINT := 7.3
const REACH := 1.45         # comfortable sideways reach
const STRETCH := 2.00       # furthest lunge
const SWING := 0.16         # seconds from release to contact at ideal timing
const CHARGE_TIME := 0.75   # seconds to full power
const FRONT := 0.45         # contact is this far in front of the body
const SIDE := 0.85          # and this far to the side
const FOLLOW := 0.38        # length of the follow-through
const TOSS := 1.0           # seconds from toss to serve contact

var profile: Dictionary
var end := 1.0              # +1 plays from the near side, -1 from the far side
var ball: Ball
var opponent: Node3D
var rng: RandomNumberGenerator
var pace_scale := 1.0
var serve_scale := 1.0
var speed_scale := 1.0
var window_scale := 1.0     # smaller means timing has to be more exact
var grip := 24.0            # acceleration, m/s^2

var velocity := Vector3.ZERO
var want := Vector3.ZERO    # velocity the brain asks for
var sprint := false
var stamina := 1.0
var walk_to := Vector3.INF  # between points: stroll here

var can_play := false       # the ball is on its way to this player
var returning := false      # it is a serve, so it has to bounce first
var contact := {}           # {time, at, bounces} when the ball reaches the player
var side := 1.0             # +1 forehand, -1 backhand
var button := ""            # shot being prepared: flat, topspin, slice, lob, drop
var charge := 0.0
var swinging := false

var serving := false
var serve_half := 1.0       # which half of the court it serves from, in world x
var tossing := false
var toss_time := 0.0

var idle := false           # stands still: introductions
var mood: int:
	set(value):
		if _model:
			_model.mood = value
	get:
		return _model.mood if _model else Model.PLAY

var _model: Model
var _rating := {}
var _aim := Vector3.ZERO
var _to_contact := 0.0
var _swing_length := SWING
var _follow := 0.0
var _swing_pose := -1.0
var _ready_pose := 1.0
var _height := 1.0
var _lift := 0.4
var _mode := Model.GROUND
var _toss_from := Vector3.ZERO
var _hit_point := Vector3.INF
var _dump := false          # this shot goes into the net


func setup(who: Dictionary, which_end: float, the_ball: Ball, random: RandomNumberGenerator) -> void:
	profile = who
	end = which_end
	ball = the_ball
	rng = random


func _ready() -> void:
	_model = Model.new(profile)
	if end < 0.0:
		_model.rotation.y = PI
	add_child(_model)


func place(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	want = Vector3.ZERO
	walk_to = Vector3.INF
	can_play = false
	returning = false
	serving = false
	contact = {}
	cancel()
	_follow = 0.0


## The little hop when the other player hits.
func hop() -> void:
	if velocity.length() < 2.5:
		_model.split_step()


func snapshot() -> Array:
	return [position, _model.snapshot()]


func show_snapshot(shot: Array) -> void:
	position = shot[0]
	_model.show_snapshot(shot[1])


func cancel() -> void:
	button = ""
	charge = 0.0
	swinging = false
	tossing = false


## Sideways distance to something, positive on the forehand side.
func forehand_side(x: float) -> float:
	return (x - position.x) * end * profile.hand


## Seconds until the button should be released, or INF when nothing is coming.
func time_to_ideal() -> float:
	if tossing:
		return TOSS - toss_time - SWING
	return contact.time - SWING if contact else INF


func rating_for(type: String) -> float:
	match type:
		"slice", "drop", "lob", "volley":
			return profile[type]
		"topspin_lob":
			return profile.lob
		"drop_volley":
			return (profile.drop + profile.volley) / 2.0
		"smash", "serve_flat", "serve_slice", "serve_kick", "serve_under":
			return profile.serve
	return profile.forehand if side > 0.0 else profile.backhand


## The timing window is wider for a player's signature shots.
func window(type: String) -> float:
	var w: float = profile.perk.get(type, 1.0)
	if returning:
		w = maxf(w, profile.perk.get("return", 1.0))
	return w * window_scale


## Which shot a button gives, depending on where and how high the ball is.
func shot_for(pressed: String, at: Vector3, bounces: int) -> String:
	var close := absf(at.z) < 9.0
	if at.y > 1.95 and close and pressed in ["flat", "topspin", "slice"]:
		return "smash"
	if bounces == 0 and close:
		if pressed == "drop":
			return "drop_volley"
		if pressed != "lob":
			return "volley"
	if pressed == "lob" and charge >= 0.7 and bounces > 0:
		return "topspin_lob"
	return pressed


# ---------------------------------------------------------------- the ball

## Finds when the predicted ball path passes the player.
func _find_contact() -> Dictionary:
	if not can_play or not ball.live or ball.path.is_empty() or ball.state.vel.z * end <= 0.0:
		return {}
	var points: PackedVector3Array = ball.path.pos
	var bounces: PackedInt32Array = ball.path.bounces
	var plane := position.z * end - FRONT
	var first := clampi(int(ball.path_age / ball.path.dt), 0, points.size() - 1)
	if points[first].z * end > plane + 0.75:
		return {}  # already past
	for i in range(first, points.size() - 1):
		if points[i + 1].z * end > plane:
			if bounces[i + 1] >= 2 or (returning and bounces[i + 1] == 0):
				return {}
			return {"time": maxf(i * ball.path.dt - ball.path_age, 0.0), "at": points[i + 1], "bounces": bounces[i + 1]}
	return {}


## Picks the best place to meet the ball. Returns {spot, time, at, side} or {}.
func intercept(speed: float, volleys: bool) -> Dictionary:
	if ball.path.is_empty():
		return {}
	var points: PackedVector3Array = ball.path.pos
	var bounces: PackedInt32Array = ball.path.bounces
	var first := maxi(int(ball.path_age / ball.path.dt), 0)
	var best := {}
	var best_cost := INF
	for i in range(first, points.size(), 3):
		var at := points[i]
		if bounces[i] >= 2:
			break
		if at.z * end < 0.75 or at.y > 2.7 or (bounces[i] == 0 and (returning or not volleys)):
			continue
		var time: float = i * ball.path.dt - ball.path_age
		for s in [1.0, -1.0]:
			var spot := Vector3(at.x - s * end * profile.hand * SIDE, 0, at.z + FRONT * end)
			var distance := Vector2(spot.x - position.x, spot.z - position.z).length()
			var late := maxf(distance / speed + 0.12 - time, 0.0)
			var cost := late * 12.0 + absf(at.y - 1.05) * 0.9 + time * 0.35 + distance * 0.05
			if s < 0.0:
				cost += 0.12
			if at.y < 0.35:
				cost += 0.8
			if volleys and bounces[i] > 0:  # at the net, take it out of the air
				cost += 1.6
			if cost < best_cost:
				best_cost = cost
				best = {"spot": spot, "time": time, "at": at, "side": s, "late": late}
	return best


# ---------------------------------------------------------------- every tick

func _physics_process(delta: float) -> void:
	contact = _find_contact()
	if contact and not swinging:
		var offset := forehand_side(contact.at.x)
		if absf(offset) > 0.12:
			side = signf(offset)
	want = Vector3.ZERO
	sprint = false
	if tossing:
		_toss(delta)
	if walk_to != Vector3.INF:
		_walk()
	elif idle:
		pass
	else:
		_think(delta)
	_move(delta)
	if swinging:
		_run_swing(delta)
	_animate(delta)


func _think(_delta: float) -> void:
	pass


func _walk() -> void:
	var gap := walk_to - position
	gap.y = 0
	want = gap.normalized() * minf(gap.length() * 3.0, 2.8)


func _move(delta: float) -> void:
	var top := SPRINT if sprint and stamina > 0.02 else RUN
	top *= lerpf(0.86, 1.04, inverse_lerp(75.0, 99.0, profile.speed)) * speed_scale
	top *= lerpf(0.80, 1.0, clampf(stamina * 3.0, 0.0, 1.0))
	var goal := want.limit_length(top)
	if serving:
		goal.z = 0.0
	if swinging:
		goal *= 0.15
	elif _follow > 0.0:
		goal *= lerpf(1.0, 0.35, _follow / FOLLOW)
	velocity = velocity.move_toward(goal, grip * delta)
	position += velocity * delta
	position.x = clampf(position.x, -9.5, 9.5)
	position.z = clampf(position.z * end, 0.9, 18.5) * end
	if serving:  # stay between the centre mark and the sideline, behind the line
		position.x = clampf(position.x * serve_half, 0.25, 3.9) * serve_half
	var tire := lerpf(1.35, 0.75, inverse_lerp(80.0, 97.0, profile.stamina))
	if velocity.length() > RUN * 0.95:
		stamina = maxf(stamina - delta * 0.12 * tire, 0.0)
	else:
		stamina = minf(stamina + delta * 0.055, 1.0)


# ---------------------------------------------------------------- hitting

## Starts the swing. `error` is how far off the ideal moment it was, in seconds.
func swing(error: float, aim: Vector3, block := false) -> void:
	var type := button if tossing else shot_for(button, contact.at, contact.bounces)
	_rating = Shots.rate_timing(error / window(type))
	_rating.error = error
	if block:  # a safe, slow return that needs no timing
		_rating = {"label": "Block", "quality": 0.85, "error": 0.0, "block": true}
	_aim = aim
	_to_contact = TOSS - toss_time if tossing else contact.time
	_swing_length = maxf(_to_contact, 0.05)
	swinging = true
	_mode = _mode_for(type)
	released.emit(_rating)


func _mode_for(type: String) -> int:
	if type == "smash" or type in ["serve_flat", "serve_slice", "serve_kick"]:
		return Model.OVERHEAD
	if type == "serve_under":
		return Model.UNDER
	return Model.VOLLEY if type in ["volley", "drop_volley", "drop"] else Model.GROUND


func _run_swing(delta: float) -> void:
	_to_contact -= delta
	if tossing:
		if _to_contact <= 0.0:
			_strike(button, ball.position, 0.0)
		return
	var coming: bool = ball.live and can_play and ball.state.vel.z * end > 0.0
	if coming and ball.state.pos.z * end < position.z * end - FRONT:
		if _to_contact < -0.25:
			_finish()
		return
	if coming:
		var at := ball.state.pos
		var gap := absf(at.x - position.x)
		var top: float = 2.95 * profile.height / 1.85
		if gap <= STRETCH and at.y < top:
			var strain := clampf((gap - REACH) / (STRETCH - REACH), 0.0, 1.0) * 0.8
			strain += clampf((velocity.length() - 4.5) / 4.0, 0.0, 0.4)
			strain += clampf(0.35 - stamina, 0.0, 0.35)
			strain += clampf((ball.state.vel.length() - 17.0) / 40.0, 0.0, 0.35)  # pace is hard to control
			var type := shot_for(button, at, contact.get("bounces", 1))
			if type != "smash":
				strain += clampf(at.y - 1.7, 0.0, 0.5)
			strain += clampf(0.35 - at.y, 0.0, 0.3)
			if _rating.get("block", false):
				strain *= 0.45
			_strike(type, at, clampf(strain, 0.0, 1.0))
			return
	_finish()


func _strike(type: String, at: Vector3, strain: float) -> void:
	# Early pulls the ball across the body, late pushes it the other way.
	var across: float = -side * end * profile.hand
	var pull := across if _rating.error < 0.0 else -across
	var serve := type.begins_with("serve")
	var who := {
		"skill": inverse_lerp(65.0, 99.0, rating_for(type)),
		"pace": pace_scale * lerpf(0.90, 1.06, inverse_lerp(75.0, 99.0, rating_for(type))),
		"spin": profile.spin,
		"hand": profile.hand,
	}
	if serve:
		who.pace = profile.kmh / 216.0 * serve_scale
	var shot := Shots.play(at, _aim, type, charge, _rating.quality, strain, pull, rng, who)
	if _dump:  # flatten it so it meets the net below the tape
		var reach_net := absf(at.z) / maxf(absf(shot.vel.z), 1.0)
		shot.vel.y = (rng.randf_range(0.45, 0.80) - at.y) / reach_net + 0.5 * Physics.GRAVITY * reach_net
		shot.spin *= 0.2
	_dump = false
	var info := {"shot": shot, "type": type, "rating": _rating, "power": charge, "serve": serve,
			"aim": _aim, "side": side, "strain": strain}
	serving = false
	can_play = false
	returning = false
	_finish()
	struck.emit(self, info)


func _finish() -> void:
	cancel()
	_follow = FOLLOW


# ---------------------------------------------------------------- serving

func begin_serve(half: float) -> void:
	serving = true
	serve_half = half
	ball.carry(_hand_spot())


func _hand_spot() -> Vector3:
	return position + Vector3(-0.32 * end * profile.hand, 1.02, -0.38 * end)


func toss(type: String) -> void:
	button = type
	tossing = true
	toss_time = 0.0
	charge = 0.85
	side = 1.0
	_mode = _mode_for(type)
	_toss_from = _hand_spot()


func serve_height() -> float:
	return 0.85 if button == "serve_under" else 2.72 * profile.height / 1.85


func _toss(delta: float) -> void:
	toss_time += delta
	var rise := (serve_height() - _toss_from.y + 0.5 * Physics.GRAVITY * TOSS * TOSS) / TOSS
	var to := position + Vector3(0.30 * end * profile.hand, 0, -0.42 * end)
	var t := toss_time / TOSS
	ball.carry(Vector3(lerpf(_toss_from.x, to.x, t),
			_toss_from.y + rise * toss_time - 0.5 * Physics.GRAVITY * toss_time * toss_time,
			lerpf(_toss_from.z, to.z, t)))


# ---------------------------------------------------------------- looks

func _animate(delta: float) -> void:
	if serving and not tossing:
		ball.carry(_hand_spot())
	if contact and _follow <= 0.0:
		_height = lerpf(_height, clampf(contact.at.y, 0.2, 2.3), minf(delta * 12.0, 1.0))
		if button != "" and not swinging:
			_mode = _mode_for(shot_for(button, contact.at, contact.bounces))
	if button != "":
		_lift = 0.75 if button in ["topspin", "lob"] else (-0.25 if button in ["slice", "drop"] else 0.30)
	var ready := 0.0
	if swinging:
		_swing_pose = lerpf(_swing_pose, clampf(-_to_contact / _swing_length, -1.0, 0.0), 0.6)
	elif _follow > 0.0:
		_follow -= delta
		_swing_pose = clampf(1.0 - _follow / FOLLOW, 0.0, 1.0)
	elif tossing or button != "":
		_swing_pose = -1.0
	else:
		ready = 1.0
	_ready_pose = move_toward(_ready_pose, ready, delta * (7.0 if ready < 0.5 else 4.0))
	_model.look_at_point = ball.position if ball.visible else Vector3.INF
	_model.hand_target = ball.position if serving and not swinging and (not tossing or toss_time < 0.38) else Vector3.INF
	if swinging:
		if tossing:
			_hit_point = Vector3(position.x + 0.30 * end * profile.hand, serve_height(), position.z - 0.42 * end)
		elif contact:
			_hit_point = contact.at
	_model.contact_point = _hit_point if swinging or _follow > FOLLOW * 0.6 else Vector3.INF
	_model.pose(delta, velocity * Vector3(end, 1, end), _swing_pose, _ready_pose, side, _height, _lift, _mode)
