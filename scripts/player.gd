extends Node3D
## The player you control: running, stamina, charging and timing a shot.

const Court := preload("res://scripts/court.gd")
const Shots := preload("res://scripts/shots.gd")
const Model := preload("res://scripts/player_model.gd")
const Ball := preload("res://scripts/ball.gd")

signal hit(info: Dictionary)
signal released(rating: Dictionary)

const RUN := 5.4
const SPRINT := 7.4
const GRIP := 26.0          # acceleration, m/s^2
const REACH := 1.45         # comfortable sideways reach
const STRETCH := 2.15       # furthest lunge
const SWING := 0.16         # seconds from release to contact at ideal timing
const CHARGE_TIME := 0.75   # seconds to full power
const FRONT := 0.45         # contact is this far in front of the body

var ball: Ball
var rng := RandomNumberGenerator.new()
var velocity := Vector3.ZERO
var stamina := 1.0
var charge := 0.0
var shot_type := ""         # set while a shot button is held or a swing is running
var swinging := false
var contact := {}           # where and when the ball reaches the player
var side := 1.0
var _model: Model
var _rating := {}
var _error := 0.0
var _aim := Vector3.ZERO
var _to_contact := 0.0
var _swing_length := SWING
var _follow := 0.0
var _swing_pose := -1.0
var _ready_pose := 1.0
var _height := 1.0
var _lift := 0.4


func _ready() -> void:
	_model = Model.new()
	add_child(_model)


func reset(at: Vector3) -> void:
	position = at
	velocity = Vector3.ZERO
	stamina = 1.0
	_cancel()


func _cancel() -> void:
	shot_type = ""
	charge = 0.0
	swinging = false


## Seconds until the button should be released, or INF when no ball is coming.
func time_to_ideal() -> float:
	return contact.time - SWING if contact else INF


## Finds when the predicted ball path passes the player.
func _find_contact() -> Dictionary:
	if not ball.live or ball.path.is_empty() or ball.state.vel.z <= 0.0:
		return {}
	var points: PackedVector3Array = ball.path.pos
	var bounces: PackedInt32Array = ball.path.bounces
	var plane := position.z - FRONT
	var first := int(ball.path_age / ball.path.dt)
	for i in range(maxi(first, 0), points.size() - 1):
		if points[i].z <= plane and points[i + 1].z > plane:
			if bounces[i + 1] >= 2:
				return {}
			return {"time": maxf(i * ball.path.dt - ball.path_age, 0.0), "at": points[i + 1]}
	return {}


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("left", "right", "up", "down")
	contact = _find_contact()
	if contact and not swinging:
		var offset: float = contact.at.x - position.x
		if absf(offset) > 0.12:
			side = signf(offset)

	if not swinging and _follow <= 0.0:
		_read_buttons(stick, delta)
	_move(stick, delta)
	if swinging:
		_run_swing(delta)
	_animate(delta)


func _read_buttons(stick: Vector2, delta: float) -> void:
	if shot_type == "":
		for type in ["flat", "topspin"]:
			if Input.is_action_just_pressed(type):
				shot_type = type
				charge = 0.0
		return
	charge = minf(charge + delta / CHARGE_TIME, 1.0)
	var letting_go := not Input.is_action_pressed(shot_type)
	# Holding on for too long: the swing happens anyway, badly late.
	var forced: bool = contact and contact.time < 0.02
	if not letting_go and not forced:
		return
	if contact.is_empty() or contact.time > 0.9:
		if letting_go:
			_cancel()  # no ball to hit yet
		return
	_error = SWING - contact.time if not forced else Shots.WORST
	_rating = Shots.rate_timing(_error)
	_aim = Vector3(stick.x * 3.35, 0, -9.2)
	_aim.z = -10.6 if stick.y < -0.4 else (-6.2 if stick.y > 0.4 else -9.2)
	_to_contact = contact.time
	_swing_length = maxf(contact.time, 0.05)
	swinging = true
	released.emit(_rating)


func _move(stick: Vector2, delta: float) -> void:
	var sprinting := Input.is_action_pressed("sprint") and stick != Vector2.ZERO and stamina > 0.02
	var top := SPRINT if sprinting else RUN
	top *= lerpf(0.82, 1.0, clampf(stamina * 3.0, 0.0, 1.0))
	var want := Vector3(stick.x, 0, stick.y) * top
	if shot_type != "":
		want *= 0.35 if not swinging else 0.1
		if contact:  # small steps to line the ball up with the racket
			var gap: float = contact.at.x - side * 0.85 - position.x
			if absf(gap) < 1.6:
				want.x += clampf(gap * 7.0, -2.6, 2.6)
	elif _follow > 0.0:
		want *= 0.5
	velocity = velocity.move_toward(want, GRIP * delta)
	position += velocity * delta
	position.x = clampf(position.x, -9.5, 9.5)
	position.z = clampf(position.z, 0.9, 18.5)
	if sprinting and velocity.length() > RUN * 0.8:
		stamina = maxf(stamina - delta * 0.14, 0.0)
	else:
		stamina = minf(stamina + delta * 0.09, 1.0)


func _run_swing(delta: float) -> void:
	_to_contact -= delta
	if ball.live and ball.state.vel.z > 0.0 and ball.state.pos.z < position.z - FRONT:
		if _to_contact < -0.25:
			_finish()
		return
	if ball.live and ball.state.vel.z > 0.0:
		var at := ball.state.pos
		var gap := absf(at.x - position.x)
		if gap <= STRETCH and at.y < 2.9:
			var strain := clampf((gap - REACH) / (STRETCH - REACH), 0.0, 1.0) * 0.8
			strain += clampf((velocity.length() - 4.5) / 4.0, 0.0, 0.4)
			strain += clampf(0.35 - stamina, 0.0, 0.35)
			strain += clampf(at.y - 1.7, 0.0, 0.5) + clampf(0.35 - at.y, 0.0, 0.3)
			strain = clampf(strain, 0.0, 1.0)
			# Early pulls the ball across the body, late pushes it the other way.
			var pull := -side if _error < 0.0 else side
			var shot := Shots.play(at, _aim, shot_type, charge, _rating.quality, strain, pull, rng)
			hit.emit({"shot": shot, "type": shot_type, "rating": _rating, "power": charge})
	_finish()


func _finish() -> void:
	_cancel()
	_follow = 0.34


func _animate(delta: float) -> void:
	if contact and _follow <= 0.0:
		_height = lerpf(_height, clampf(contact.at.y, 0.2, 2.3), minf(delta * 12.0, 1.0))
	if shot_type != "":
		_lift = 0.75 if shot_type == "topspin" else 0.30
	var ready := 0.0
	if swinging:
		_swing_pose = lerpf(_swing_pose, clampf(-_to_contact / _swing_length, -1.0, 0.0), 0.6)
	elif _follow > 0.0:
		_follow -= delta
		_swing_pose = clampf(1.0 - _follow / 0.34, 0.0, 1.0)
	elif shot_type != "":
		_swing_pose = -1.0
	else:
		ready = 1.0
	_ready_pose = move_toward(_ready_pose, ready, delta * (9.0 if ready < 0.5 else 4.0))
	_model.pose(delta, velocity, _swing_pose, _ready_pose, side, _height, _lift)
