extends SceneTree
## Saves pictures of the menus and of every court. Opens a window.
## godot --path . -s tests/pictures.gd -- <folder>

var main: Node
var folder := ""
var clock := 0.0
var step := -1
var plan := []


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	plan = [["title", 0.6, func() -> void: pass],
			["setup", 0.8, func() -> void: main.menu.show_setup()],
			["training_menu", 0.6, func() -> void: main.menu.show_training()],
			["controls", 0.6, func() -> void: main.menu.show_controls()]]
	for i in 5:
		plan.append(["court%d_ready" % i, 1.2, _match.bind(i)])
		plan.append(["court%d_a" % i, 2.6, func() -> void: pass])
		plan.append(["court%d_b" % i, 1.3, func() -> void: pass])
	plan.append(["pause", 0.4, func() -> void: main.pause()])
	for i in [0, 4, 5, 6]:
		plan.append(["lesson%d" % (i + 1), 3.0, _lesson.bind(i)])


func _match(court: int) -> void:
	main.start_match({"you": [0, 4, 7, 2, 6][court], "rival": [1, 3, 0, 5, 1][court], "level": 2, "court": court,
			"watch": court > 1, "games": 6, "sets": 1, "help": true})


func _lesson(which: int) -> void:
	main.start_training({"you": 0, "court": 0, "lesson": which, "help": true})


func _process(delta: float) -> bool:
	clock -= delta
	if clock > 0.0:
		return false
	if step >= 0:
		root.get_texture().get_image().save_png("%s/%02d_%s.png" % [folder, step, plan[step][0]])
	step += 1
	if step >= plan.size():
		return true
	clock = plan[step][1]
	plan[step][2].call()
	return false
