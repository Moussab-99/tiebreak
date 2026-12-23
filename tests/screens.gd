extends SceneTree
## Walks through every screen and presses the new buttons.
## godot --headless --path . -s tests/screens.gd

const Settings := preload("res://scripts/system/settings.gd")

var main: Node
var step := 0
var wait := 0
var failed := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "WRONG ") + what)
	if not ok:
		failed += 1


func find(text: String, under: Node = root) -> Button:
	for b: Button in under.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func click(text: String, under: Node = root) -> void:
	var b := find(text, under)
	check(b != null, "there is a button '%s'" % text)
	if b:
		if b.toggle_mode:
			b.button_pressed = true
		b.pressed.emit()


func _process(_delta: float) -> bool:
	wait += 1
	if wait < 6:
		return false
	wait = 0
	step += 1
	match step:
		1:
			var first: Control = root.gui_get_focus_owner()
			check(first is Button and first.text == "Play a match", "Play a match is selected at the start")
			Settings.values.played = false
			main.menu.show_title()
		2:
			var first: Control = root.gui_get_focus_owner()
			check(first is Button and first.text == "Learn to play", "a new player is offered the first lesson")
			click("Learn to play")
		3:
			check(main.game != null and main.game.get("number") == 0, "it opens lesson 1")
			check(Settings.values.played, "and is offered only once")
			main.to_menu()
		4: click("Settings")
		5:
			click("High")
			check(Settings.values.camera == 2, "the camera setting changes")
			click("Close")
			click("Back")
		6: click("Controls")
		7: click("Back")
		8: click("Play a match")
		9:
			click("Ben Shelton")
			click("Hard")
			click("Clay")
			click("Start match")
		10:
			check(main.game != null and main.game.phase == main.game.INTRODUCTION, "a match opens with introductions")
			check(Settings.values.you == 4 and Settings.values.level == 2 and Settings.values.court == 2, "choices are remembered")
			main.pause()
		11:
			check(paused, "pause stops the game")
			click("Settings", main._pause)
		12: click("Back to the game", main._pause)
		13:
			check(not paused and main._pause == null, "and Back to the game resumes")
			main.pause()
		14: click("Main menu", main._pause)
		15:
			check(main.game == null and main.menu.visible, "Main menu leaves the match")
			click("Quick start")
		16:
			check(main.game != null and main.game.config.you == 4, "Quick start uses the last choices")
			var stats := []
			for i in 2:
				stats.append({"points": 30 - i * 20, "aces": 1, "double_faults": 0, "winners": 5, "errors": 4, "fastest": 190})
			main.game.finished.emit({"winner": 0, "sets": [[6, 0]], "names": ["A", "B"], "stats": stats})
		17:
			check(find("Rematch") != null and find("Change players") != null, "the result offers a rematch")
			click("Rematch on Pro")
		18:
			check(main.game != null and main.game.config.level == 3, "and a stronger opponent after an easy win")
			print("%d wrong" % failed)
			return true
	return false
