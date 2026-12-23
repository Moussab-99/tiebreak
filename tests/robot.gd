extends SceneTree
## A robot that plays like a person: real key events, starting from the menu.
## godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- match <seconds> <timing spread in s> <level> <you> <help on 1/off 0> [folder]
## godot --headless --fixed-fps 120 --path . -s tests/robot.gd -- lessons <seconds> <timing spread in s>

const KEYS := {"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S, "flat": KEY_J, "topspin": KEY_K,
		"slice": KEY_L, "lob": KEY_I, "drop": KEY_U, "enter": KEY_ENTER, "tab": KEY_TAB}

var main: Node
var mode := "match"
var limit := 300.0
var spread := 0.05
var folder := ""
var clock := 0.0
var held := ""
var held_ticks := 0
var error := 0.0
var aim := 0.0
var used := {}
var rng := RandomNumberGenerator.new()
var lesson := -1
var lesson_start := 0.0
var log_lines: Array[String] = []
var results := {}
var last_shown := ""
var frames := 0
var pictures := 0
var stage := 0
var finished := false
var misses := 0
var pad_down := {}


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	mode = a[0]
	limit = float(a[1])
	spread = float(a[2])
	rng.seed = int(OS.get_environment("TENNIS_SEED")) if OS.has_environment("TENNIS_SEED") else 3
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	if mode == "match" and a.size() > 6:
		folder = a[6]


func _settings() -> void:
	var a := OS.get_cmdline_user_args()
	if mode == "match":
		main.menu.config.level = int(a[3])
		main.menu.config.you = int(a[4])
		main.menu.config.help = a[5] == "1"
		main.menu.config.length = 1
	else:
		main.menu.show_training()
		if a.size() > 3:
			main.start_training({"you": 0, "court": 0, "help": true, "lesson": int(a[3])})


## With ROBOT_PAD=1 it holds a controller instead of a keyboard.
func pad_press(action: String, on: bool) -> void:
	if pad_down.get(action, false) == on:
		return
	pad_down[action] = on
	if action in ["left", "right", "up", "down"]:
		var stick := InputEventJoypadMotion.new()
		var level := action in ["up", "down"]
		stick.axis = JOY_AXIS_LEFT_Y if level else JOY_AXIS_LEFT_X
		stick.axis_value = float(pad_down.get("down" if level else "right", false)) - float(pad_down.get("up" if level else "left", false))
		Input.parse_input_event(stick)
	else:
		var b := InputEventJoypadButton.new()
		b.button_index = {"flat": JOY_BUTTON_A, "topspin": JOY_BUTTON_B, "slice": JOY_BUTTON_X, "lob": JOY_BUTTON_Y,
				"drop": JOY_BUTTON_RIGHT_SHOULDER, "enter": JOY_BUTTON_A}[action]
		b.pressed = on
		Input.parse_input_event(b)
	Input.flush_buffered_events()


func press(action: String, on: bool) -> void:
	if OS.has_environment("ROBOT_PAD"):
		pad_press(action, on)
		return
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
	if not main.game:
		if stage >= 3 and mode == "match":
			print("match over after %.0f s, result screen shown: %s" % [clock, main.menu.visible])
			finished = true
		else:
			_menus()
	else:
		if stage < 3 and mode == "match":
			main.game.finished.connect(func(r: Dictionary) -> void:
				print("result (you first): %s, points %d-%d, winners %d-%d, errors %d-%d, aces %d-%d, your first serves %d of %d, your shots %s" % [
						r.sets, r.stats[0].points, r.stats[1].points, r.stats[0].winners, r.stats[1].winners, r.stats[0].errors,
						r.stats[1].errors, r.stats[0].aces, r.stats[1].aces, r.stats[0].first_in, r.stats[0].first_total, r.stats[0].shots]))
		stage = 3
		_play()
	if clock >= limit or finished:
		_report()
		return true
	return false


## Title screen: Enter on "Play a match", then Enter on "Start match".
func _menus() -> void:
	if stage == 0:
		_settings()
		stage = 1
	var tick := int(clock * 120.0) % 60
	if tick == 20:
		press("enter", true)
	elif tick == 30:
		press("enter", false)


func _pick(p: Node) -> String:
	if mode == "lessons":
		var want: Array = main.game.LESSONS[main.game.number].want
		if want.is_empty():
			return ["flat", "topspin", "slice", "lob", "drop"][rng.randi() % 5]
		return {"lob": "lob", "drop": "drop", "slice": "slice", "flat": "flat"}.get(want[0], "topspin")
	return ["topspin", "topspin", "flat", "slice", "lob", "drop"][rng.randi() % 6]


func _play() -> void:
	var p: Node = main.game.near
	if mode == "lessons" and main.game.number != lesson:
		if lesson >= 0:
			log_lines.append("lesson %d: %.0f s, %s" % [lesson + 1, clock - lesson_start, results])
		lesson = main.game.number
		lesson_start = clock
		results = {}
		if lesson == 7:
			finished = true
			return
	var steer := {"left": false, "right": false, "up": false, "down": false}
	if held:
		if absf(aim) > 0.3:
			steer["right" if aim > 0.0 else "left"] = true
		var wait: float = p.time_to_ideal()
		held_ticks += 1
		if held_ticks < 4:
			pass  # give the game a moment to react to the key
		elif p.button == "" and not p.tossing:
			press(held, false)  # swing over, or no ball
			held = ""
		elif wait != INF and wait <= -error:
			press(held, false)
			held = ""
	elif p.serving and not p.tossing and p.walk_to == Vector3.INF:
		_hold(["flat", "slice", "topspin", "drop"][rng.randi() % (4 if mode == "lessons" else 3)])
	elif p.contact and not p.swinging and p.time_to_ideal() < 0.6 and p.time_to_ideal() > 0.1:
		_hold(_pick(p))
	elif mode == "match" and not main.game.config.help and p.can_play:
		var plan: Dictionary = p.intercept(5.0, false)
		if plan:
			var gap: Vector3 = plan.spot - p.position
			steer.right = gap.x > 0.15
			steer.left = gap.x < -0.15
			steer.down = gap.z > 0.2
			steer.up = gap.z < -0.2
	for s in steer:
		press(s, steer[s])
	if mode == "lessons" and main.game.last_result != "" and main.game._settled:
		var key: String = main.game.last_result
		results[key] = results.get(key, 0) + 1
		main.game.last_result = ""


func _hold(control: String) -> void:
	press(control, true)
	held = control
	held_ticks = 0
	error = rng.randfn(0.0, spread)
	aim = [-1.0, 0.0, 1.0][rng.randi() % 3]
	if mode == "lessons" and main.game.number == 1:
		aim = signf(main.game._zone_now[0] + main.game._zone_now[1])
	used[control] = used.get(control, 0) + 1


func _report() -> void:
	print("keys used: ", used)
	if mode == "lessons":
		for l in log_lines:
			print(l)
		print("reached lesson %d, %s" % [lesson + 1, results])
	elif main.game:
		var g: Node = main.game
		print("games %s, points %d-%d" % [g.score.games, g.stats[0].points, g.stats[1].points])
		print("you: ", g.stats[0])
		print("opponent: ", g.stats[1])
	if folder:
		print("average %.0f frames per second" % (frames / clock))


func _process(_delta: float) -> bool:
	frames += 1
	if folder and main.game and frames % 23 == 0 and pictures < 60 and (main.game.phase in [1, 2, 4] or main.game._replay.playing):
		root.get_texture().get_image().save_png("%s/%02d%s.png" % [folder, pictures, "_replay" if main.game._replay.playing else ""])
		pictures += 1
	return false
