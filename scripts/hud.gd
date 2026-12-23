extends Control
## Timing ring, stamina, practice score and messages.

const Shots := preload("res://scripts/shots.gd")
const Player := preload("res://scripts/player.gd")

const RING := 26.0          # size of the fixed circle to match
const SPREAD := 130.0       # how fast the moving ring closes, pixels per second

const GREEN := Color(0.35, 0.92, 0.45)
const YELLOW := Color(1.0, 0.85, 0.30)
const RED := Color(1.0, 0.42, 0.34)

var player: Player
var camera: Camera3D
var score := ""
var help_time := 14.0
var _message := ""
var _message_color := Color.WHITE
var _message_age := 9.0
var _rating := ""
var _rating_color := Color.WHITE
var _rating_age := 9.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func say(text: String, color := Color.WHITE) -> void:
	_message = text
	_message_color = color
	_message_age = 0.0


func rate(rating: Dictionary) -> void:
	_rating = rating.label
	_rating_color = GREEN if rating.quality >= 1.0 else (YELLOW if rating.quality >= 0.6 else RED)
	_rating_age = 0.0


func _process(delta: float) -> void:
	_message_age += delta
	_rating_age += delta
	help_time -= delta
	queue_redraw()


func _text(at: Vector2, text: String, size_px: int, color: Color, centred := false) -> void:
	var font := get_theme_default_font()
	if centred:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / 2.0
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6,
			Color(0, 0, 0, 0.55 * color.a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _draw() -> void:
	_text(Vector2(28, 44), score, 22, Color.WHITE)
	var bar := Rect2(28, size.y - 44, 220, 12)
	draw_rect(bar.grow(3), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * player.stamina, bar.size.y)),
			GREEN if player.stamina > 0.3 else RED)
	_text(bar.position + Vector2(0, -10), "Stamina", 16, Color.WHITE)

	if _message_age < 1.6:
		var c := _message_color
		c.a = clampf((1.6 - _message_age) * 3.0, 0.0, 1.0)
		_text(Vector2(size.x / 2, size.y * 0.20), _message, 40, c, true)
	if help_time > 0.0:
		var c := Color(1, 1, 1, clampf(help_time, 0.0, 1.0))
		_text(Vector2(size.x / 2, size.y - 66),
				"WASD move and aim    Shift sprint    hold J flat, K topspin", 20, c, true)
		_text(Vector2(size.x / 2, size.y - 36),
				"Let go when the closing ring meets the circle    H help    Esc quit", 20, c, true)
	_timing_ring()


func _timing_ring() -> void:
	var head := player.global_position + Vector3(0, 2.35, 0)
	if camera.is_position_behind(head):
		return
	var at := camera.unproject_position(head)
	if _rating_age < 0.9:
		var c := _rating_color
		c.a = clampf((0.9 - _rating_age) * 3.0, 0.0, 1.0)
		_text(at + Vector2(0, -34 - _rating_age * 22.0), _rating, 26, c, true)
	if player.swinging or player.contact.is_empty():
		return
	var wait := player.time_to_ideal()
	if wait > 1.0 or wait < -Shots.WORST:
		return
	var charging := player.shot_type != ""
	var strength := 1.0 if charging else 0.45
	var color := RED
	if absf(wait) <= Shots.PERFECT:
		color = GREEN
	elif absf(wait) <= Shots.GOOD:
		color = YELLOW
	elif wait > 0.0:
		color = Color.WHITE
	color.a = strength
	draw_circle(at, RING, Color(0, 0, 0, 0.35 * strength))
	draw_arc(at, RING, 0, TAU, 40, Color(1, 1, 1, 0.8 * strength), 3.0, true)
	draw_arc(at, maxf(RING + wait * SPREAD, 5.0), 0, TAU, 48, color, 4.0, true)
	if charging:
		draw_arc(at, RING - 8.0, -PI / 2, -PI / 2 + TAU * player.charge, 40, YELLOW, 7.0, true)
