extends Node
## Switches between the menus, a match and the training centre.

const Menu := preload("res://scripts/interface/menu.gd")
const Match := preload("res://scripts/match/match.gd")
const Training := preload("res://scripts/match/training.gd")
const Controls := preload("res://scripts/system/controls.gd")
const Settings := preload("res://scripts/system/settings.gd")
const Sounds := preload("res://scripts/system/sounds.gd")
const UI := preload("res://scripts/interface/ui.gd")
const Quality := preload("res://scripts/system/quality.gd")

var menu: Menu
var game: Node3D             # the running match or training session
var demo: Node3D             # two computer players, behind the menus
var _layer: CanvasLayer
var _curtain: ColorRect
var _clicks: Sounds
var _calm := true
var _notice: Label
var _back_armed := false     # Circle went down on this screen
var _pause: Control
var _restart: Callable


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.bind()
	Settings.restore()
	Settings.apply()
	_clicks = Sounds.new()
	add_child(_clicks)
	get_tree().node_added.connect(_give_sound)
	Input.joy_connection_changed.connect(_pad_changed)
	_layer = CanvasLayer.new()
	_layer.layer = 10
	add_child(_layer)
	menu = Menu.new()
	menu.play.connect(start_match)
	menu.train.connect(start_training)
	menu.quit_game.connect(func() -> void: get_tree().quit())
	menu.page_shown.connect(func(calm: bool) -> void:
		_calm = calm
		_run_demo())
	_layer.add_child(menu)
	_curtain = ColorRect.new()
	_curtain.color = Color(0.02, 0.04, 0.08)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_curtain)
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_demo()
	_lift_curtain()
	add_child(Quality.new())


func _pad_changed(id: int, connected: bool) -> void:
	if connected:
		_tell("%s connected" % ("PlayStation controller" if Controls.family(id) == "ps" else "Controller"))
	elif Controls.pad and id == Controls.device:
		_tell("Controller disconnected")
		if game and not _pause:
			pause()


## A short message at the bottom of any screen.
func _tell(text: String) -> void:
	if is_instance_valid(_notice):
		_notice.queue_free()
	_notice = UI.label(text, 19)
	_notice.add_theme_stylebox_override("normal", UI.flat(Color(0.05, 0.08, 0.14, 0.92), UI.ACCENT))
	_layer.add_child(_notice)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 60)
	var shown := _notice.create_tween()
	shown.tween_interval(3.0)
	shown.tween_property(_notice, "modulate:a", 0.0, 0.5)
	shown.tween_callback(_notice.queue_free)


func _give_sound(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(func() -> void: _clicks.play("press", 0.6))
		(node as BaseButton).mouse_entered.connect(func() -> void: _clicks.play("tick", 0.5))


## Screens never snap from one to the next.
func _lift_curtain() -> void:
	_layer.move_child(_curtain, -1)
	_curtain.modulate.a = 1.0
	_curtain.create_tween().tween_property(_curtain, "modulate:a", 0.0, 0.45)


func _start_demo() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var a := randi() % 8
	demo = Match.new({"you": a, "rival": (a + 1 + randi() % 7) % 8, "level": 3, "court": menu.config.court,
			"watch": true, "demo": true, "games": 6, "sets": 2, "help": true})
	demo.finished.connect(func(_r: Dictionary) -> void:
		_end_demo()
		_start_demo())
	add_child(demo)
	_run_demo()


func _run_demo() -> void:
	if demo:
		demo.process_mode = Node.PROCESS_MODE_PAUSABLE if _calm else Node.PROCESS_MODE_DISABLED


func _end_demo() -> void:
	if demo:
		remove_child(demo)
		demo.queue_free()
		demo = null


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
	_end_demo()
	menu.visible = false
	game = next
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	_lift_curtain()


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
	if not demo:
		_start_demo()
	_lift_curtain()


func resume() -> void:
	get_tree().paused = false
	if _pause:
		_pause.queue_free()
		_pause = null


func pause() -> void:
	get_tree().paused = true
	_pause = ColorRect.new()
	_pause.color = Color(0.02, 0.04, 0.08, 0.80)
	_pause.theme = menu.theme
	_layer.add_child(_pause)
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_page("Paused", func(box: Node) -> void:
		for entry in [["Resume", resume], ["Settings", _pause_page.bind("Settings", UI.settings_panel)],
				["Controls", _pause_page.bind("Controls", UI.controls_panel)],
				["Restart", func() -> void: _restart.call()], ["Main menu", to_menu]]:
			var b := UI.button(entry[0], entry[1], 22)
			b.custom_minimum_size = Vector2(320, 50)
			box.add_child(b))


func _pause_page(title: String, fill: Callable) -> void:
	for old in _pause.get_children():
		old.queue_free()
	var middle := CenterContainer.new()
	_pause.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := UI.column(middle, 12)
	var heading := UI.label(title, 44, Color.WHITE, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	fill.call(box)
	var first := box.get_child(1) as Button
	if title != "Paused":
		first = UI.button("Back to the game", resume, 20)
		box.add_child(first)
	first.grab_focus()


func _input(event: InputEvent) -> void:
	if Controls.notice(event) and Controls.pad:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif event is InputEventMouseMotion and event.relative.length() > 2.0:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var start: bool = pad and pad.pressed and pad.button_index == JOY_BUTTON_START
	# Circle goes back, on release so that it is not also taken as a shot.
	if pad and pad.button_index == JOY_BUTTON_B:
		var in_menu := not game or _pause != null
		if pad.pressed:
			_back_armed = in_menu
		elif _back_armed and in_menu:
			_back_armed = false
			if _pause:
				resume()
			else:
				menu.show_title()
			get_viewport().set_input_as_handled()
		return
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
		Settings.change("fullscreen", not Settings.values.fullscreen)
	elif key and key.pressed and not key.echo and key.keycode == KEY_F9:
		Settings.change("quality", (Settings.values.quality + 1) % Quality.NAMES.size())
		_tell("Graphics: " + Quality.NAMES[Settings.values.quality])
