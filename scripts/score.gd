extends RefCounted
## Tennis scoring. Player 0 is you, player 1 is the opponent.

const CALLS := ["0", "15", "30", "40"]

var games_to := 6
var sets_to := 1
var points := [0, 0]
var games := [0, 0]
var sets := [0, 0]
var finished_sets: Array = []   # [games of 0, games of 1] for each completed set
var server := 0
var tiebreak := false
var winner := -1
var _tiebreak_first := 0


func _init(games_per_set := 6, sets_needed := 1, first_server := 0) -> void:
	games_to = games_per_set
	sets_to = sets_needed
	server = first_server


## Records a point and returns the biggest thing it won:
## "point", "game", "set" or "match".
func win_point(who: int) -> String:
	if winner >= 0:
		return "match"
	points[who] += 1
	var ahead: int = points[who] - points[1 - who]
	if tiebreak:
		if points[who] >= 7 and ahead >= 2:
			return _win_game(who)
		if (points[0] + points[1]) % 2 == 1:
			server = 1 - server
		return "point"
	if points[who] >= 4 and ahead >= 2:
		return _win_game(who)
	return "point"


func _win_game(who: int) -> String:
	var was_tiebreak := tiebreak
	games[who] += 1
	points = [0, 0]
	tiebreak = false
	server = 1 - _tiebreak_first if was_tiebreak else 1 - server
	var ahead: int = games[who] - games[1 - who]
	if was_tiebreak or (games[who] >= games_to and ahead >= 2):
		finished_sets.append(games.duplicate())
		games = [0, 0]
		sets[who] += 1
		if sets[who] >= sets_to:
			winner = who
			return "match"
		return "set"
	if games[0] == games_to and games[1] == games_to:
		tiebreak = true
		_tiebreak_first = server
	return "game"


## The first point of a game is served from the right-hand (deuce) side.
func deuce_side() -> bool:
	return (points[0] + points[1]) % 2 == 0


func point_text(who: int) -> String:
	if tiebreak:
		return str(points[who])
	var mine: int = points[who]
	var theirs: int = points[1 - who]
	if mine >= 3 and theirs >= 3:
		return "Ad" if mine > theirs else "40"
	return CALLS[mini(mine, 3)]


func _copy() -> RefCounted:
	var c: RefCounted = get_script().new(games_to, sets_to, server)
	c.points = points.duplicate()
	c.games = games.duplicate()
	c.sets = sets.duplicate()
	c.tiebreak = tiebreak
	c._tiebreak_first = _tiebreak_first
	return c


## "Match point", "Set point", "Break point" or "" for the point about to start.
func situation() -> String:
	for want in ["match", "set"]:
		for who in 2:
			if _copy().win_point(who) == want:
				return want.capitalize() + " point"
	if not tiebreak and _copy().win_point(1 - server) == "game":
		return "Break point"
	if points[0] >= 3 and points[0] == points[1] and not tiebreak:
		return "Deuce"
	return ""
