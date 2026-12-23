extends Control
## Menus: title, match setup with player selection, training, controls, results.

const Roster := preload("res://scripts/roster.gd")
const Courts := preload("res://scripts/courts.gd")
const Training := preload("res://scripts/training.gd")
const Model := preload("res://scripts/player_model.gd")
const Controls := preload("res://scripts/controls.gd")

signal play(config: Dictionary)
signal train(config: Dictionary)
signal quit_game

const ACCENT := Color(0.84, 0.93, 0.24)
const LENGTHS := [["Short: 3 games", 3, 1], ["One set", 6, 1], ["Best of 3 sets", 6, 2]]

var config := {"you": 0, "rival": 1, "level": 0, "court": 0, "length": 0, "help": true, "lesson": 0}
var _page: Control
var _stage: Node3D
var _models: Array[Model] = [null, null]
var _sheets: Array[VBoxContainer] = [null, null]
var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _make_theme()
	var back := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.05, 0.10, 0.20), Color(0.08, 0.24, 0.42)])
	var paint := GradientTexture2D.new()
	paint.gradient = gradient
	paint.fill_to = Vector2(0.4, 1.0)
	back.texture = paint
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_title()


func _flat(color: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	if border != Color.TRANSPARENT:
		box.border_color = border
		box.set_border_width_all(2)
	return box


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_stylebox("normal", "Button", _flat(Color(0.13, 0.20, 0.32)))
	t.set_stylebox("hover", "Button", _flat(Color(0.19, 0.30, 0.46)))
	t.set_stylebox("pressed", "Button", _flat(ACCENT))
	t.set_stylebox("hover_pressed", "Button", _flat(ACCENT.lightened(0.15)))
	t.set_stylebox("focus", "Button", _flat(Color.TRANSPARENT, Color(1, 1, 1, 0.7)))
	t.set_color("font_color", "Button", Color(0.92, 0.95, 0.98))
	t.set_color("font_pressed_color", "Button", Color(0.05, 0.08, 0.14))
	t.set_color("font_hover_pressed_color", "Button", Color(0.05, 0.08, 0.14))
	return t


func _label(text: String, size_px := 17, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, action: Callable, size_px := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size_px)
	b.pressed.connect(action)
	return b


func _new_page() -> MarginContainer:
	if _page:
		remove_child(_page)
		_page.queue_free()
	_models = [null, null]
	_sheets = [null, null]
	_stage = null
	var page := MarginContainer.new()
	for edge in ["left", "right"]:
		page.add_theme_constant_override("margin_" + edge, 32)
	for edge in ["top", "bottom"]:
		page.add_theme_constant_override("margin_" + edge, 20)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = page
	return page


func _column(parent: Node, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


func _centre(page: Container) -> VBoxContainer:
	var middle := CenterContainer.new()
	page.add_child(middle)
	return _column(middle, 14)


# ---------------------------------------------------------------- pages

func show_title() -> void:
	var box := _centre(_new_page())
	var title := _label("TENNIS", 84)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var entries := [["Play a match", show_setup], ["Training centre", show_training],
			["Controls", show_controls], ["Quit", func() -> void: quit_game.emit()]]
	for entry in entries:
		var b := _button(entry[0], entry[1], 24)
		b.custom_minimum_size = Vector2(360, 56)
		box.add_child(b)
	(box.get_child(1) as Button).grab_focus()


func show_controls() -> void:
	var box := _centre(_new_page())
	box.add_child(_label("Controls", 36))
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 70)
	box.add_child(sides)
	var general := [[Controls.move_keys() + " / arrows", "Move, and aim as you let go"], ["Shift", "Sprint (uses stamina)"],
			["Esc", "Pause"], ["F11", "Full screen"], ["Gamepad", "Left stick moves and aims"],
			["", "A flat, B topspin, X slice"], ["", "Y lob, RB drop shot, LB sprint"]]
	for part in [["Rally", Controls.rally_keys()], ["Serve", Controls.serve_keys()], ["General", general]]:
		var list := _column(sides, 8)
		list.add_child(_label(part[0], 22))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 8)
		list.add_child(grid)
		for pair in part[1]:
			grid.add_child(_label(pair[0], 18, ACCENT))
			grid.add_child(_label(pair[1], 18))
	box.add_child(_label("Every shot: hold the key for power, let go when the ring above your player meets the circle.", 17, Color(0.8, 0.86, 0.94)))
	var b := _button("Back", show_title, 20)
	box.add_child(b)
	b.grab_focus()


func show_training() -> void:
	var box := _centre(_new_page())
	box.add_child(_label("Training centre", 36))
	box.add_child(_label("Start at lesson 1 if you are new. Each lesson moves on to the next by itself.", 17, Color(0.8, 0.86, 0.94)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	box.add_child(row)
	var lessons := _column(row, 7)
	for i in Training.LESSONS.size():
		var b := _button(Training.LESSONS[i].title, func() -> void:
			config.lesson = i
			train.emit(config.duplicate()), 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(340, 42)
		lessons.add_child(b)
	var options := _column(row, 8)
	options.add_child(_label("Practise as", 17, ACCENT))
	_choices(options, Roster.PLAYERS.map(func(p: Dictionary) -> String: return p.name), config.you, 2,
			func(i: int) -> void: config.you = i)
	options.add_child(_label("Court", 17, ACCENT))
	_choices(options, Courts.LIST.map(func(c: Dictionary) -> String: return c.name), config.court, 3,
			func(i: int) -> void: config.court = i)
	box.add_child(_button("Back", show_title, 20))
	(lessons.get_child(0) as Button).grab_focus()


## A group of buttons where one stays selected.
func _choices(parent: Node, names: Array, chosen: int, columns: int, picked: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	parent.add_child(grid)
	var group := ButtonGroup.new()
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == chosen
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: picked.call(i))
		grid.add_child(b)


func show_setup() -> void:
	var page := _new_page()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	page.add_child(row)
	_side(row, 0)
	var middle := _column(row, 6)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview(middle)
	middle.add_child(_label("Opponent difficulty", 15, ACCENT))
	_choices(middle, Roster.LEVELS.map(func(l: Dictionary) -> String: return l.name), config.level, 4,
			func(i: int) -> void: config.level = i)
	middle.add_child(_label("Court", 15, ACCENT))
	var about := _label(Courts.LIST[config.court].about, 15, Color(0.8, 0.86, 0.94))
	_choices(middle, Courts.LIST.map(func(c: Dictionary) -> String: return c.name), config.court, 5,
			func(i: int) -> void:
				config.court = i
				about.text = Courts.LIST[i].about)
	middle.add_child(about)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 20)
	middle.add_child(pair)
	var length := _column(pair, 4)
	length.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	length.add_child(_label("Match length", 15, ACCENT))
	_choices(length, LENGTHS.map(func(l: Array) -> String: return l[0]), config.length, 3,
			func(i: int) -> void: config.length = i)
	var help := _column(pair, 4)
	help.add_child(_label("Runs to the ball for you", 15, ACCENT))
	_choices(help, ["On", "Off"], 0 if config.help else 1, 2, func(i: int) -> void: config.help = i == 0)
	var go := HBoxContainer.new()
	middle.add_child(go)
	go.add_child(_button("Back", show_title, 20))
	var start := _button("Start match", func() -> void:
		var c := config.duplicate()
		c.games = LENGTHS[config.length][1]
		c.sets = LENGTHS[config.length][2]
		play.emit(c), 24)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bright := _flat(ACCENT)
	start.add_theme_stylebox_override("normal", bright)
	start.add_theme_stylebox_override("hover", _flat(ACCENT.lightened(0.3)))
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		start.add_theme_color_override(state, Color(0.05, 0.08, 0.14))
	go.add_child(start)
	start.grab_focus()
	_side(row, 1)
	for i in 2:
		_pick(i, config.you if i == 0 else config.rival)


## One player's column: names to choose from, then their abilities.
func _side(parent: Node, which: int) -> void:
	var box := _column(parent, 5)
	box.custom_minimum_size.x = 268
	box.add_child(_label("You play as" if which == 0 else "Your opponent", 20, ACCENT))
	_choices(box, Roster.PLAYERS.map(func(p: Dictionary) -> String: return p.name),
			config.you if which == 0 else config.rival, 1, func(i: int) -> void: _pick(which, i))
	_sheets[which] = _column(box, 1)


func _pick(which: int, index: int) -> void:
	config["you" if which == 0 else "rival"] = index
	var who: Dictionary = Roster.PLAYERS[index]
	if _models[which]:
		_models[which].queue_free()
	var model := Model.new(who)
	model.position = Vector3(-0.72 if which == 0 else 0.72, 0, 0)
	model.rotation.y = PI + (0.35 if which == 0 else -0.35)
	_stage.add_child(model)
	_models[which] = model
	var sheet := _sheets[which]
	for child in sheet.get_children():
		child.queue_free()
	var about := _label(who.about, 14, Color(0.85, 0.9, 0.96))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(268, 40)
	sheet.add_child(about)
	for ability in Roster.ABILITIES:
		var line := HBoxContainer.new()
		var tag := _label(ability.capitalize(), 13, Color(0.8, 0.86, 0.94))
		tag.custom_minimum_size.x = 74
		line.add_child(tag)
		var bar := ProgressBar.new()
		bar.min_value = 60
		bar.max_value = 100
		bar.value = who[ability]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := _flat(Color(0.35, 0.92, 0.45) if who[ability] >= 95 else (ACCENT if who[ability] >= 85 else Color(0.95, 0.65, 0.25)))
		var empty := _flat(Color(1, 1, 1, 0.12))
		for s in [fill, empty]:
			s.content_margin_top = 0
			s.content_margin_bottom = 0
			s.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", empty)
		line.add_child(bar)
		line.add_child(_label(str(who[ability]), 13))
		sheet.add_child(line)


func _preview(parent: Node) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(0, 300)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	_stage = Node3D.new()
	view.add_child(_stage)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	_stage.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, 28, 0)
	light.light_energy = 1.3
	light.shadow_enabled = true
	_stage.add_child(light)
	var camera := Camera3D.new()
	camera.fov = 26.0
	camera.position = Vector3(0, 1.25, 5.0)
	_stage.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, 1.0, 0))


func _process(delta: float) -> void:
	_clock += delta
	for i in 2:
		if _models[i]:
			_models[i].pose(delta, Vector3.ZERO, -1.0, 1.0, 1.0, 1.0, 0.4, 0)
			_models[i].position.y = 0.0


func show_result(result: Dictionary) -> void:
	var box := _centre(_new_page())
	var won: bool = result.winner == 0
	box.add_child(_label("You won!" if won else "You lost", 52, ACCENT if won else Color(1.0, 0.55, 0.45)))
	var line := ""
	for s in result.sets:
		line += "%d-%d  " % [s[0], s[1]]
	box.add_child(_label("%s against %s    %s" % [result.names[0], result.names[1], line], 22))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	var rows := [["Points won", "points"], ["Aces", "aces"], ["Double faults", "double_faults"], ["Winners", "winners"],
			["Errors", "errors"], ["Fastest serve", "fastest"]]
	for head in ["", "You", "Opponent"]:
		grid.add_child(_label(head, 17, ACCENT))
	for r in rows:
		grid.add_child(_label(r[0], 18))
		for i in 2:
			var value: int = result.stats[i][r[1]]
			grid.add_child(_label("%d km/h" % value if r[1] == "fastest" else str(value), 18))
	var again := _button("Play again", show_setup, 22)
	box.add_child(again)
	box.add_child(_button("Main menu", show_title, 22))
	again.grab_focus()
