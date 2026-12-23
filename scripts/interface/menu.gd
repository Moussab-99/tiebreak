extends Control
## Menus: title, match setup with player selection, training, controls, results.

const Roster := preload("res://scripts/rules/roster.gd")
const Courts := preload("res://scripts/rules/courts.gd")
const Training := preload("res://scripts/match/training.gd")
const Model := preload("res://scripts/players/player_model.gd")
const UI := preload("res://scripts/interface/ui.gd")
const Settings := preload("res://scripts/system/settings.gd")
const Backdrop := preload("res://scripts/interface/backdrop.gd")
const Logo := preload("res://scripts/interface/logo.gd")

signal play(config: Dictionary)
signal train(config: Dictionary)
signal quit_game
signal page_shown(calm: bool)   # calm pages show the court behind them

const ACCENT := UI.ACCENT
const REMEMBER := ["you", "rival", "level", "court", "length", "help"]
const LEVEL_NOTES := ["Slow and forgiving. Start here.", "A steady club player. Time your shots.",
		"Quick, accurate and punishes short balls.", "Tour speed. Perfect timing or nothing."]
const LENGTHS := [["Short: 3 games", 3, 1], ["One set", 6, 1], ["Best of 3 sets", 6, 2]]

var config := {"you": 0, "rival": 1, "level": 0, "court": 0, "length": 0, "help": true, "lesson": 0}
var _page: Control
var _stage: Node3D
var _models: Array[Model] = [null, null]
var _sheets: Array[VBoxContainer] = [null, null]
var _clock := 0.0
var _shade: Backdrop
var _logo_seen := false
var _demo_swing := [9.0, 9.0]    # seconds since each preview player began a sample stroke
var _moods := [Model.RELAXED, Model.RELAXED]
var _only := -1                  # result page: which player is shown


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	for key in REMEMBER:
		config[key] = Settings.values[key]
	_shade = Backdrop.new()
	add_child(_shade)
	show_title()


## Changes what is behind the page. Only the title shows the court.
func _cover(kind: String) -> void:
	_shade.kind = kind
	page_shown.emit(kind == "title")


func _remember() -> void:
	for key in REMEMBER:
		Settings.values[key] = config[key]
	Settings.values.played = true
	Settings.store()


func _start() -> void:
	_remember()
	var c := config.duplicate()
	c.games = LENGTHS[config.length][1]
	c.sets = LENGTHS[config.length][2]
	play.emit(c)


func _new_page(kind := "page") -> MarginContainer:
	_cover(kind)
	_only = -1
	_moods = [Model.RELAXED, Model.RELAXED]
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
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.18)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = page
	return page


func _centre(page: Container) -> VBoxContainer:
	var middle := CenterContainer.new()
	page.add_child(middle)
	return UI.column(middle, 14)


# ---------------------------------------------------------------- pages

func show_title() -> void:
	var page := _new_page("title")
	page.add_theme_constant_override("margin_left", 72)
	var box := UI.column(page, 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(Logo.new(118, not _logo_seen))
	_logo_seen = true
	box.add_child(UI.label("Dead level. Someone has to break.", 24))
	var new_here: bool = not Settings.values.played
	var me: String = Roster.PLAYERS[config.you].short.capitalize()
	var them: String = Roster.PLAYERS[config.rival].short.capitalize()
	var line := "New here? Start with the first lesson. It takes about two minutes." if new_here \
			else "Last choice: %s against %s, %s, %s" % [me, them, Roster.LEVELS[config.level].name, Courts.LIST[config.court].name]
	box.add_child(UI.label(line, 18, UI.SOFT))
	var learn := func() -> void:
		config.lesson = 0
		Settings.change("played", true)
		train.emit(config.duplicate())
	var entries := [["Play a match", show_setup], ["Quick start", _start], ["Training centre", show_training],
			["Settings", show_settings], ["Controls", show_controls], ["Quit", func() -> void: quit_game.emit()]]
	if new_here:
		entries[1] = ["Learn to play", learn]
		entries.push_front(entries.pop_at(1))
	for i in entries.size():
		var b := UI.main_button(entries[i][0], entries[i][1]) if i == 0 else UI.button(entries[i][0], entries[i][1], 21)
		b.custom_minimum_size = Vector2(340, 58 if i == 0 else 46)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(b)
		if i == 0:
			b.grab_focus()


func _simple(title: String, panel: Callable) -> void:
	var box := _centre(_new_page())
	box.add_child(UI.heading(title))
	panel.call(box)
	var b := UI.button("Back", show_title, 20)
	box.add_child(b)
	b.grab_focus()


func show_controls() -> void:
	_simple("Controls", UI.controls_panel)


func show_settings() -> void:
	_simple("Settings", UI.settings_panel)


func show_training() -> void:
	var box := _centre(_new_page())
	box.add_child(UI.heading("Training centre"))
	box.add_child(UI.label("Start at lesson 1 if you are new. Each lesson moves on to the next by itself.", 17, UI.SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	box.add_child(row)
	var lessons := UI.column(row, 7)
	for i in Training.LESSONS.size():
		var b := UI.button(Training.LESSONS[i].title, func() -> void:
			config.lesson = i
			_remember()
			train.emit(config.duplicate()), 19)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(340, 42)
		lessons.add_child(b)
	var options := UI.column(row, 8)
	options.add_child(UI.label("Practise as", 17, ACCENT))
	UI.choices(options, Roster.PLAYERS.map(func(p: Dictionary) -> String: return p.name), config.you, 2,
			func(i: int) -> void: config.you = i)
	options.add_child(UI.label("Court", 17, ACCENT))
	UI.choices(options, Courts.LIST.map(func(c: Dictionary) -> String: return c.name), config.court, 3,
			func(i: int) -> void: config.court = i)
	box.add_child(UI.button("Back", show_title, 20))
	(lessons.get_child(0) as Button).grab_focus()


func show_setup() -> void:
	var page := _new_page("versus")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	page.add_child(row)
	_side(row, 0)
	var middle := UI.column(row, 6)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview(middle)
	var level_note := _heading(middle, "Opponent difficulty", LEVEL_NOTES[config.level])
	UI.choices(middle, Roster.LEVELS.map(func(l: Dictionary) -> String: return l.name), config.level, 4,
			func(i: int) -> void:
				config.level = i
				level_note.text = LEVEL_NOTES[i])
	var about := _heading(middle, "Court", Courts.LIST[config.court].about)
	UI.choices(middle, Courts.LIST.map(func(c: Dictionary) -> String: return c.name), config.court, 4,
			func(i: int) -> void:
				config.court = i
				about.text = Courts.LIST[i].about)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 20)
	middle.add_child(pair)
	var length := UI.column(pair, 4)
	length.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	length.add_child(UI.label("Match length", 15, ACCENT))
	UI.choices(length, LENGTHS.map(func(l: Array) -> String: return l[0]), config.length, 3,
			func(i: int) -> void: config.length = i)
	var help := UI.column(pair, 4)
	help.add_child(UI.label("Runs to the ball for you", 15, ACCENT))
	UI.choices(help, ["On", "Off"], 0 if config.help else 1, 2, func(i: int) -> void: config.help = i == 0)
	var go := HBoxContainer.new()
	middle.add_child(go)
	go.add_child(UI.button("Back", show_title, 20))
	var start := UI.main_button("Start match", _start)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.add_child(start)
	start.grab_focus()
	_side(row, 1)
	for i in 2:
		_pick(i, config.you if i == 0 else config.rival)


## A heading with a remark beside it. Returns the remark.
func _heading(parent: Node, title: String, remark: String) -> Label:
	var line := UI.row(parent, 14)
	line.add_child(UI.label(title, 15, ACCENT))
	var note := UI.label(remark, 15, UI.SOFT)
	line.add_child(note)
	return note


## One player's column: names to choose from, then their abilities.
func _side(parent: Node, which: int) -> void:
	var box := UI.column(parent, 5)
	box.custom_minimum_size.x = 268
	box.add_child(UI.label("You play as" if which == 0 else "Your opponent", 22, ACCENT if which == 0 else UI.RIVAL, true))
	UI.choices(box, Roster.PLAYERS.map(func(p: Dictionary) -> String: return p.name),
			config.you if which == 0 else config.rival, 1, func(i: int) -> void:
				_pick(which, i)
				_demo_swing[which] = 0.0, ACCENT if which == 0 else UI.RIVAL)
	_sheets[which] = UI.column(box, 1)


func _pick(which: int, index: int) -> void:
	config["you" if which == 0 else "rival"] = index
	var who: Dictionary = Roster.PLAYERS[index]
	if _models[which]:
		_models[which].queue_free()
	var model := Model.new(who)
	model.position = Vector3(-0.72 if which == 0 else 0.72, 0, 0)
	model.rotation.y = PI + (0.35 if which == 0 else -0.35)
	_stage.add_child(model)
	model.mood = _moods[which]
	_models[which] = model
	var sheet := _sheets[which]
	for child in sheet.get_children():
		child.queue_free()
	var about := UI.label(who.about, 14, Color(0.85, 0.9, 0.96))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(268, 40)
	sheet.add_child(about)
	for ability in Roster.ABILITIES:
		var line := HBoxContainer.new()
		var tag := UI.label(ability.capitalize(), 13, UI.SOFT)
		tag.custom_minimum_size.x = 74
		line.add_child(tag)
		var bar := ProgressBar.new()
		bar.min_value = 60
		bar.max_value = 100
		bar.value = who[ability]
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(150, 8)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fill := UI.flat(Color(0.35, 0.92, 0.45) if who[ability] >= 95 else (ACCENT if who[ability] >= 85 else Color(0.95, 0.65, 0.25)))
		var empty := UI.flat(Color(1, 1, 1, 0.12))
		for s in [fill, empty]:
			s.content_margin_top = 0
			s.content_margin_bottom = 0
			s.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", empty)
		line.add_child(bar)
		line.add_child(UI.label(str(who[ability]), 13))
		sheet.add_child(line)


func _preview(parent: Node) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(0, 270)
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
	light.light_energy = 0.95
	light.shadow_enabled = true
	_stage.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.6, 0.8, 1.0)
	rim.light_energy = 0.45
	_stage.add_child(rim)
	for x in [-0.72, 0.72]:
		if _only >= 0 and x > 0.0:
			break
		var disc := MeshInstance3D.new()
		var round_ := CylinderMesh.new()
		round_.top_radius = 0.56
		round_.bottom_radius = 0.60
		round_.height = 0.05
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(0.45, 0.52, 0.10) if x < 0.0 else Color(0.62, 0.17, 0.11)
		round_.material = paint
		disc.mesh = round_
		disc.position = Vector3(x if _only < 0 else 0.0, -0.025, 0)
		_stage.add_child(disc)
	if _only < 0:
		var versus := Label3D.new()
		versus.text = "VS"
		versus.font = UI.bold()
		versus.font_size = 128
		versus.pixel_size = 0.0026
		versus.outline_size = 0
		versus.modulate = Color(1, 1, 1, 0.9)
		versus.position = Vector3(0, 1.12, -0.4)
		_stage.add_child(versus)
	var camera := Camera3D.new()
	camera.fov = 26.0
	camera.position = Vector3(0, 1.25, 5.0)
	_stage.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, 1.0, 0))


## Preview players stand relaxed. Pick one and they play their best stroke.
func _process(delta: float) -> void:
	_clock += delta
	for i in 2:
		var model := _models[i]
		if not model:
			continue
		_demo_swing[i] += delta
		var t: float = _demo_swing[i] - 0.35
		var who: Dictionary = model.profile
		var serve: bool = who.serve >= maxi(who.forehand, who.backhand)
		var side := 1.0 if serve or who.forehand >= who.backhand else -1.0
		var swing := -1.0
		var ready := 1.0
		if t > 0.0 and t < 1.7:
			ready = 1.0 - clampf(t * 5.0, 0.0, 1.0) * clampf((1.7 - t) * 3.0, 0.0, 1.0)
			swing = clampf((t - 0.62) / 0.16 - 1.0, -1.0, 0.0) if t < 0.78 else clampf((t - 0.78) / 0.38, 0.0, 1.0)
		model.mood = _moods[i] if t > 1.7 or _moods[i] != Model.RELAXED else Model.PLAY
		model.pose(delta, Vector3.ZERO, swing, ready, side, 1.05, 0.6, Model.OVERHEAD if serve else Model.GROUND)


func show_result(result: Dictionary) -> void:
	var page := _new_page()
	var won: bool = result.winner == 0
	var sides := UI.row(page, 20)
	var left := UI.column(sides)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_only = 0
	_moods[0] = Model.CELEBRATE if won else Model.DOWN
	_preview(left)
	_show_winner(config.you)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sides.add_child(middle)
	var box := UI.column(middle, 14)
	box.add_child(UI.label("You won!" if won else "You lost", 56, ACCENT if won else UI.RIVAL, true))
	var line := ""
	for s in result.sets:
		line += "%d-%d  " % [s[0], s[1]]
	box.add_child(UI.label("%s against %s    %s" % [result.names[0], result.names[1], line], 21))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 6)
	box.add_child(grid)
	var rows := [["Points won", "points"], ["Aces", "aces"], ["Double faults", "double_faults"], ["Winners", "winners"],
			["Errors", "errors"], ["Fastest serve", "fastest"]]
	for head in ["", "You", "Opponent"]:
		grid.add_child(UI.label(head, 17, UI.RIVAL if head == "Opponent" else ACCENT))
	for r in rows:
		grid.add_child(UI.label(r[0], 18))
		for i in 2:
			var value: int = result.stats[i][r[1]]
			grid.add_child(UI.label("%d km/h" % value if r[1] == "fastest" else str(value), 18))
	var again := UI.main_button("Rematch", _start, 22)
	box.add_child(again)
	# Offer a better matched opponent after a one-sided result.
	var share: float = float(result.stats[0].points) / maxf(result.stats[0].points + result.stats[1].points, 1.0)
	var better: int = config.level + (1 if won and share > 0.60 else (-1 if not won and share < 0.40 else 0))
	if better != config.level and better >= 0 and better < Roster.LEVELS.size():
		box.add_child(UI.button("Rematch on %s" % Roster.LEVELS[better].name, func() -> void:
			config.level = better
			_start(), 20))
	box.add_child(UI.button("Change players", show_setup, 20))
	box.add_child(UI.button("Main menu", show_title, 20))
	again.grab_focus()


func _show_winner(index: int) -> void:
	var model := Model.new(Roster.PLAYERS[index])
	model.rotation.y = PI + 0.25
	model.mood = _moods[0]
	_stage.add_child(model)
	_models[0] = model
