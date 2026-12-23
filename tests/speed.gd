extends SceneTree
## Measures frames per second on every court. Opens a window.
var main: Node
var court := -1
var clock := 0.0
var frames := 0
var worst := 0.0

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(delta: float) -> bool:
	clock += delta
	if clock > 1.5:
		frames += 1
		worst = maxf(worst, delta)
	if clock < 8.0 and court >= 0:
		return false
	if court >= 0:
		print("court %d: %.0f fps, slowest frame %.0f ms" % [court, frames / (clock - 1.5), worst * 1000])
	court += 1
	if court == 5:
		return true
	main.start_match({"you": 4, "rival": 0, "level": 2, "court": court, "watch": true, "games": 3, "sets": 1, "help": true})
	clock = 0.0
	frames = 0
	worst = 0.0
	return false
