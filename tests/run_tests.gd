extends SceneTree
## Run with: godot --headless --path . -s tests/run_tests.gd

const Court := preload("res://scripts/court.gd")
const Physics := preload("res://scripts/ball_physics.gd")
const Shots := preload("res://scripts/shots.gd")

var passed := 0
var failed := 0


func check(ok: bool, what: String, detail := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL  ", what, "  ", detail)


## Flies a real ball (net included) to its first bounce.
func fly(s: Physics.State) -> Dictionary:
	var net := false
	for i in 2400:
		var event := Physics.step(s, 1.0 / 240.0)
		if event == Physics.NET or event == Physics.NET_CORD:
			net = true
		if event == Physics.BOUNCE:
			return {"at": s.pos, "net": net}
	return {"at": Vector3.INF, "net": net}


func _init() -> void:
	_court()
	_physics()
	_timing()
	_shots()
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _court() -> void:
	check(Court.is_in(Vector3(0, 0, -11.8), -1), "ball inside baseline is in")
	check(Court.is_in(Vector3(4.14, 0, -5), -1), "ball touching the sideline is in")
	check(not Court.is_in(Vector3(4.3, 0, -5), -1), "wide ball is out")
	check(not Court.is_in(Vector3(0, 0, -12.1), -1), "long ball is out")
	check(not Court.is_in(Vector3(0, 0, 5), -1), "ball on own side is out")
	check(is_equal_approx(Court.net_height(0), 0.914), "net is 0.914 m in the middle")


func _physics() -> void:
	# ITF rule: dropped from 2.54 m, a ball rebounds 1.35 to 1.47 m.
	var s := Physics.State.new(Vector3(0, 2.54, 5))
	fly(s)
	var peak := 0.0
	while s.vel.y > 0.0:
		Physics.step(s, 1.0 / 240.0)
		peak = maxf(peak, s.pos.y)
	check(peak > 1.30 and peak < 1.50, "drop test rebound", str(peak))

	var reach := {}
	for spin in [-200.0, 0.0, 300.0]:
		var dir := Vector3(0, 0, -1)
		reach[spin] = -fly(Physics.State.new(Vector3(0, 1, 11), Vector3(0, 5, -25),
				Physics.topspin(dir, spin))).at.z
	check(reach[300.0] < reach[0.0] and reach[0.0] < reach[-200.0],
			"topspin dips and slice floats", str(reach))

	var after := {}
	for spin in [-200.0, 400.0]:
		var b := Physics.State.new(Vector3(0, 0.03, -8), Vector3(0, -6, -18),
				Physics.topspin(Vector3(0, 0, -1), spin))
		Physics.bounce(b)
		after[spin] = -b.vel.z
	check(after[400.0] > after[-200.0], "topspin keeps more pace off the bounce", str(after))

	var low := fly(Physics.State.new(Vector3(0, 0.8, 8), Vector3(0, 0, -25)))
	check(low.net and low.at.z > 0.0, "low ball hits the net and stays on its side", str(low))
	check(not fly(Physics.State.new(Vector3(0, 1.5, 8), Vector3(0, 4, -25))).net,
			"high ball clears the net")


func _timing() -> void:
	check(Shots.rate_timing(0.02).label == "Perfect", "20 ms is perfect")
	check(Shots.rate_timing(-0.08).label == "Good", "80 ms is good")
	check(Shots.rate_timing(-0.15).label == "Early", "150 ms before is early")
	check(Shots.rate_timing(0.29).label == "Too late", "290 ms after is too late")
	check(Shots.rate_timing(0.2).quality < Shots.rate_timing(0.1).quality, "worse timing scores less")


func _shots() -> void:
	var slowest := 0
	for type in ["flat", "topspin"]:
		for from in [Vector3(0, 1, 12.5), Vector3(4, 0.5, 13.5), Vector3(-4, 1.5, 11), Vector3(1, 1, 6)]:
			for target in [Vector3(-3.3, 0, -10.4), Vector3(3.3, 0, -10.4), Vector3(0, 0, -6)]:
				for power in [0.0, 1.0]:
					var t := Time.get_ticks_usec()
					var shot := Shots.solve(from, target, type, power)
					slowest = maxi(slowest, Time.get_ticks_usec() - t)
					var end := fly(shot)
					var off := Vector2(end.at.x - target.x, end.at.z - target.z).length()
					check(not end.net and off < 0.35, "%s from %s to %s" % [type, from, target],
							"net=%s off by %.2f" % [end.net, off])
	print("slowest shot calculation: %.1f ms" % (slowest / 1000.0))

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var rate := {}
	for quality in [1.0, 0.7, 0.1]:
		var good := 0
		for i in 200:
			var end := fly(Shots.play(Vector3(1, 1, 12.5), Vector3(-3.2, 0, -9.6), "topspin",
					0.8, quality, 0.0, -1.0, rng))
			if not end.net and Court.is_in(end.at, -1):
				good += 1
		rate[quality] = good / 2.0
	print("topspin to the corner, % in by timing quality: ", rate)
	check(rate[1.0] >= 95.0, "perfect timing almost always lands in", str(rate))
	check(rate[0.7] > rate[0.1] and rate[0.1] < 60.0, "bad timing is punished", str(rate))
