extends SceneTree
## Computer against computer, to check balance.
## godot --headless --fixed-fps 120 --path . -s tests/simulate.gd -- <near player> <near level> <far player> <far level> <court> <seconds>

const Match := preload("res://scripts/match/match.gd")
var game: Match
var clock := 0.0
var limit := 600.0
var games := [0, 0]


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	limit = float(a[5])
	preload("res://scripts/system/controls.gd").bind()
	game = Match.new({"you": int(a[0]), "near_level": int(a[1]), "rival": int(a[2]), "level": int(a[3]),
			"court": int(a[4]), "watch": true, "games": 60, "sets": 1, "help": true})
	root.add_child(game)


func _physics_process(delta: float) -> bool:
	clock += delta
	if clock < limit:
		return false
	var ends := {}
	var shots := 0
	var points := 0
	var longest := 0
	for h in game.history:
		var how := h.rstrip(" 0123456789")
		ends[how] = ends.get(how, 0) + 1
		if how not in ["fault", "let"]:
			points += 1
			shots += int(h.get_slice(" ", h.get_slice_count(" ") - 1))
			longest = maxi(longest, int(h.get_slice(" ", h.get_slice_count(" ") - 1)))
	print("%s L%s v %s L%s court %s: points %d-%d, games %s, average rally %.1f, longest %d, %s" % [
			game.near.profile.short, OS.get_cmdline_user_args()[1], game.far.profile.short, OS.get_cmdline_user_args()[3],
			OS.get_cmdline_user_args()[4], game.stats[0].points, game.stats[1].points, game.score.games,
			float(shots) / maxi(points, 1), longest, ends])
	for s in game.stats:
		print("   first serves in %d%%, aces %d, double faults %d, winners %d, errors %d, fastest %d km/h" % [
				100 * s.first_in / maxi(s.first_total, 1), s.aces, s.double_faults, s.winners, s.errors, s.fastest])
		print("   ", s.shots)
	return true
