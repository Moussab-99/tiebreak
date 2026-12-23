extends RefCounted
## Buttons, labels and panels shared by the menus and the pause screen.

const Settings := preload("res://scripts/system/settings.gd")
const Controls := preload("res://scripts/system/controls.gd")

const ACCENT := Color(0.84, 0.93, 0.24)
const RIVAL := Color(1.0, 0.40, 0.30)      # the opponent's colour
const SLANT := 0.20                         # how far everything leans
const SOFT := Color(0.80, 0.86, 0.94)
const DARK := Color(0.05, 0.08, 0.14)

static var _theme: Theme


static func flat(color: Color, border := Color.TRANSPARENT, radius := 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	if border != Color.TRANSPARENT:
		box.border_color = border
		box.set_border_width_all(2)
	return box


## The leaning shape of buttons.
static func slab(color: Color, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := flat(color, border, 3)
	box.skew = Vector2(SLANT, 0)
	return box


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 17
	t.set_stylebox("normal", "Button", slab(Color(0.16, 0.24, 0.37, 0.92)))
	t.set_stylebox("hover", "Button", slab(Color(0.24, 0.36, 0.54, 0.96)))
	t.set_stylebox("pressed", "Button", slab(ACCENT))
	t.set_stylebox("hover_pressed", "Button", slab(ACCENT.lightened(0.15)))
	t.set_stylebox("focus", "Button", slab(Color.TRANSPARENT, Color(1, 1, 1, 0.85)))
	t.set_color("font_color", "Button", Color(0.92, 0.95, 0.98))
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", DARK)
	_theme = t
	return t


static func bold() -> Font:
	return preload("res://assets/font/SairaSemiCondensed-ExtraBold.ttf")


static func label(text: String, size_px := 17, color := Color.WHITE, heavy := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	if heavy:
		l.add_theme_font_override("font", bold())
	return l


## A page's title, with the two colours of the game beside it.
static func heading(text: String, size_px := 38) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	for color in [ACCENT, RIVAL]:
		var bar := Panel.new()
		bar.custom_minimum_size = Vector2(9 if color == ACCENT else 4, size_px * 0.72)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var shape := slab(color)
		shape.set_corner_radius_all(0)
		bar.add_theme_stylebox_override("panel", shape)
		line.add_child(bar)
	var words := label(text, size_px, Color.WHITE, true)
	line.add_child(words)
	return line


static func button(text: String, action: Callable, size_px := 17) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size_px)
	b.pressed.connect(action)
	return b


## The one button a screen wants you to press.
static func main_button(text: String, action: Callable, size_px := 24) -> Button:
	var b := button(text, action, size_px)
	b.add_theme_stylebox_override("normal", slab(ACCENT))
	b.add_theme_stylebox_override("hover", slab(ACCENT.lightened(0.3)))
	b.add_theme_stylebox_override("pressed", slab(ACCENT.darkened(0.15)))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(state, DARK)
	return b


static func column(parent: Node, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


static func row(parent: Node, gap := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	parent.add_child(h)
	return h


## A group of buttons where one stays selected.
static func choices(parent: Node, names: Array, chosen: int, columns: int, picked: Callable, color := ACCENT) -> GridContainer:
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
		if color != ACCENT:
			b.add_theme_stylebox_override("pressed", slab(color))
			b.add_theme_stylebox_override("hover_pressed", slab(color.lightened(0.15)))
		b.pressed.connect(func() -> void: picked.call(i))
		grid.add_child(b)
	return grid


static func settings_panel(parent: Node) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 14)
	parent.add_child(grid)
	for entry in [["Sound", "volume"], ["Crowd", "crowd"]]:
		grid.add_child(label(entry[0], 19))
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.values[entry[1]]
		slider.custom_minimum_size = Vector2(320, 34)
		slider.value_changed.connect(func(v: float) -> void: Settings.change(entry[1], v))
		grid.add_child(slider)
	grid.add_child(label("Camera", 19))
	choices(grid, Settings.CAMERAS, Settings.values.camera, 3, func(i: int) -> void: Settings.change("camera", i))
	grid.add_child(label("Graphics", 19))
	choices(grid, ["Auto", "Low", "Medium", "High"], Settings.values.quality, 4, func(i: int) -> void: Settings.change("quality", i))
	for entry in [["Show where you are aiming", "aim"], ["Show the shot keys", "keys"],
			["Replays of the best points", "replays"],
			["Controller vibration", "vibration"], ["Full screen", "fullscreen"]]:
		grid.add_child(label(entry[0], 19))
		choices(grid, ["On", "Off"], 0 if Settings.values[entry[1]] else 1, 2,
				func(i: int) -> void: Settings.change(entry[1], i == 0))


static func controls_panel(parent: Node) -> void:
	var sides := row(parent, 64)
	var general := [["", "Move, and aim as you let go"], ["", "Sprint (uses stamina)"], ["", "Change camera"], ["", "Pause"],
			["", "Next lesson, in training"], ["", "Slow motion, in training"]]
	var names := [Controls.move_keys() + " / arrows", "Shift", Controls.label("camera"), "Esc",
			Controls.label("next_lesson"), Controls.label("slow_motion")]
	if Controls.pad:
		var ps := Controls.pad == "ps"
		names[0] = "Left stick"
		names[1] = "L1 or R2" if ps else "LB or RT"
		names[3] = "Options" if ps else "Menu"
		general.append(["Circle" if ps else "B", "Back, in menus"])
	else:
		general.append(["F11, F9", "Full screen, graphics level"])
		general.append(["Controller", "Connect it and press any button"])
	for i in names.size():
		general[i][0] = names[i]
	for part in [["Rally", Controls.rally_keys()], ["Serve", Controls.serve_keys()], ["General", general]]:
		var list := column(sides, 8)
		list.add_child(label(part[0], 22))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 8)
		list.add_child(grid)
		for pair in part[1]:
			grid.add_child(label(pair[0] if part[0] == "General" else Controls.label(pair[0]), 18, ACCENT))
			grid.add_child(label(pair[1], 18))
	parent.add_child(label("Every shot: hold the %s for power, let go when the ring above your player meets the circle.\nIn trouble? A quick tap blocks the ball back safely." % ("button" if Controls.pad else "key"), 17, SOFT))
