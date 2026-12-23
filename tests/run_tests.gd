extends SceneTree
## Run with: godot --headless --path . -s tests/run_tests.gd

const Court := preload("res://scripts/rules/court.gd")
const Physics := preload("res://scripts/rules/ball_physics.gd")
const Shots := preload("res://scripts/rules/shots.gd")
const Score := preload("res://scripts/rules/score.gd")
const Courts := preload("res://scripts/rules/courts.gd")
const Roster := preload("res://scripts/rules/roster.gd")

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
	_touch()
	_serves()
	_surfaces()
	_score()
	_roster()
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


## Flies to the first bounce, then on to the second. Notes the highest point.
func follow(s: Physics.State) -> Dictionary:
	var out := {"net": false, "peak": 0.0, "peak2": 0.0, "at": Vector3.INF, "second": Vector3.INF, "over": 0.0}
	for i in 4000:
		var before := s.pos.z
		var event := Physics.step(s, 1.0 / 240.0)
		if before * s.pos.z < 0.0 and out.at == Vector3.INF:
			out.over = s.pos.y
		if event == Physics.NET or event == Physics.NET_CORD:
			out.net = true
		if event == Physics.BOUNCE:
			if out.at != Vector3.INF:
				out.second = s.pos
				break
			out.at = s.pos
		var key := "peak" if out.at == Vector3.INF else "peak2"
		out[key] = maxf(out[key], s.pos.y)
	return out


func _touch() -> void:
	for from in [Vector3(1, 1, 12.5), Vector3(-3, 0.6, 13), Vector3(0, 1.0, 8)]:
		var lob := follow(Shots.solve(from, Vector3(1, 0, -10.3), "lob", 1.0))
		check(not lob.net and Court.is_in(lob.at, -1) and lob.peak > 4.5, "lob is high and in", str(lob))
		var top := follow(Shots.solve(from, Vector3(1, 0, -10.0), "topspin_lob", 1.0))
		check(not top.net and Court.is_in(top.at, -1) and top.peak > 3.2, "topspin lob is high and in", str(top))
		var drop := follow(Shots.solve(from, Vector3(-2, 0, -2.4), "drop", 1.0))
		check(not drop.net and Court.is_in(drop.at, -1), "drop shot clears the net", str(drop))
		check(drop.second.z > -6.4, "drop shot bounces twice inside the service line", str(drop))
		check(drop.peak2 < 1.1, "drop shot stays low after the bounce", str(drop))
		var slice := follow(Shots.solve(from, Vector3(2, 0, -9.5), "slice", 1.0))
		var spin := follow(Shots.solve(from, Vector3(2, 0, -9.5), "topspin", 1.0))
		check(not slice.net and Court.is_in(slice.at, -1), "slice lands in", str(slice))
		check(slice.peak2 < spin.peak2 * 0.75, "slice bounces lower than topspin",
				"%.2f against %.2f" % [slice.peak2, spin.peak2])
	for from in [Vector3(1, 1.2, 3), Vector3(-2, 0.4, 2), Vector3(0, 0.8, 6)]:
		for type in ["volley", "drop_volley"]:
			var target := Vector3(-2.5, 0, -8.5) if type == "volley" else Vector3(-2.5, 0, -2.2)
			var v := follow(Shots.solve(from, target, type, 1.0))
			check(not v.net and Court.is_in(v.at, -1), "%s from %s" % [type, from], str(v))
	var smash := Shots.solve(Vector3(0, 2.7, 4), Vector3(3, 0, -7), "smash", 1.0)
	check(smash.vel.length() > 40.0, "smash is hit hard", str(smash.vel.length()))
	check(not follow(smash).net, "smash clears the net")


func _serves() -> void:
	var bend := {}
	for type in ["serve_flat", "serve_slice", "serve_kick", "serve_under"]:
		for hand in [1.0, -1.0]:
			for x in [-3.5, -2.1, -0.5]:
				var target := Vector3(x, 0, -2.8 if type == "serve_under" else -5.6)
				var from := Vector3(1, 0.9 if type == "serve_under" else 2.75, 11.7)
				var shot := Shots.solve(from, target, type, 1.0, 1.0, 1.0, hand)
				var speed := shot.vel.length() * 3.6
				var end := follow(shot)
				check(not end.net and Court.in_service_box(end.at, -1, -1), "%s to %.1f" % [type, x], str(end))
				if x == -2.1:
					# Sideways angle after the bounce compared with a straight line.
					var line: Vector3 = (end.at - from) * Vector3(1, 0, 1)
					var after: Vector3 = (end.second - end.at) * Vector3(1, 0, 1)
					bend[type + str(hand)] = [roundi(speed), snappedf(rad_to_deg(line.signed_angle_to(after, Vector3.UP)), 0.1), snappedf(end.peak2, 0.01)]
	print("serves [km/h, turn in degrees (+ left), bounce height]: ", bend)
	check(bend["serve_flat1.0"][0] > 190, "flat serve is over 190 km/h")
	check(bend["serve_slice1.0"][1] > 1.0 and bend["serve_slice-1.0"][1] < -1.0, "slice serve bends, mirrored for left-handers")
	check(bend["serve_kick1.0"][1] < 0.0, "kick serve jumps the other way")
	check(bend["serve_kick1.0"][2] > bend["serve_slice1.0"][2], "kick serve bounces higher")
	check(not Court.in_service_box(Vector3(1, 0, -5), -1, -1), "serve in the wrong box is a fault")
	check(not Court.in_service_box(Vector3(-1, 0, -6.6), -1, -1), "long serve is a fault")


func _surfaces() -> void:
	var result := {}
	for court in Courts.LIST:
		Physics.restitution = court.restitution
		Physics.friction = court.friction
		var shot := Shots.solve(Vector3(0, 1, 12.5), Vector3(0, 0, -9), "flat", 1.0)
		var speed_in := 0.0
		for i in 2000:
			speed_in = Vector2(shot.vel.x, shot.vel.z).length()
			if Physics.step(shot, 1.0 / 240.0) == Physics.BOUNCE:
				break
		result[court.name] = snappedf(Vector2(shot.vel.x, shot.vel.z).length() / speed_in, 0.01)
	print("share of pace kept after the bounce: ", result)
	check(result["Grass"] > result["Hard, day"] and result["Hard, day"] > result["Clay"], "grass is fast, clay is slow", str(result))
	Physics.restitution = 0.75
	Physics.friction = 0.60


func _give(s: Score, who: int, count: int) -> String:
	var last := ""
	for i in count:
		last = s.win_point(who)
	return last


func _score() -> void:
	var s := Score.new(6, 1)
	check(s.deuce_side(), "first point is from the deuce side")
	_give(s, 0, 1)
	check(s.point_text(0) == "15" and not s.deuce_side(), "15-0, then the advantage side")
	_give(s, 0, 2)
	check(s.point_text(0) == "40", "three points is 40")
	check(_give(s, 0, 1) == "game" and s.games[0] == 1 and s.server == 1, "game won, serve changes")
	_give(s, 0, 3)
	check(s.situation() == "Break point", "receiver at 40-0 has break point", s.situation())
	_give(s, 1, 3)
	check(s.situation() == "Deuce", "40-40 is deuce")
	_give(s, 1, 1)
	check(s.point_text(1) == "Ad" and s.point_text(0) == "40", "advantage")
	_give(s, 0, 1)
	check(s.point_text(1) == "40", "back to deuce")
	check(_give(s, 0, 2) == "game", "two clear points win from deuce")

	s = Score.new(6, 1)
	_give(s, 0, 20)
	check(s.situation() == "" and s.games[0] == 5, "5-0")
	_give(s, 0, 3)
	check(s.situation() == "Match point", "match point", s.situation())
	check(_give(s, 0, 1) == "match" and s.winner == 0, "6-0 wins a one-set match")

	s = Score.new(6, 2)
	for i in 5:
		_give(s, 0, 4)
		_give(s, 1, 4)
	_give(s, 0, 4)
	check(s.games == [6, 5] and s.winner < 0 and s.sets == [0, 0], "6-5 does not win the set")
	_give(s, 1, 4)
	check(s.tiebreak, "6-6 goes to a tiebreak")
	var first := s.server
	var order := []
	for i in 6:
		order.append(s.server == first)
		s.win_point(i % 2)
	check(order == [true, false, false, true, true, false], "tiebreak serving order", str(order))
	_give(s, 0, 3)
	check(s.tiebreak and s.situation() == "Set point", "6-3 is set point", s.situation())
	check(_give(s, 0, 1) == "set" and s.finished_sets == [[7, 6]], "tiebreak won, set is 7-6", str(s.finished_sets))
	check(s.server == 1 - first, "the tiebreak receiver serves next")
	check(_give(s, 0, 24) == "match", "two sets win a best of three")

	s = Score.new(3, 1)
	check(_give(s, 1, 12) == "match", "short match is first to three games")


func _roster() -> void:
	for p in Roster.PLAYERS:
		var ok := true
		for a in Roster.ABILITIES:
			ok = ok and p.get(a, 0) >= 50 and p[a] <= 100
		for shot in p.perk:
			ok = ok and (Shots.TYPES.has(shot) or shot == "return")
		check(ok, p.name + " has complete ratings")
