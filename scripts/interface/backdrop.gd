extends Control
## What lies behind the menus, and the curtain between screens. Everything leans the same way.

const UI := preload("res://scripts/interface/ui.gd")
const MARK := preload("res://assets/mark.svg")

var kind := "title":       # title, page, versus or curtain
	set(value):
		kind = value
		queue_redraw()
var open := 0.0:           # curtain only: 0 closed, 1 gone
	set(value):
		open = value
		queue_redraw()


func _init(what := "title") -> void:
	kind = what
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## A leaning band over the full height, placed by its edges at mid-height.
func _band(left: float, right: float, from: Color, to := Color.TRANSPARENT) -> void:
	var s := UI.SLANT * size.y / 2.0
	var other := from if to == Color.TRANSPARENT else to
	draw_polygon(PackedVector2Array([Vector2(left + s, 0), Vector2(right + s, 0), Vector2(right - s, size.y), Vector2(left - s, size.y)]),
			PackedColorArray([from, other, other, from]))
	if to == Color.TRANSPARENT and from.a >= 1.0:  # smooth the slanted edges
		for x in [left, right]:
			draw_line(Vector2(x + s, 0), Vector2(x - s, size.y), from, 1.0, true)


func _draw() -> void:
	var far := size.x + size.y
	match kind:
		"title":
			_band(-size.y, 640, Color(UI.DARK, 0.97), Color(0.05, 0.11, 0.21, 0.93))
			_band(648, 662, UI.ACCENT)
			_band(670, 676, UI.RIVAL)
		"versus":
			var seam := size.x / 2 - UI.SLANT * size.y * 0.25  # passes between the two players
			_band(-size.y, seam, Color(0.03, 0.08, 0.15, 0.96), Color(0.06, 0.19, 0.33, 0.94))
			_band(seam, far, Color(0.30, 0.09, 0.12, 0.94), Color(0.11, 0.04, 0.09, 0.96))
			_band(seam - 4, seam - 1, UI.ACCENT)
			_band(seam + 1, seam + 4, UI.RIVAL)
		"page":
			_band(-size.y, far, Color(UI.DARK, 0.97), Color(0.06, 0.16, 0.29, 0.95))
			var big := size.y * 1.25
			draw_texture_rect(MARK, Rect2(size.x - big * 0.62, size.y * 0.5 - big * 0.5, big, big), false, Color(1, 1, 1, 0.07))
			_band(26, 36, UI.ACCENT)
			_band(42, 46, UI.RIVAL)
		"curtain":
			if open >= 1.0:
				return
			var edge := lerpf(-size.y * 0.3, far, open)
			_band(edge, far + size.y, UI.DARK)
			if open > 0.0:
				_band(edge - 34, edge - 12, UI.ACCENT)
				_band(edge - 6, edge, UI.RIVAL)
