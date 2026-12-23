extends "res://scripts/arena.gd"
## A full match: serves, faults, lets, points, games, sets.

const Score := preload("res://scripts/score.gd")

enum { READY, RALLY, OVER, DONE }

var far: Ai
var players: Array[Athlete] = []
var score: Score
var phase := READY
var serve_number := 1
var rally := 0               # shots hit in this point
var stats := []
var history: Array[String] = []   # how each point ended, used by the tests

var _last: Athlete           # who hit the ball last
var _bounces := 0
var _is_serve := false
var _clipped := false        # the serve touched the net cord
var _half := 1.0
var _clock := 0.0
var _served_type := ""
var _pending := ""           # "point" or "serve" after the pause


func _ready() -> void:
	super()
	far = Ai.new()
	far.setup(Roster.PLAYERS[config.rival], -1.0, ball, rng)
	far.set_level(Roster.LEVELS[config.level])
	add_child(far)
	if near is Ai:
		(near as Ai).set_level(Roster.LEVELS[config.get("near_level", config.level)])
	else:
		(near as Human).help_moving = config.help
		near.window_scale = Roster.LEVELS[config.level].window
	near.opponent = far
	far.opponent = near
	players = [near, far]
	for p in players:
		p.struck.connect(_struck)
		stats.append({"points": 0, "aces": 0, "double_faults": 0, "winners": 0, "errors": 0,
				"fastest": 0, "first_in": 0, "first_total": 0, "shots": {}})
	score = Score.new(config.games, config.sets, rng.randi() % 2)
	_new_point()


func _server() -> Athlete:
	return players[score.server]


func _new_point() -> void:
	serve_number = 1
	_set_up_serve()


func _spots() -> Array[Vector3]:
	var server := _server()
	var half := server.end * (1.0 if score.deuce_side() else -1.0)
	var out: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	out[score.server] = Vector3(half * 0.9, 0, 12.15 * server.end)
	out[1 - score.server] = Vector3(-half * 3.3, 0, -13.2 * server.end)
	return out


func _set_up_serve() -> void:
	phase = READY
	rally = 0
	_bounces = 0
	_clipped = false
	_last = null
	var server := _server()
	_half = server.end * (1.0 if score.deuce_side() else -1.0)
	var spots := _spots()
	for i in 2:
		players[i].place(spots[i])
	var other := players[1 - score.server]
	if other is Ai:
		(other as Ai).home = spots[1 - score.server]
	if server is Ai:
		(server as Ai).first_serve = serve_number == 1
	server.begin_serve(_half)
	_show_board()
	var yours := server == near
	hud.keys = Controls.serve_keys() if yours else Controls.rally_keys()
	if near is Ai:
		hud.keys = []
	hud.keys_title = ("Your serve" if serve_number == 1 else "Second serve") if yours else "%s to serve" % far.profile.short
	hud.hint = "Hold to toss, let go when the ring meets the circle.  Left / right aims, up is harder, down is safer." if yours \
			else "Hold a shot key, let go when the ring meets the circle.  Directions aim."


func _show_board() -> void:
	hud.board = []
	for i in 2:
		var done := []
		for s in score.finished_sets:
			done.append(s[i])
		hud.board.append({"name": players[i].profile.short, "sets": done, "games": score.games[i],
				"points": score.point_text(i), "serving": score.server == i})
	var situation := score.situation()
	hud.note = situation if situation else ("Tiebreak" if score.tiebreak else ("Second serve" if serve_number == 2 else ""))


func _struck(who: Athlete, info: Dictionary) -> void:
	var other := players[1 - players.find(who)]
	_last = who
	_bounces = 0
	_is_serve = info.serve
	_clipped = false
	rally += 1
	var tally: Dictionary = stats[players.find(who)].shots
	tally[info.type] = tally.get(info.type, 0) + 1
	ball.launch(info.shot)
	var kmh := roundi(info.shot.vel.length() * 3.6)
	sounds.play("hit", clampf(kmh / 150.0, 0.3, 1.0))
	other.can_play = true
	other.returning = info.serve
	if info.serve:
		phase = RALLY
		_served_type = info.type
		hud.keys = []
		var mine: Dictionary = stats[players.find(who)]
		if serve_number == 1:
			mine.first_total += 1
		hud.show_speed("%s  %d km/h" % [Shots.TYPES[info.type].name, kmh])
		mine["last"] = kmh
	elif who == near:
		hud.show_speed("%s  %d km/h" % [Shots.TYPES[info.type].name, kmh])


func _ball_touched(event: int, at: Vector3) -> void:
	super(event, at)
	if phase != RALLY:
		return
	if event == Physics.NET_CORD and _is_serve and _bounces == 0:
		_clipped = true
	if event != Physics.BOUNCE:
		return
	_bounces += 1
	var hitter := players.find(_last)
	if _bounces >= 2:
		_point(hitter, "ace" if _is_serve else "winner")
		return
	var other_end := -_last.end
	if _is_serve:
		if not Court.in_service_box(at, other_end, -_half):
			_fault("Net" if at.z * other_end < 0.0 else "Out")
		elif _clipped:
			_replay()
		else:
			if serve_number == 1:
				stats[hitter].first_in += 1
			stats[hitter].fastest = maxi(stats[hitter].fastest, stats[hitter].last)
	elif not Court.is_in(at, other_end):
		_point(1 - hitter, "net" if at.z * other_end < 0.0 else "out")


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == RALLY and ball.live:
		var p := ball.position
		if absf(p.z) > 21.0 or absf(p.x) > 12.0:
			var hitter := players.find(_last)
			if _bounces > 0:
				_point(hitter, "ace" if _is_serve else "winner")
			elif _is_serve:
				_fault("Out")
			else:
				_point(1 - hitter, "out")
	if phase == OVER:
		_clock -= delta
		if _clock < 1.5 and _pending == "point":
			var spots := _spots()
			for i in 2:
				players[i].walk_to = spots[i]
		if _clock <= 0.0:
			if _pending == "serve":
				_set_up_serve()
			else:
				_new_point()
	elif phase == DONE:
		_clock -= delta
		if _clock <= 0.0 and _clock + delta > 0.0:
			finished.emit({"winner": score.winner, "sets": score.finished_sets, "stats": stats,
					"names": [near.profile.name, far.profile.name]})


func _pause(seconds: float, next: String) -> void:
	phase = OVER
	_clock = seconds
	_pending = next
	for p in players:
		p.can_play = false
		if not p.swinging:
			p.cancel()


func _replay() -> void:
	hud.say("Let", Hud.YELLOW, "The serve touched the net. Play it again.")
	history.append("let")
	_pause(1.4, "serve")


func _fault(why: String) -> void:
	if serve_number == 1:
		hud.say("Fault", Hud.YELLOW, why)
		history.append("fault")
		serve_number = 2
		_pause(1.2, "serve")
	else:
		_point(1 - players.find(_last), "double fault")


func _point(winner: int, how: String) -> void:
	var hitter := players.find(_last)
	stats[winner].points += 1
	history.append("%s %d" % [how, rally])
	var title: String = {"ace": "Ace!", "winner": "Winner!", "out": "Out", "net": "Net",
			"double fault": "Double fault"}[how]
	match how:
		"ace": stats[hitter].aces += 1
		"double fault": stats[hitter].double_faults += 1
		"winner": stats[hitter].winners += 1
		_: stats[hitter].errors += 1
	var won := score.win_point(winner)
	var name_won: String = players[winner].profile.short
	var detail := "Point: " + name_won
	match won:
		"game": detail = "Game: " + name_won
		"set": detail = "Set: " + name_won
		"match": detail = "Game, set and match: " + name_won
	hud.say(title, Hud.GREEN if winner == 0 else Hud.RED, detail)
	var big := how in ["ace", "winner"] or rally > 8 or won != "point"
	sounds.play("applause" if big else "clap", 1.0 if won != "point" else 0.7)
	stadium.cheer(1.2 if big else 0.4)
	_show_board()
	_pause(3.0 if won != "point" else 2.4, "point")
	if won == "match":
		phase = DONE
		_clock = 3.5
