extends "res://scripts/players/athlete.gd"
## You: keyboard or gamepad controls.

const BUTTONS := ["flat", "topspin", "slice", "lob", "drop"]
const SERVES := {"flat": "serve_flat", "slice": "serve_slice", "topspin": "serve_kick", "drop": "serve_under"}

var help_moving := true     # runs to the ball for you when you are not steering
var allow_serve := true
const TAP := 0.14           # a press shorter than this is a block

var _pressed_for := 0.0
var _blocking := false      # tapped: the racket meets the ball by itself
var _held := ""             # the control that is being held down


func _think(delta: float) -> void:
	var stick := Input.get_vector("left", "right", "up", "down")
	sprint = Input.is_action_pressed("sprint")
	if serving:
		_serve(stick)
		return
	if not swinging and _follow <= 0.12:
		_read_buttons(stick, delta)
	_steer(stick)


func cancel() -> void:
	super()
	_blocking = false


func _serve(stick: Vector2) -> void:
	if swinging:
		return
	if not tossing:
		want = Vector3(stick.x, 0, 0) * 2.5
		if allow_serve:
			for control in SERVES:
				if Input.is_action_just_pressed(control):
					_held = control
					toss(SERVES[control])
		return
	# Full power is riskier, so holding back is a safe second serve.
	charge = clampf(0.85 - stick.y * 0.35, 0.4, 1.0)
	var letting_go := not Input.is_action_pressed(_held)
	if letting_go and toss_time < 0.35:
		cancel()  # caught the toss
	elif letting_go or toss_time >= TOSS - 0.02:
		var error := toss_time - (TOSS - SWING) if letting_go else Shots.WORST
		swing(error, serve_aim(stick.x))


func serve_aim(steer: float) -> Vector3:
	var depth := {"serve_flat": 5.6, "serve_slice": 5.4, "serve_kick": 5.3, "serve_under": 2.7}
	return Vector3(-serve_half * 2.1 + steer * 1.45, 0, -depth[button] * end)


## Where the ball would go if you let go now, for the marker on court.
func aim_spot() -> Vector3:
	var stick := Input.get_vector("left", "right", "up", "down")
	if tossing and not swinging:
		return serve_aim(stick.x)
	if button != "" and contact and not swinging:
		return rally_aim(stick)
	return Vector3.INF


func _read_buttons(stick: Vector2, delta: float) -> void:
	if button == "":
		for control in BUTTONS:
			if Input.is_action_just_pressed(control):
				button = control
				_held = control
				charge = 0.0
				_pressed_for = 0.0
				_blocking = false
		return
	if _blocking:
		for control in BUTTONS:  # changed your mind: play a full shot after all
			if Input.is_action_just_pressed(control):
				button = control
				_held = control
				_pressed_for = 0.0
				_blocking = false
				return
		if contact.is_empty():
			cancel()
		elif contact.time <= SWING:
			charge = 0.0
			swing(0.0, _block_aim(stick), true)
		return
	_pressed_for += delta
	charge = minf(charge + delta / CHARGE_TIME, 1.0)
	var letting_go := not Input.is_action_pressed(_held)
	# Holding on for too long: the swing happens anyway, badly late.
	var forced: bool = contact and contact.time < 0.02
	if not letting_go and not forced:
		return
	if letting_go and _pressed_for < TAP and contact and contact.time > SWING + 0.14 and contact.time < 1.1:
		_blocking = true
		return
	if contact.is_empty() or contact.time > 0.9:
		if letting_go:
			cancel()  # no ball to hit yet
		return
	swing(SWING - contact.time if letting_go else Shots.WORST, rally_aim(stick))


## Blocks go back deep and near the middle, whatever the shot.
func _block_aim(stick: Vector2) -> Vector3:
	var at := rally_aim(stick)
	return at if button in ["lob", "drop"] else Vector3(stick.x * 1.6, 0, -8.6)


func rally_aim(stick: Vector2) -> Vector3:
	var x := stick.x * 3.35
	var deep := stick.y < -0.4
	var short := stick.y > 0.4
	match shot_for(button, contact.at, contact.bounces):
		"drop", "drop_volley":
			return Vector3(x, 0, -3.3 if deep else (-1.8 if short else -2.4))
		"lob", "topspin_lob":
			return Vector3(x * 0.85, 0, -10.6 if deep else (-8.5 if short else -9.9))
		"smash":
			return Vector3(x, 0, -9.0 if deep else (-4.5 if short else -7.0))
		"volley":
			return Vector3(x, 0, -9.8 if deep else (-4.5 if short else -8.0))
	return Vector3(x, 0, -10.6 if deep else (-6.2 if short else -9.2))


func _steer(stick: Vector2) -> void:
	var steering := stick != Vector2.ZERO
	var preparing := button != "" and contact
	if steering and not preparing:
		want = Vector3(stick.x, 0, stick.y) * SPRINT
		if button != "":
			want *= 0.6
		return
	if not can_play or not ball.live:
		return
	if help_moving:
		var plan := intercept(RUN, position.z < 7.0)
		if plan:
			var gap: Vector3 = plan.spot - position
			gap.y = 0
			sprint = sprint or plan.late > 0.05
			want = gap.normalized() * minf(gap.length() * 9.0, SPRINT)
	elif preparing:  # only small steps to line the ball up with the racket
		var gap: float = contact.at.x - side * end * profile.hand * SIDE - position.x
		want = Vector3(stick.x, 0, stick.y) * RUN * 0.35
		if absf(gap) < 1.6:
			want.x += clampf(gap * 7.0, -2.8, 2.8)
