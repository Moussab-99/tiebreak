extends Control
## The name of the game: a ball flies through the word and splits it in two.

const UI := preload("res://scripts/interface/ui.gd")
const CUT := preload("res://shaders/cut.gdshader")
const PARTS := [["TIE", Color.WHITE], ["BREAK", UI.ACCENT]]
const SLOPE := -0.075      # the cut climbs from left to right
const HIT := 0.42          # seconds until the ball reaches the middle of the word
const LENGTH := 1.7

var letters: int           # font size
var word_width := 0.0
var _clock := 0.0
var _halves: Array[Control] = []


func _init(font_size := 118, animated := true) -> void:
	letters = font_size
	_clock = 0.0 if animated else LENGTH
	mouse_filter = MOUSE_FILTER_IGNORE
	for part in PARTS:
		word_width += UI.bold().get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	custom_minimum_size = Vector2(word_width + letters * 0.75, letters * 0.98)


func _ready() -> void:
	for side in [-1.0, 1.0]:
		var half := Control.new()
		half.mouse_filter = MOUSE_FILTER_IGNORE
		var look := ShaderMaterial.new()
		look.shader = CUT
		look.set_shader_parameter("side", side)
		look.set_shader_parameter("line", Vector2(_cut(0.0), SLOPE))
		half.material = look
		half.draw.connect(_draw_word.bind(half))
		add_child(half)
		_halves.append(half)
	_place()


## Height of the cut at a distance along the word, measured from the baseline.
func _cut(x: float) -> float:
	return -letters * 0.35 + SLOPE * (x - word_width / 2.0)


## From upright letters to leaning ones.
func _lean() -> Transform2D:
	return Transform2D(Vector2(1, 0), Vector2(-UI.SLANT, 1), Vector2(letters * 0.02, letters * 0.86))


func _draw_word(half: Control) -> void:
	half.draw_set_transform_matrix(_lean())
	var x := 0.0
	for part in PARTS:
		half.draw_string(UI.bold(), Vector2(x, 0), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters, part[1])
		x += UI.bold().get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x


func _process(delta: float) -> void:
	_clock += minf(delta, 0.05)
	_place()
	if _clock >= LENGTH:
		set_process(false)


func _place() -> void:
	var since := _clock - HIT
	var split := 0.0 if since < 0.0 else 1.0 - exp(-7.0 * since) * cos(17.0 * since)
	if _clock >= LENGTH:
		split = 1.0
	var way := Vector2(1.0, SLOPE).normalized() * letters * 0.040 + Vector2(0, -letters * 0.024)
	_halves[0].position = way * split
	_halves[1].position = -way * split
	var shown := smoothstep(0.0, 0.22, _clock)
	for half in _halves:
		half.modulate.a = shown
	queue_redraw()


func _draw() -> void:
	var travel := clampf((_clock - HIT + 0.20) / 0.40, 0.0, 1.0)
	if travel <= 0.0:
		return
	var end := word_width + letters * 0.36
	var x := lerpf(-letters * 1.6, end, 1.0 - pow(1.0 - travel, 1.6))
	var lean := _lean()
	var ball := lean * Vector2(x, _cut(x))
	var tail := lean * Vector2(-letters * 0.12, _cut(-letters * 0.12))
	if x > 0.0:
		var thick := Vector2(0, letters * 0.022)
		draw_colored_polygon(PackedVector2Array([tail, ball - thick, ball + thick]), UI.RIVAL)
		for edge in [-thick, thick]:
			draw_line(tail, ball + edge, UI.RIVAL, 1.0, true)
	var r := letters * 0.115
	draw_circle(ball, r, UI.ACCENT, true, -1.0, true)
	for side in [-1.0, 1.0]:
		draw_arc(ball + Vector2(side * r * 1.25, 0), r * 0.85, PI * 0.5 + side * PI * 0.5 - 0.75, PI * 0.5 + side * PI * 0.5 + 0.75, 14, UI.DARK, r * 0.16, true)
