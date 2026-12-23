extends "res://scripts/match/arena.gd"
## A full match: serves, faults, lets, points, games, sets.

const Score := preload("res://scripts/rules/score.gd")
const Replay := preload("res://scripts/match/replay.gd")
const Model := preload("res://scripts/players/player_model.gd")

const INTRO := 2.6           # seconds for each player

enum { READY, RALLY, OVER, DONE, INTRODUCTION }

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
var _waited := 0.0           # since the point ended
var _replay := Replay.new()
var _strike_tick := 0        # when the last shot was hit
var _end_tick := 0           # when the point was decided
var _replay_due := false
var _replay_view := Vector3.ZERO
var _replay_kind := 0        # 0 behind the hitter, 1 low beside the court, 2 facing the hitter
var _replays := 0
var _since_replay := 9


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
	hud.rival = far
	players = [near, far]
	for p in players:
		p.struck.connect(_struck)
		stats.append({"points": 0, "aces": 0, "double_faults": 0, "winners": 0, "errors": 0,
				"fastest": 0, "first_in": 0, "first_total": 0, "shots": {}})
	score = Score.new(config.games, config.sets, rng.randi() % 2)
	if config.get("intro", near is Human):
		_introduce()
	else:
		_new_point()


# ---------------------------------------------------------------- introductions

func _introduce() -> void:
	phase = INTRODUCTION
	_clock = 0.0
	var spots := _spots()
	for i in 2:
		players[i].place(spots[i])
		players[i].idle = true
		players[i].mood = Model.RELAXED
	_present(0)


func _present(which: int) -> void:
	var who: Dictionary = players[which].profile
	hud.intro = {"name": who.name, "about": who.about,
			"line": "You" if which == 0 else "Opponent, %s" % Roster.LEVELS[config.level].name,
			"court": Courts.LIST[config.court].name}


func _run_introduction(delta: float) -> void:
	var before := _clock
	_clock += delta
	if before < INTRO and _clock >= INTRO:
		_present(1)
	if _clock >= INTRO * 2.0 or (_clock > 0.4 and _skipping()):
		hud.intro = {}
		for p in players:
			p.idle = false
		aim_camera(1.0)
		_new_point()


func _skipping() -> bool:
	if near is Ai:
		return false
	for action in Human.BUTTONS + ["ui_accept"]:
		if Input.is_action_just_pressed(action):
			return true
	return false


func aim_camera(blend: float) -> void:
	if phase == INTRODUCTION:
		var which := 0 if _clock < INTRO else 1
		var p := players[which]
		var t := fmod(_clock, INTRO) / INTRO
		var side_way := lerpf(-1.5, -0.7, t)
		camera.fov = 30.0
		var away := Vector3(side_way * p.end, 1.55, -lerpf(4.6, 4.0, t) * p.end)
		if which == 0:  # from the side, so the stands are behind
			away = Vector3(lerpf(4.4, 3.8, t), 1.55, -1.7)
		camera.position = p.position + away
		var right := Vector3(-away.z, 0, away.x).normalized()
		camera.look_at(p.position + Vector3(0, 1.12, 0) + right * 0.55)
		lens(6.5)
	elif _replay.playing:
		var ball_at := _replay.focus
		if _replay_kind == 1:  # beside the court: never lose the player
			ball_at = _last.position + (ball_at - _last.position).limit_length(8.0)
		camera.fov = 40.0 if _replay_kind == 0 else 34.0
		lens(camera.position.distance_to(_last.position) + 5.0)
		camera.position = _replay_view
		_look = _look.lerp(_last.position.lerp(Vector3(ball_at.x, 0.0, ball_at.z), [0.45, 0.38, 0.10][_replay_kind]) + Vector3(0, 0.9, 0), blend * 0.5)
		camera.look_at(_look)
	else:
		lens(0.0)
		super(blend)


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
		players[i].mood = Model.PLAY
	var other := players[1 - score.server]
	if other is Ai:
		(other as Ai).home = spots[1 - score.server]
	if server is Ai:
		(server as Ai).first_serve = serve_number == 1
	server.begin_serve(_half)
	_show_board()
	var yours := server == near
	if score.tiebreak and score.points == [0, 0] and serve_number == 1:
		hud.tiebreak()
	hud.rally = 0
	hud.keys = Controls.serve_keys() if yours else Controls.rally_keys()
	if near is Ai or not Settings.values.keys:
		hud.keys = []
	hud.keys_title = ("Your serve" if serve_number == 1 else "Second serve") if yours else "%s to serve" % far.profile.short
	hud.hint = "Hold to toss, let go when the ring meets the circle.  Left / right aims, up is harder, down is safer." if yours \
			else "Hold a shot %s, let go when the ring meets the circle.  Directions aim." % ("button" if Controls.pad else "key")


func _show_board() -> void:
	hud.board = []
	for i in 2:
		var done := []
		for s in score.finished_sets:
			done.append(s[i])
		hud.board.append({"name": players[i].profile.short, "sets": done, "games": score.games[i],
				"points": score.point_text(i), "serving": score.server == i})
	stadium.show_score(hud.board)
	var situation := score.situation()
	hud.note = situation if situation else ("Tiebreak" if score.tiebreak else ("Second serve" if serve_number == 2 else ""))


func _struck(who: Athlete, info: Dictionary) -> void:
	var other := players[1 - players.find(who)]
	_last = who
	_bounces = 0
	_is_serve = info.serve
	_clipped = false
	rally += 1
	_strike_tick = _replay.count
	hud.rally = rally
	other.hop()
	var tally: Dictionary = stats[players.find(who)].shots
	tally[info.type] = tally.get(info.type, 0) + 1
	ball.launch(info.shot)
	var kmh := roundi(info.shot.vel.length() * 3.6)
	sounds.play("hit", clampf(kmh / 150.0, 0.3, 1.0))
	_replay.note("hit", clampf(kmh / 150.0, 0.3, 1.0))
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
	if event == Physics.BOUNCE:
		_replay.note("bounce", 0.6)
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
			_let()
		else:
			if serve_number == 1:
				stats[hitter].first_in += 1
			stats[hitter].fastest = maxi(stats[hitter].fastest, stats[hitter].last)
	elif not Court.is_in(at, other_end):
		_point(1 - hitter, "net" if at.z * other_end < 0.0 else "out")


func _physics_process(delta: float) -> void:
	if _replay.playing:
		if _skipping() or not _replay.advance(delta, players, ball, sounds):
			_end_replay()
		return
	super(delta)
	if phase == INTRODUCTION:
		_run_introduction(delta)
		return
	if near is Human and phase in [READY, RALLY, OVER]:
		_replay.record(players, ball)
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
		_waited += delta
		if _replay_due and _waited > 1.3:
			_replay_due = false
			if _replay.begin(_strike_tick - 100, _end_tick + 45, players, ball):
				_since_replay = 0
				_replay.advance(0.0, players, ball, sounds)
				var spot := _last.position
				_replay_view = Vector3(clampf(spot.x * 0.8 + 2.6 * _last.end, -6.5, 6.5), 2.1, clampf(spot.z + 6.4 * _last.end, -18.2, 18.2))
				_replay_kind = _replays % 3 if _is_serve else _replays % 2
				_replays += 1
				if _replay_kind == 1:
					_replay_view = Vector3(9.6, 1.35, clampf(spot.z - 5.0 * _last.end, -9.0, 9.0))
				elif _replay_kind == 2:
					_replay_view = Vector3(spot.x * 0.5 - 1.6, 1.25, spot.z - 9.0 * _last.end)
				camera.position = _replay_view
				_look = Vector3(spot.x * 0.6, 1.0, spot.z - 5.0 * _last.end)
				hud.replay = true
				return
		if _waited > 0.8 and _skipping():
			_replay_due = false
			_clock = 0.0
		if _clock < 1.5 and _pending == "point" and not _replay_due:
			var spots := _spots()
			for i in 2:
				players[i].walk_to = spots[i]
				players[i].mood = Model.RELAXED
		if _clock <= 0.0:
			if _pending == "serve":
				_set_up_serve()
			else:
				_new_point()
	elif phase == DONE:
		_clock -= delta
		if _clock <= 0.0 and _clock + delta > 0.0:
			finished.emit({"winner": score.winner, "sets": score.finished_sets, "stats": stats,
					"names": [near.profile.name, far.profile.name], "config": config})


func _end_replay() -> void:
	_replay.finish(players, ball)
	hud.replay = false
	_clock = 0.0
	_new_point()
	aim_camera(1.0)


func _pause(seconds: float, next: String) -> void:
	phase = OVER
	_clock = seconds
	_waited = 0.0
	_pending = next
	for p in players:
		p.can_play = false
		if not p.swinging:
			p.cancel()


func _let() -> void:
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
	_since_replay += 1
	_end_tick = _replay.count
	_replay_due = how in ["ace", "winner"] and won != "match" and near is Human and Settings.values.replays \
			and (_since_replay >= 3 or won != "point")
	players[winner].mood = Model.CELEBRATE if big else Model.RELAXED
	players[1 - winner].mood = Model.DOWN if big else Model.RELAXED
	_show_board()
	_pause(3.0 if won != "point" else 2.4, "point")
	if won == "match":
		phase = DONE
		_clock = 3.5
