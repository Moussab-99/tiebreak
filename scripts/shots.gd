extends RefCounted
## Shot types, timing, and the maths that turns an aim point into a launch.

const Court := preload("res://scripts/court.gd")
const Physics := preload("res://scripts/ball_physics.gd")

## speed: m/s at full power. spin: rad/s, positive is topspin.
## clearance: metres above the net the shot tries to keep.
const TYPES := {
	"flat": {"name": "Flat", "speed": 37.0, "spin": 90.0, "clearance": 0.18, "risk": 1.25},
	"topspin": {"name": "Topspin", "speed": 31.0, "spin": 320.0, "clearance": 0.50, "risk": 0.85},
	"feed": {"name": "Feed", "speed": 22.0, "spin": 90.0, "clearance": 0.40, "risk": 0.0},
}

const PERFECT := 0.045  # seconds either side of the ideal release
const GOOD := 0.110
const WORST := 0.300


## `error` is release time minus ideal time: negative is early, positive is late.
static func rate_timing(error: float) -> Dictionary:
	var size := absf(error)
	var way := "Early" if error < 0.0 else "Late"
	if size <= PERFECT:
		return {"label": "Perfect", "quality": 1.0}
	if size <= GOOD:
		return {"label": "Good", "quality": remap(size, PERFECT, GOOD, 0.9, 0.65)}
	var quality := remap(minf(size, WORST), GOOD, WORST, 0.55, 0.0)
	return {"label": way if quality > 0.25 else "Too " + way.to_lower(), "quality": quality}


## Flies the ball to the ground, ignoring the net.
## Returns x = distance covered along the ground, y = height above the net tape.
static func _flight(from: Vector3, vel: Vector3, spin: Vector3) -> Vector2:
	const DT := 1.0 / 60.0
	var pos := from
	var over := 99.0
	for i in 400:
		var before := pos
		var mid := vel + Physics.accel(vel, spin) * DT * 0.5
		vel += Physics.accel(mid, spin) * DT
		pos += mid * DT
		if before.z * pos.z < 0.0:
			var at := before.lerp(pos, before.z / (before.z - pos.z))
			over = at.y - Court.net_height(at.x) - Court.BALL_RADIUS
		if pos.y <= Court.BALL_RADIUS and vel.y < 0.0:
			var f := (before.y - Court.BALL_RADIUS) / maxf(before.y - pos.y, 0.0001)
			pos = before.lerp(pos, clampf(f, 0.0, 1.0))
			break
	return Vector2(Vector2(pos.x - from.x, pos.z - from.z).length(), over)


static func _launch(dir: Vector3, speed: float, angle: float) -> Vector3:
	return dir * speed * cos(angle) + Vector3.UP * speed * sin(angle)


## Finds a launch from `from` that lands on `target`, slowing the ball down
## until it also clears the net by the shot's margin.
static func solve(from: Vector3, target: Vector3, type: String, power: float) -> Physics.State:
	var spec: Dictionary = TYPES[type]
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	var dir := flat.normalized()
	var distance := flat.length()
	var spin := Physics.topspin(dir, spec.spin)
	var speed: float = spec.speed * lerpf(0.72, 1.0, clampf(power, 0.0, 1.0))
	var best := _launch(dir, speed, 0.1)
	for attempt in 14:
		var low := deg_to_rad(-25.0)
		var high := deg_to_rad(42.0)
		if _flight(from, _launch(dir, speed, high), spin).x < distance:
			speed *= 1.12  # too slow to get there at all
			continue
		for i in 13:
			var mid := (low + high) * 0.5
			if _flight(from, _launch(dir, speed, mid), spin).x < distance:
				low = mid
			else:
				high = mid
		best = _launch(dir, speed, (low + high) * 0.5)
		if _flight(from, best, spin).y >= spec.clearance:
			break
		speed *= 0.93
	return Physics.State.new(from, best, spin)


## A shot as really played. `quality` is 0..1 timing, `strain` is 0..1 for
## stretching, sprinting and tiredness. `pull` is the sideways direction the ball
## drifts when mistimed (-1 left, +1 right).
static func play(from: Vector3, aim: Vector3, type: String, power: float, quality: float,
		strain: float, pull: float, rng: RandomNumberGenerator) -> Physics.State:
	var miss := (1.0 - quality) * 0.75 + strain * 0.45
	miss *= TYPES[type].risk * lerpf(0.85, 1.15, power)
	var target := aim
	target.x += pull * (1.0 - quality) * 1.6 + rng.randfn(0.0, 0.12 + miss * 0.9)
	target.z += rng.randfn(0.0, 0.18 + miss * 1.7)
	target.z = signf(aim.z) * maxf(absf(target.z), 2.0)
	var shot := solve(from, target, type, power * lerpf(0.45, 1.0, quality))
	if miss > 0.45:  # a badly mishit ball can also find the net
		var tilt := rng.randfn(-0.3, 1.0) * deg_to_rad(2.2) * miss
		shot.vel = shot.vel.rotated(shot.vel.cross(Vector3.UP).normalized(), tilt)
	return shot
