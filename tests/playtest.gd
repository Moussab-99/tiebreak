extends SceneTree
## A robot plays the practice session through the real controls.
## godot --path . -s tests/playtest.gd -- <seconds> <release error in s> [screenshot folder]
## Set TENNIS_BACKHAND=1 to play backhands and TENNIS_SHOT=flat to change the shot.
## It presses real key events, so the keyboard bindings are tested too.

var main: Node
var limit := 40.0
var error := 0.0
var folder := ""
var clock := 0.0
var shots := 0
var held := false
var aim := 1.0
var counts := {}
var frames := 0
var slow := 0.0
var last_balls := 0
var stance := 1.0
var shot := "topspin"
const KEYS := {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "flat": KEY_J, "topspin": KEY_K}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		limit = float(args[0])
	if args.size() > 1:
		error = float(args[1])
	if args.size() > 2:
		folder = args[2]
	if OS.get_environment("TENNIS_BACKHAND") == "1":
		stance = -1.0
	if OS.has_environment("TENNIS_SHOT"):
		shot = OS.get_environment("TENNIS_SHOT")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func _press(action: String, on: bool) -> void:
	if Input.is_physical_key_pressed(KEYS[action]) == on:
		return
	var key := InputEventKey.new()
	key.physical_keycode = KEYS[action]
	key.keycode = KEYS[action]
	key.pressed = on
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _physics_process(delta: float) -> bool:
	clock += delta
	var p: Node = main.player
	var ball: Node = main.ball
	for a in ["left", "right", "up", "down"]:
		_press(a, false)
	if main.balls != last_balls:
		last_balls = main.balls
		counts[main.last_result] = counts.get(main.last_result, 0) + 1
		if main.last_result == "Missed":
			print("missed at %.1f s: player %s, ball %s" % [clock, p.position.snapped(Vector3.ONE * 0.1),
					ball.state.pos.snapped(Vector3.ONE * 0.1)])
		_press(shot, false)
		held = false
	var coming: bool = ball.live and not main._settled and not main._struck and ball.state.vel.z > 0.0
	if not coming:
		_press(shot, false)
		held = false
		_go(p, Vector3(0, 0, 13.0))
	else:
		var wait: float = p.time_to_ideal()
		if not held and p.contact:
			_go(p, Vector3(p.contact.at.x - 0.85 * stance, 0, 13.0))
			if wait < 0.55:
				_press(shot, true)
				held = true
				aim = -aim
		elif held:
			_press("right" if aim > 0.0 else "left", true)
			if wait <= -error:
				_press(shot, false)
	if clock >= limit:
		print("error %.2f s: %d balls, %d in, corners %s, %s" % [error, main.balls, main.landed_in,
				main.corners, counts])
		if frames:
			print("average %.0f fps, slowest frame %.0f ms" % [frames / clock, slow * 1000.0])
		return true
	return false


func _go(p: Node, to: Vector3) -> void:
	var gap: Vector3 = to - p.position
	if absf(gap.x) > 0.15:
		_press("right" if gap.x > 0.0 else "left", true)
	if absf(gap.z) > 0.2:
		_press("down" if gap.z > 0.0 else "up", true)


func _process(delta: float) -> bool:
	frames += 1
	if clock > 2.0:
		slow = maxf(slow, delta)
	if folder and frames % 40 == 0 and shots < 24 and clock > 2.0:
		root.get_texture().get_image().save_png("%s/%02d.png" % [folder, shots])
		shots += 1
	return false
