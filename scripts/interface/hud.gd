extends Control
## Everything drawn over the court: scoreboard, shot keys, timing ring, messages.

const Shots := preload("res://scripts/rules/shots.gd")
const Athlete := preload("res://scripts/players/athlete.gd")
const UI := preload("res://scripts/interface/ui.gd")
const Logo := preload("res://scripts/interface/logo.gd")
const Controls := preload("res://scripts/system/controls.gd")

const RING := 26.0          # size of the fixed circle to match
const SPREAD := 130.0       # how fast the moving ring closes, pixels per second

const GREEN := Color(0.35, 0.92, 0.45)
const YELLOW := Color(1.0, 0.85, 0.30)
const RED := Color(1.0, 0.42, 0.34)
const PANEL := Color(0.05, 0.08, 0.14, 0.82)
const ACCENT := Color(0.84, 0.93, 0.24)

var player: Athlete
var rival: Athlete           # their energy is shown too
var camera: Camera3D
var board: Array = []       # rows of {name, sets, games, points, serving}
var note := ""              # small line under the scoreboard
var speed_text := ""
var keys: Array = []        # [[action, shot], ...]
var keys_title := ""
var hint := ""
var lesson := {}            # {title, text, progress, goal}
var rally := 0              # shots in this point
var intro := {}             # {name, about, line, court} while a player is introduced
var replay := false
var _boxes := {}
var _message := ""
var _detail := ""
var _message_color := Color.WHITE
var _message_age := 9.0
var _rating := ""
var _rating_color := Color.WHITE
var _rating_age := 9.0
var _rating_tip := ""
var _speed_age := 9.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String, color := Color.WHITE, detail := "") -> void:
	_message = text
	_detail = detail
	_message_color = color
	_message_age = 0.0


## All square: the moment the game is named after.
func tiebreak() -> void:
	var logo := Logo.new(96)
	add_child(logo)
	logo.position = Vector2((size.x - logo.word_width) / 2.0, size.y * 0.22)
	var rule := UI.label("First to 7 points, and two ahead", 24)
	rule.add_theme_stylebox_override("normal", UI.slab(PANEL))
	logo.add_child(rule)
	rule.position = Vector2(logo.word_width / 2.0 - _width(rule.text, 24) / 2.0 - 14, 104)
	var shown := logo.create_tween()
	shown.tween_interval(2.8)
	shown.tween_property(logo, "modulate:a", 0.0, 0.4)
	shown.tween_callback(logo.queue_free)


func rate(rating: Dictionary) -> void:
	_rating = rating.label
	_rating_color = GREEN if rating.quality >= 1.0 else (YELLOW if rating.quality >= 0.6 else RED)
	_rating_tip = ""
	if rating.quality < 1.0 and rating.has("error"):
		_rating_tip = "let go later" if rating.error < 0.0 else "let go sooner"
	_rating_age = 0.0


func show_speed(text: String) -> void:
	speed_text = text
	_speed_age = 0.0


func _process(delta: float) -> void:
	_message_age += delta
	_rating_age += delta
	_speed_age += delta
	queue_redraw()


func _width(text: String, size_px: int) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x


func _text(at: Vector2, text: String, size_px: int, color: Color, centred := false, outline := true) -> void:
	var font := get_theme_default_font()
	if centred:
		at.x -= _width(text, size_px) / 2.0
	if outline:
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6,
				Color(0, 0, 0, 0.55 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _panel(area: Rect2, color: Color, radius := 8, leaning := false) -> void:
	var id := [color, radius, leaning]
	if not _boxes.has(id):
		_boxes[id] = UI.flat(color, Color.TRANSPARENT, radius)
		if leaning:
			_boxes[id].skew = Vector2(UI.SLANT, 0)
	draw_style_box(_boxes[id], area)


func _introduction() -> void:
	var at := Vector2(size.x * 0.07, size.y * 0.62)
	var width := maxf(_width(intro.name, 46), _width(intro.about, 20)) + 60
	_panel(Rect2(at, Vector2(width, 128)), PANEL, 12)
	draw_rect(Rect2(at + Vector2(0, 14), Vector2(5, 100)), ACCENT)
	_text(at + Vector2(28, 34), intro.line.to_upper(), 16, ACCENT, false, false)
	_text(at + Vector2(28, 80), intro.name, 46, Color.WHITE, false, false)
	_text(at + Vector2(28, 110), intro.about, 20, Color(0.84, 0.89, 0.95), false, false)
	_text(Vector2(30, 44), intro.court, 22, Color.WHITE)
	_text(Vector2(size.x / 2, size.y - 22), _skip_text(), 16, Color(1, 1, 1, 0.8), true)


func _draw() -> void:
	if intro:
		_introduction()
		return
	if replay:
		var bar_height := size.y * 0.085
		draw_rect(Rect2(0, 0, size.x, bar_height), Color.BLACK)
		draw_rect(Rect2(0, size.y - bar_height, size.x, bar_height), Color.BLACK)
		draw_circle(Vector2(38, bar_height / 2), 7.0, RED)
		_text(Vector2(56, bar_height / 2 + 8), "REPLAY", 22, Color.WHITE, false, false)
		_text(Vector2(size.x / 2, size.y - bar_height / 2 + 6), _skip_text(), 16, Color(1, 1, 1, 0.75), true, false)
		return
	_scoreboard()
	_lesson()
	_keys()
	_energy(28, "Stamina", player.stamina, ACCENT)
	if rival:
		_energy(size.x - 228, rival.profile.short.capitalize(), rival.stamina, UI.RIVAL)
	if _speed_age < 3.0 and speed_text:
		var w := _width(speed_text, 22) + 28
		_panel(Rect2(size.x - w - 24, 22, w, 38), PANEL, 2, true)
		_text(Vector2(size.x - w - 10, 49), speed_text, 22, Color.WHITE, false, false)
	if rally >= 4:
		var wide := _width("Rally %d" % rally, 18) + 24
		_panel(Rect2(size.x - 30 - wide, 66, wide, 30), PANEL, 2, true)
		_text(Vector2(size.x - 18 - wide, 87), "Rally %d" % rally, 18, ACCENT, false, false)
	if _message_age < 1.9:
		var fade := clampf((1.9 - _message_age) * 3.0, 0.0, 1.0)
		var pop := 1.0 + 0.35 * exp(-_message_age * 14.0)
		_text(Vector2(size.x / 2, size.y * 0.27), _message, int(46 * pop), Color(_message_color, fade), true)
		if _detail:
			_text(Vector2(size.x / 2, size.y * 0.27 + 32), _detail, 21, Color(1, 1, 1, fade), true)
	_timing_ring()


func _energy(left: float, title: String, amount: float, color: Color) -> void:
	var bar := Rect2(left, size.y - 40, 200, 10)
	draw_rect(bar.grow(3), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * amount, bar.size.y)), GREEN if amount > 0.3 else RED)
	draw_rect(Rect2(bar.position + Vector2(-3, -22), Vector2(4, 15)), color)
	_text(bar.position + Vector2(7, -9), title, 15, Color.WHITE)


func _scoreboard() -> void:
	if board.is_empty():
		return
	var top := 20.0
	var name_width := 0.0
	for row in board:
		name_width = maxf(name_width, _width(row.name, 19))
	name_width += 42.0
	for i in board.size():
		var row: Dictionary = board[i]
		var y := top + i * 34.0
		var left := 38.0 - i * 34.0 * UI.SLANT  # the rows lean together
		_panel(Rect2(left - 8, y, 6, 32), ACCENT if i == 0 else UI.RIVAL, 0, true)
		_panel(Rect2(left, y, name_width, 32), PANEL, 0, true)
		if row.serving:
			draw_circle(Vector2(left + 14, y + 16), 5.0, ACCENT)
		_text(Vector2(left + 28, y + 23), row.name, 19, Color.WHITE, false, false)
		var x := left + name_width
		for done in row.sets:
			_panel(Rect2(x, y, 30, 32), Color(0.16, 0.20, 0.30, 0.9), 0, true)
			_text(Vector2(x + 15, y + 23), str(done), 19, Color(0.8, 0.84, 0.9), true, false)
			x += 30
		_panel(Rect2(x, y, 32, 32), Color(0.15, 0.36, 0.66, 0.95), 0, true)
		_text(Vector2(x + 16, y + 23), str(row.games), 19, Color.WHITE, true, false)
		x += 32
		_panel(Rect2(x, y, 44, 32), Color(0.93, 0.95, 0.97, 0.95), 0, true)
		_text(Vector2(x + 22, y + 23), row.points, 19, Color(0.06, 0.09, 0.16), true, false)
	if note:
		_panel(Rect2(20, top + 72, _width(note, 17) + 24, 28), PANEL, 0, true)
		_text(Vector2(32, top + 92), note, 17, ACCENT, false, false)


func _lesson() -> void:
	if lesson.is_empty():
		return
	var lines: PackedStringArray = lesson.text.split("\n")
	var width := _width(lesson.title, 24)
	for line in lines:
		width = maxf(width, _width(line, 17))
	var height := 62.0 + lines.size() * 23.0 + (22.0 if lesson.goal > 0 else 0.0)
	_panel(Rect2(24, 20, width + 36, height), PANEL, 10)
	draw_rect(Rect2(24, 30, 4, height - 20), ACCENT)
	_text(Vector2(42, 52), lesson.title, 24, Color.WHITE, false, false)
	for i in lines.size():
		_text(Vector2(42, 80 + i * 23), lines[i], 17, Color(0.86, 0.90, 0.95), false, false)
	if lesson.goal > 0:
		for i in lesson.goal:
			var at := Vector2(50 + i * 24, height + 2)
			if i < lesson.progress:
				draw_circle(at, 7.5, GREEN)
			else:
				draw_arc(at, 7.0, 0, TAU, 20, Color(1, 1, 1, 0.5), 2.0, true)


## The shot keys, down the left side so they never cover the player.
func _keys() -> void:
	if keys.is_empty():
		return
	var width := _width(keys_title, 18)
	for pair in keys:
		width = maxf(width, _width(pair[1], 18) + 48.0)
	var top := size.y * 0.42
	_panel(Rect2(24, top, width + 32, 44 + keys.size() * 38), PANEL, 10)
	_text(Vector2(40, top + 27), keys_title, 18, ACCENT, false, false)
	for i in keys.size():
		var y := top + 40 + i * 38
		_panel(Rect2(40, y, 34, 32), Color(0.50, 0.55, 0.63), 6)
		_panel(Rect2(40, y, 34, 28), Color(0.94, 0.96, 0.98), 6)
		_symbol(Vector2(57, y + 14), Controls.label(keys[i][0]))
		_text(Vector2(88, y + 22), keys[i][1], 18, Color.WHITE, false, false)
	_text(Vector2(size.x / 2, size.y - 16), hint, 17, Color.WHITE, true)


## The name on a key or button; PlayStation shapes are drawn.
func _symbol(at: Vector2, title: String) -> void:
	match title:
		"Cross":
			for way in [Vector2(7, 7), Vector2(7, -7)]:
				draw_line(at - way, at + way, Color(0.20, 0.42, 0.85), 3.0, true)
		"Circle":
			draw_arc(at, 8.0, 0, TAU, 32, Color(0.86, 0.22, 0.26), 3.0, true)
		"Square":
			draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Color(0.80, 0.30, 0.62), false, 3.0)
		"Triangle":
			var points := PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 6), at + Vector2(-9, 6), at + Vector2(0, -9), at + Vector2(9, 6)])
			draw_polyline(points, Color(0.10, 0.60, 0.45), 3.0, true)
		_:
			_text(at + Vector2(0, 8), title, 20 if title.length() < 2 else 17, Color(0.06, 0.09, 0.16), true, false)


func _skip_text() -> String:
	return "Press %s to skip" % (Controls.label("ui_accept") if Controls.pad else "Enter")


func _timing_ring() -> void:
	var head := player.global_position + Vector3(0, 2.45, 0)
	if camera.is_position_behind(head):
		return
	var at := camera.unproject_position(head)
	if _rating_age < 1.1:
		var fade := clampf((1.1 - _rating_age) * 3.0, 0.0, 1.0)
		var up := at + Vector2(0, -40 - _rating_age * 18.0)
		_text(up, _rating, 28, Color(_rating_color, fade), true)
		if _rating_tip:
			_text(up + Vector2(0, 24), _rating_tip, 17, Color(1, 1, 1, fade), true)
	if player.swinging:
		return
	var wait := player.time_to_ideal()
	if wait > 1.0 or wait < -Shots.WORST:
		return
	var charging := player.button != ""
	var strength := 1.0 if charging else 0.45
	var tolerance := player.window(player.button)
	var color := RED
	if absf(wait) <= Shots.PERFECT * tolerance:
		color = GREEN
	elif absf(wait) <= Shots.GOOD * tolerance:
		color = YELLOW
	elif wait > 0.0:
		color = Color.WHITE
	color.a = strength
	draw_circle(at, RING, Color(0, 0, 0, 0.35 * strength))
	draw_arc(at, RING, 0, TAU, 40, Color(1, 1, 1, 0.8 * strength), 3.0, true)
	draw_arc(at, maxf(RING + wait * SPREAD, 5.0), 0, TAU, 48, color, 4.0, true)
	if charging:
		draw_arc(at, RING - 8.0, -PI / 2, -PI / 2 + TAU * player.charge, 40, YELLOW, 7.0, true)
