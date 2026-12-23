extends RefCounted
## Tennis ball flight: gravity, air drag, spin curve, bounce and net contact.

const Court := preload("res://scripts/rules/court.gd")

enum { NONE, BOUNCE, ROLL, NET, NET_CORD }

const GRAVITY := 9.81
const DRAG := 0.0203       # 0.5 * air density * area * Cd / mass
const LIFT := 0.0370       # 0.5 * air density * area / mass
const INERTIA := 0.55      # hollow ball: I = 0.55 * m * r^2
const R := Court.BALL_RADIUS

## Set by the court being played on. Clay grips and bounces high, grass skids low.
static var restitution := 0.75
static var friction := 0.60


class State:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO  # radians per second

	func _init(p := Vector3.ZERO, v := Vector3.ZERO, w := Vector3.ZERO) -> void:
		pos = p
		vel = v
		spin = w


## Spin vector for a ball travelling along `dir`. Positive = topspin, negative = slice.
static func topspin(dir: Vector3, amount: float) -> Vector3:
	return Vector3.UP.cross(Vector3(dir.x, 0, dir.z).normalized()) * amount


static func accel(vel: Vector3, spin: Vector3) -> Vector3:
	var a := Vector3(0, -GRAVITY, 0)
	var speed := vel.length()
	if speed < 0.01:
		return a
	a -= vel * speed * DRAG
	var turn := spin.length()
	if turn > 1.0:
		var lift := 1.0 / (2.0 + speed / (R * turn))
		a += spin.cross(vel) / turn * speed * LIFT * lift
	return a


## Advances the ball and returns what it touched, if anything.
static func step(s: State, dt: float) -> int:
	var before := s.pos
	var mid := s.vel + accel(s.vel, s.spin) * dt * 0.5
	s.vel += accel(mid, s.spin) * dt
	s.pos += mid * dt

	if before.z * s.pos.z < 0.0:
		var hit := _net(s, before)
		if hit != NONE:
			return hit
	if s.pos.y <= R and s.vel.y < 0.0:
		return _ground(s, before, dt)
	return NONE


static func _net(s: State, before: Vector3) -> int:
	var at := before.lerp(s.pos, before.z / (before.z - s.pos.z))
	var top := Court.net_height(at.x)
	if absf(at.x) > Court.POST_X or at.y >= top + R:
		return NONE
	if at.y > top - 0.02:
		s.vel = Vector3(s.vel.x * 0.7, 1.2 + absf(s.vel.y) * 0.2, s.vel.z * 0.5)
		s.spin *= 0.4
		return NET_CORD
	s.pos = at + Vector3(0, 0, signf(before.z) * 0.06)
	s.vel = Vector3(s.vel.x * 0.3, s.vel.y * 0.3, s.vel.z * -0.1)
	s.spin *= 0.2
	return NET


static func _ground(s: State, before: Vector3, dt: float) -> int:
	var drop := before.y - s.pos.y
	var f := clampf((before.y - R) / drop, 0.0, 1.0) if drop > 0.0001 else 0.0
	s.pos = before.lerp(s.pos, f)
	s.pos.y = R
	var down := absf(s.vel.y)
	if down < 0.35:
		s.vel = Vector3(s.vel.x, 0, s.vel.z) * (1.0 - 1.2 * dt)
		return ROLL
	bounce(s)
	return BOUNCE


## Grip and slide against the court: topspin kicks forward, slice holds up.
static func bounce(s: State) -> void:
	var down := absf(s.vel.y)
	var slip := Vector3(s.vel.x, 0, s.vel.z) + s.spin.cross(Vector3(0, -R, 0))
	slip.y = 0
	var push := Vector3.ZERO
	if slip.length() > 0.001:
		var slide := friction * (1.0 + restitution) * down
		var grip := slip.length() * INERTIA / (1.0 + INERTIA)
		push = -slip.normalized() * minf(slide, grip)
	s.vel = Vector3(s.vel.x + push.x, down * restitution, s.vel.z + push.z)
	s.spin += Vector3(0, -R, 0).cross(push) / (INERTIA * R * R)


## Future path as {pos, bounces}, one entry per `dt`. Stops at the second bounce.
## `count` is how often the ball has bounced already.
static func predict(from: State, seconds: float, dt: float, count := 0) -> Dictionary:
	var s := State.new(from.pos, from.vel, from.spin)
	var pos := PackedVector3Array([s.pos])
	var bounces := PackedInt32Array([count])
	var landing := Vector3.INF
	for i in int(seconds / dt):
		var event := step(s, dt)
		if event == BOUNCE:
			count += 1
			if count == 1:
				landing = s.pos
		pos.append(s.pos)
		bounces.append(count)
		if count >= 2 or event == ROLL:
			break
	return {"pos": pos, "bounces": bounces, "landing": landing, "dt": dt}
