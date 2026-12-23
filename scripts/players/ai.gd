extends "res://scripts/players/athlete.gd"
## The computer player. Its level sets speed, timing, pace and judgement; its
## profile sets the style: how often it attacks, slices, drops or comes in.

var level: Dictionary
var first_serve := true
var home := Vector3.ZERO
var at_net := false

var _seen := 0.0
var _path_id := {}
var _plan := {}
var _replan := 0.0
var _leave := false
var _error := 0.0
var _wait := 0.0
var _target := Vector3.ZERO


func set_level(l: Dictionary) -> void:
	level = l
	speed_scale = l.speed
	pace_scale = l.pace
	serve_scale = l.serve
	grip = l.grip


func place(at: Vector3) -> void:
	super(at)
	home = Vector3(0, 0, 12.7 * end)
	at_net = false
	_plan = {}
	_wait = rng.randf_range(1.0, 1.6)


func _think(delta: float) -> void:
	if serving:
		_serve(delta)
		return
	if swinging:
		return
	if not can_play or not ball.live:
		_seen = 0.0
		_plan = {}
		_go(home, 0.75)
		return
	_seen += delta
	if _seen < level.react + (0.20 if returning else 0.0):
		_go(home, 0.5)
		return
	_look(delta)
	if _leave:
		return
	if _plan:
		_go(_plan.spot, 1.0)
		sprint = _plan.late > -0.1 and _plan.time < 1.2
	_hit()


func _go(to: Vector3, effort: float) -> void:
	var gap := to - position
	gap.y = 0
	want = gap.normalized() * minf(gap.length() * 8.0, SPRINT * effort)


## Reads the flight again after every bounce, and now and then in between.
func _look(delta: float) -> void:
	_replan -= delta
	if not is_same(_path_id, ball.path):
		_path_id = ball.path
		_replan = 0.0
		var land: Vector3 = ball.path.landing
		# Judge whether it is going out. Weaker players hit balls they should leave.
		if ball.path.bounces[0] == 0 and land != Vector3.INF:
			var out := not returning and not Court.is_in(land, end)
			var obvious := absf(land.x) > Court.SINGLES_HALF + 0.5 or land.z * end > Court.HALF_LENGTH + 0.7
			if out and button == "":
				_leave = rng.randf() < (level.smart if obvious else level.smart * 0.6)
			else:
				_leave = false
	if _replan <= 0.0 and button == "":
		_replan = 0.12
		_plan = intercept(RUN * speed_scale, position.z * end < 7.5 or at_net)


func _hit() -> void:
	if contact.is_empty():
		return
	if button == "" and contact.time < 0.6:
		_choose()
		_error = rng.randfn(0.0, level.sigma) * lerpf(1.35, 0.8, inverse_lerp(70.0, 99.0, rating_for(button)))
	if button != "" and contact.time <= SWING:
		if absf(contact.at.x - position.x) > STRETCH + 0.3:
			return
		_maybe_miss()
		swing(_error, _target)


## Human error: more likely on the run, against pace, and when going for a lot.
func _maybe_miss() -> void:
	var risk: float = level.miss * lerpf(1.5, 0.75, inverse_lerp(70.0, 99.0, rating_for(button)))
	var load := 1.0
	load += clampf((velocity.length() - 3.0) / 3.0, 0.0, 1.0) * 1.8
	load += clampf((ball.state.vel.length() - 14.0) / 16.0, 0.0, 1.6)
	load += clampf(absf(contact.at.x - position.x) - REACH, 0.0, 0.8) * 2.5
	load += 0.5 if button in ["flat", "drop"] else 0.0
	load += clampf(0.4 - stamina, 0.0, 0.4) * 2.0
	if rng.randf() > risk * load:
		return
	var r := rng.randf()
	if r < 0.42:
		_dump = true
	elif r < 0.75:
		_target.z = (Court.HALF_LENGTH + rng.randf_range(0.4, 1.8)) * -end
	else:
		var way := signf(_target.x) if _target.x != 0.0 else 1.0
		_target.x = way * (Court.SINGLES_HALF + rng.randf_range(0.3, 1.2))


# ---------------------------------------------------------------- tactics

func _open_side() -> float:
	var x := opponent.position.x
	if absf(x) < 0.6:
		return -1.0 if rng.randf() < 0.5 else 1.0
	return -signf(x)


func _choose() -> void:
	var at: Vector3 = contact.at
	var away := _open_side()
	var spread: float = level.spread
	var good: bool = rng.randf() < level.smart
	var pushed := velocity.length() > 4.6 * speed_scale or absf(at.x - position.x) > REACH
	var rival_in := absf(opponent.position.z) < 6.5
	var rival_back := absf(opponent.position.z) > 11.5
	var inside := absf(position.z) < 11.8
	charge = rng.randf_range(0.55, 0.9)
	button = "topspin"
	_target = Vector3(away * rng.randf_range(1.2, 3.2) * spread, 0, rng.randf_range(8.4, 9.9))

	if contact.bounces == 0 and absf(at.z) < 9.0:
		button = "flat"
		charge = 0.8
		_target = Vector3(away * 3.0 * spread, 0, 7.5 if at.y > 1.95 else 8.6)
		if at.y < 1.9 and rival_back and rng.randf() < profile.drops + 0.1:
			button = "drop"
			_target = Vector3(away * 2.6 * spread, 0, 2.4)
	elif rival_in and good:
		if rng.randf() < 0.38:
			button = "lob"
			charge = 0.4 if pushed else 0.9
			_target = Vector3(away * 1.5, 0, 9.8)
		else:
			charge = 0.9
			_target = Vector3(away * 3.4 * spread, 0, 7.8)
	elif pushed:
		var r := rng.randf()
		charge = 0.45
		_target = Vector3(-signf(position.x) * rng.randf_range(0.0, 2.2), 0, 9.4)
		if r < 0.30 + profile.slices:
			button = "slice"
		elif r < 0.50 + profile.slices and good:
			button = "lob"
			_target.z = 9.8
	elif inside and rival_back and at.y > 0.5 and rng.randf() < profile.drops * lerpf(0.4, 1.0, level.smart):
		button = "drop"
		_target = Vector3(away * rng.randf_range(1.5, 3.0), 0, 2.5)
	elif rng.randf() < profile.attack * (1.0 if inside else 0.45):
		button = "flat"
		charge = rng.randf_range(0.8, 1.0)
		_target = Vector3(away * rng.randf_range(2.7, 3.6) * spread, 0, 9.4)
	elif rng.randf() < profile.slices:
		button = "slice"
		_target.z = 9.6
	elif not good or rng.randf() < 0.4:
		_target.x = -_target.x  # behind the opponent, or simply not the best choice
	_target.z *= -end

	var strong := button == "flat" or (button == "slice" and inside)
	var come_in: bool = inside and strong and not returning and rng.randf() < profile.net + 0.25
	at_net = at_net and position.z * end < 7.0 or come_in
	home = Vector3(_target.x * (0.25 if at_net else -0.18), 0, (3.4 if at_net else 12.7) * end)


func _serve(delta: float) -> void:
	if swinging:
		return
	if not tossing:
		_wait -= delta
		if _wait > 0.0:
			return
		var r := rng.randf()
		var big: float = inverse_lerp(75.0, 99.0, profile.serve)
		if first_serve:
			toss("serve_flat" if r < 0.45 + big * 0.25 else ("serve_slice" if r < 0.85 else "serve_kick"))
			charge = rng.randf_range(0.8, 1.0)
		else:
			toss("serve_kick" if r < 0.65 else "serve_slice")
			charge = rng.randf_range(0.3, 0.5)
		_error = rng.randfn(0.0, level.sigma) * (1.25 if first_serve else 0.6)
		return
	if toss_time >= TOSS - SWING:
		var spot: float = [0.6, 2.1, 3.5][rng.randi() % 3]
		spot = lerpf(2.1, spot, level.spread * (1.0 if first_serve else 0.6))
		var aim := Vector3(-serve_half * spot, 0, -5.4 * end)
		var skill := inverse_lerp(75.0, 99.0, profile.serve)
		var risk: float = lerpf(0.40, 0.29, skill) if first_serve else level.miss * 0.9
		if rng.randf() < risk:
			if rng.randf() < 0.45:
				_dump = true
			else:
				aim.z = -(Court.SERVICE_LINE + rng.randf_range(0.3, 1.1)) * end
		swing(_error, aim)
		at_net = first_serve and rng.randf() < profile.net * 0.35
		home = Vector3(-serve_half * 0.3, 0, (4.0 if at_net else 12.7) * end)
