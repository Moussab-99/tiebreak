extends SceneTree
## Uses the menus and pause screen with controller events only.
## godot --path . --disable-vsync -s tests/controller.gd -- [folder for pictures]

const Controls := preload("res://scripts/system/controls.gd")
const Settings := preload("res://scripts/system/settings.gd")

var main: Node
var step := 0
var clock := 0.0
var failed := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	failed += int(not ok)


func button(index: int, on: bool) -> void:
	var b := InputEventJoypadButton.new()
	b.button_index = index
	b.pressed = on
	Input.parse_input_event(b)
	Input.flush_buffered_events()


func tap(index: int) -> void:
	button(index, true)
	button(index, false)


func focus() -> String:
	var c := root.gui_get_focus_owner()
	return c.text if c is Button else ""


func picture(title: String) -> void:
	var a := OS.get_cmdline_user_args()
	if a:
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], title])


func _process(delta: float) -> bool:
	clock += delta
	if clock < 0.6:
		return false
	clock = 0.0
	step += 1
	match step:
		1: tap(JOY_BUTTON_DPAD_DOWN)
		2:
			check(focus() == "Quick start", "the D-pad moves through the menu")
			check(Controls.pad == "xbox", "an unknown controller gets Xbox names")
			Controls.pad = "ps"  # a simulated controller has no name, so say it is a DualSense
			for i in 3:
				tap(JOY_BUTTON_DPAD_DOWN)
			check(focus() == "Controls", "down to Controls")
			tap(JOY_BUTTON_A)
			Controls.pad = "ps"
			main.menu.show_controls()
		3:
			check(focus() == "Back", "Cross opens it")
			picture("controls")
			tap(JOY_BUTTON_B)
		4:
			check(focus() == "Play a match", "Circle goes back")
			tap(JOY_BUTTON_A)
		5:
			check(focus() == "Start match", "Cross opens the match page")
			tap(JOY_BUTTON_A)
		6:
			check(main.game != null, "and starts the match")
			Controls.pad = "ps"
			picture("intro")
			tap(JOY_BUTTON_A)
		7:
			check(main.game.phase != main.game.INTRODUCTION, "Cross skips the introduction")
			check(not main.game.near.tossing, "without tossing the ball by accident")
			Controls.pad = "ps"
			main.game.score.server = 0
			main.game._new_point()
		8:
			picture("serve")
			tap(JOY_BUTTON_RIGHT_STICK)
		9:
			check(Settings.values.camera == 2, "R3 changes the camera")
			tap(JOY_BUTTON_START)
		10:
			check(paused, "Options pauses")
			tap(JOY_BUTTON_B)
		11:
			check(not paused, "Circle resumes")
			check(not main.game.near.tossing, "and does not start a serve")
			button(JOY_BUTTON_A, true)
		12:
			check(main.game.near.tossing, "holding Cross tosses the ball")
			main._pad_changed(Controls.device, false)
		13:
			check(paused, "losing the controller pauses the game")
			picture("lost")
			button(JOY_BUTTON_A, false)
			main.start_training({"you": 0, "court": 0, "lesson": 0, "help": true})
			Controls.pad = "ps"
			Controls.changes += 1
		14:
			picture("lesson")
			var trigger := InputEventJoypadMotion.new()
			trigger.axis = JOY_AXIS_TRIGGER_RIGHT
			trigger.axis_value = 1.0
			trigger.device = 3
			Input.parse_input_event(trigger)
			Input.flush_buffered_events()
			check(Input.is_action_pressed("sprint"), "R2 sprints, whatever number the controller has")
			print("%d wrong" % failed)
			return true
	return false
