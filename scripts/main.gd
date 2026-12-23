extends Node
## Switches between the menus, a match and the training centre.

const Menu := preload("res://scripts/menu.gd")
const Match := preload("res://scripts/match.gd")
const Training := preload("res://scripts/training.gd")
const Controls := preload("res://scripts/controls.gd")

var menu: Menu
var game: Node3D             # the running match or training session
var _layer: CanvasLayer
var _pause: Control
var _restart: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.bind()
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	menu = Menu.new()
	menu.play.connect(start_match)
	menu.train.connect(start_training)
	menu.quit_game.connect(func() -> void: get_tree().quit())
	_layer.add_child(menu)


func start_match(config: Dictionary) -> void:
	_restart = start_match.bind(config)
	_begin(Match.new(config))
	game.finished.connect(func(result: Dictionary) -> void:
		to_menu()
		menu.show_result(result))


func start_training(config: Dictionary) -> void:
	_restart = start_training.bind(config)
	_begin(Training.new(config))


func _begin(next: Node3D) -> void:
	_close()
	menu.visible = false
	game = next
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)


func _close() -> void:
	resume()
	if game:
		remove_child(game)
		game.queue_free()
		game = null


func to_menu() -> void:
	_close()
	menu.visible = true
	menu.show_title()


func resume() -> void:
	get_tree().paused = false
	if _pause:
		_pause.queue_free()
		_pause = null


func pause() -> void:
	get_tree().paused = true
	_pause = ColorRect.new()
	_pause.color = Color(0.02, 0.04, 0.08, 0.72)
	_pause.theme = menu.theme
	_layer.add_child(_pause)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var middle := CenterContainer.new()
	_pause.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	middle.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	for entry in [["Resume", resume], ["Restart", func() -> void: _restart.call()], ["Main menu", to_menu]]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(300, 50)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(entry[1])
		box.add_child(b)
	(box.get_child(1) as Button).grab_focus()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var start: bool = pad and pad.pressed and pad.button_index == JOY_BUTTON_START
	if start or (key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE):
		if game:
			if _pause:
				resume()
			else:
				pause()
		else:
			menu.show_title()
		get_viewport().set_input_as_handled()
	elif key and key.pressed and not key.echo and key.keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full
				else DisplayServer.WINDOW_MODE_FULLSCREEN)
