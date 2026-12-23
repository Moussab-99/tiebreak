extends RefCounted
## Shot types, timing, and the maths that turns an aim point into a launch.

const Court := preload("res://scripts/rules/court.gd")
const Physics := preload("res://scripts/rules/ball_physics.gd")

## speed: m/s at full power. spin: rad/s, positive is topspin, negative backspin.
## curve: sidespin that bends the flight. kick: spin that jumps sideways on the bounce.
## clearance: metres above the net the shot tries to keep.
## angle: launch angle in degrees, for touch shots where height matters and not pace.
const TYPES := {
	"flat": {"name": "Flat", "speed": 38.0, "spin": 90.0, "clearance": 0.18, "risk": 1.25},
	"topspin": {"name": "Topspin", "speed": 32.0, "spin": 320.0, "clearance": 0.50, "risk": 0.85},
	"slice": {"name": "Slice", "speed": 24.0, "spin": -190.0, "clearance": 0.16, "risk": 0.75},
	"lob": {"name": "Lob", "angle": 52.0, "spin": -60.0, "clearance": 1.5, "risk": 0.80},
	"topspin_lob": {"name": "Topspin lob", "angle": 45.0, "spin": 330.0, "clearance": 1.5, "risk": 1.05},
	"drop": {"name": "Drop shot", "angle": 19.0, "spin": -260.0, "clearance": 0.18, "risk": 0.55},
	"volley": {"name": "Volley", "speed": 25.0, "spin": -60.0, "clearance": 0.15, "risk": 0.80},
	"drop_volley": {"name": "Drop volley", "angle": 14.0, "spin": -160.0, "clearance": 0.15, "risk": 0.55},
	"smash": {"name": "Smash", "speed": 45.0, "spin": 60.0, "clearance": 0.15, "risk": 1.0},
	"serve_flat": {"name": "Flat serve", "speed": 60.0, "spin": 90.0, "clearance": 0.10, "risk": 0.95},
	"serve_slice": {"name": "Slice serve", "speed": 50.0, "spin": 110.0, "curve": 260.0, "clearance": 0.14, "risk": 0.70},
	"serve_kick": {"name": "Kick serve", "speed": 43.0, "spin": 330.0, "curve": 60.0, "kick": 260.0, "clearance": 0.45, "risk": 0.50},
	"serve_under": {"name": "Underarm serve", "angle": 24.0, "spin": -230.0, "curve": 60.0, "clearance": 0.18, "risk": 0.45},
	"feed": {"name": "Feed", "speed": 22.0, "spin": 90.0, "clearance": 0.40, "risk": 0.0},
	"feed_net": {"name": "Feed", "speed": 27.0, "spin": 120.0, "clearance": 0.45, "risk": 0.0},
	"feed_high": {"name": "Feed", "angle": 48.0, "spin": 0.0, "clearance": 1.0, "risk": 0.0},
}

const PERFECT := 0.045  # seconds either side of the ideal release
const GOOD := 0.110
const WORST := 0.300


## `error` is release time minus ideal time: negative is early, positive is late.
static func rate_timing(error: float) -> Dictionary:
	var size := absf(error)
	var way := "Early" if error < 0.0 else "Late"
	if size <= PERFECT:
		return {"label": "Perfect", "quality": 1.0, "error": error}
	if size <= GOOD:
		return {"label": "Good", "quality": remap(size, PERFECT, GOOD, 0.9, 0.65), "error": error}
	var quality := remap(minf(size, WORST), GOOD, WORST, 0.55, 0.0)
	return {"label": way if quality > 0.25 else "Too " + way.to_lower(), "quality": quality, "error": error}


## Flies the ball to the ground, ignoring the net. Returns the landing x and z,
## with y holding the height above the net tape as it crossed.
static func _flight(from: Vector3, vel: Vector3, spin: Vector3) -> Vector3:
	const DT := 1.0 / 60.0
	var pos := from
	var over := 99.0
	for i in 420:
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
	return Vector3(pos.x, over, pos.z)


static func _launch(dir: Vector3, speed: float, angle: float) -> Vector3:
	return dir * speed * cos(angle) + Vector3.UP * speed * sin(angle)


static func _length(from: Vector3, land: Vector3) -> float:
	return Vector2(land.x - from.x, land.z - from.z).length()


## Fixed launch angle, solving for speed. Goes steeper until it clears the net.
static func _by_angle(from: Vector3, dir: Vector3, distance: float, spin: Vector3,
		degrees: float, clearance: float) -> Vector3:
	var best := Vector3.ZERO
	for attempt in 12:
		var angle := deg_to_rad(minf(degrees + attempt * 4.0, 68.0))
		var low := 2.0
		var high := 55.0
		for i in 13:
			var mid := (low + high) * 0.5
			if _length(from, _flight(from, _launch(dir, mid, angle), spin)) < distance:
				low = mid
			else:
				high = mid
		best = _launch(dir, (low + high) * 0.5, angle)
		if _flight(from, best, spin).y >= clearance:
			break
	return best


## Wanted speed, solving for angle. Slows down until it clears the net.
static func _by_speed(from: Vector3, dir: Vector3, distance: float, spin: Vector3,
		speed: float, clearance: float) -> Vector3:
	for attempt in 16:
		var low := deg_to_rad(-30.0)
		var high := deg_to_rad(42.0)
		if _length(from, _flight(from, _launch(dir, speed, high), spin)) < distance:
			speed *= 1.12  # too slow to get there at all
			continue
		for i in 13:
			var mid := (low + high) * 0.5
			if _length(from, _flight(from, _launch(dir, speed, mid), spin)) < distance:
				low = mid
			else:
				high = mid
		var best := _launch(dir, speed, (low + high) * 0.5)
		if _flight(from, best, spin).y >= clearance:
			return best
		speed *= 0.93
	return _by_angle(from, dir, distance, spin, 35.0, minf(clearance, 0.15))


## Finds a launch from `from` that lands on `target` and clears the net.
## `pace` and `spin_scale` come from the player, `hand` is -1 for left-handers.
static func solve(from: Vector3, target: Vector3, type: String, power: float,
		pace := 1.0, spin_scale := 1.0, hand := 1.0) -> Physics.State:
	var spec: Dictionary = TYPES[type]
	var curve: float = spec.get("curve", 0.0) * hand
	var aim := target
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var rounds := 4 if curve != 0.0 else 1
	for i in rounds:
		var flat := Vector3(aim.x - from.x, 0, aim.z - from.z)
		var dir := flat.normalized()
		spin = Physics.topspin(dir, spec.spin * spin_scale) + Vector3.UP * curve \
				+ dir * spec.get("kick", 0.0) * hand
		if spec.has("angle"):
			vel = _by_angle(from, dir, flat.length(), spin, spec.angle, spec.clearance)
		else:
			var speed: float = spec.speed * pace * lerpf(0.72, 1.0, clampf(power, 0.0, 1.0))
			vel = _by_speed(from, dir, flat.length(), spin, speed, spec.clearance)
		if i < rounds - 1:  # aim off to allow for the bend
			var land := _flight(from, vel, spin)
			aim += Vector3(target.x - land.x, 0, target.z - land.z)
	return Physics.State.new(from, vel, spin)


## A shot as really played. `quality` is 0..1 timing, `strain` is 0..1 for
## stretching, sprinting and tiredness, `pull` is the sideways direction the ball
## drifts when mistimed. `who` holds skill (0..1), pace, spin and hand.
static func play(from: Vector3, aim: Vector3, type: String, power: float, quality: float,
		strain: float, pull: float, rng: RandomNumberGenerator, who := {}) -> Physics.State:
	var skill: float = who.get("skill", 0.85)
	var miss := (1.0 - quality) * 0.75 + strain * 0.45
	miss *= TYPES[type].risk * lerpf(0.85, 1.15, power) * lerpf(1.9, 0.7, skill)
	var serve := type.begins_with("serve")
	var target := aim
	var wide := (1.0 - quality) * (0.9 if serve else 1.6)
	target.x += pull * wide + rng.randfn(0.0, 0.12 + miss * 0.9)
	target.z += rng.randfn(0.0, 0.18 + miss * 1.7)
	if not TYPES[type].has("angle"):  # a stretched player cannot drive the ball deep
		target.z -= signf(aim.z) * strain * 3.0
	target.z = signf(aim.z) * maxf(absf(target.z), 1.2)
	var shot := solve(from, target, type, power * lerpf(0.45, 1.0, quality) * (1.0 - strain * 0.6),
			who.get("pace", 1.0), who.get("spin", 1.0), who.get("hand", 1.0))
	if miss > 0.45:  # a badly mishit ball can also find the net
		var tilt := rng.randfn(-0.3, 1.0) * deg_to_rad(1.4 if serve else 2.2) * miss
		shot.vel = shot.vel.rotated(shot.vel.cross(Vector3.UP).normalized(), tilt)
	return shot
