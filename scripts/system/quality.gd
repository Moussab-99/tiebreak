extends Node
## Graphics level. On Auto it starts high and steps down if the game can't keep up.

const Settings := preload("res://scripts/system/settings.gd")

const NAMES := ["Auto", "Low", "Medium", "High"]
## picture size, edge smoothing, share of seats filled, shadow size, glow and blur
const LEVELS := [
	[0.70, Viewport.MSAA_DISABLED, 0.45, 1024, false],
	[0.85, Viewport.MSAA_2X, 0.75, 2048, false],
	[1.0, Viewport.MSAA_4X, 1.0, 2048, true],
]
const SLOW := 1.0 / 50.0     # average frame time that counts as too slow

static var level := 2        # the one in use
var _applied := []
var _time := 0.0
var _frames := 0
var _settle := 2.0           # ignore the first moments of a new scene


func _process(delta: float) -> void:
	var chosen: int = Settings.values.quality
	if chosen > 0:
		level = chosen - 1
	elif not Settings.testing():
		_judge(delta)
	var stadium := _stadium()
	var now := [level, stadium]
	if now != _applied:
		_applied = now
		_settle = 2.0
		_apply(stadium)


func _judge(delta: float) -> void:
	if get_tree().paused or not get_window().has_focus():
		_settle = 1.0
		return
	if _settle > 0.0:
		_settle -= minf(delta, 0.1)
		_time = 0.0
		_frames = 0
		return
	_time += delta
	_frames += 1
	if _time > 3.0:
		if _time / _frames > SLOW and level > 0:
			level -= 1
		_time = 0.0
		_frames = 0


func _stadium() -> Node:
	var main := get_parent()
	var arena: Node = main.game if main.game else main.demo
	return arena.stadium if arena else null


func _apply(stadium: Node) -> void:
	var set_: Array = LEVELS[level]
	var view := get_viewport()
	view.scaling_3d_scale = set_[0]
	view.msaa_3d = set_[1]
	RenderingServer.directional_shadow_atlas_set_size(set_[3], true)
	if stadium:
		stadium.fill_seats(set_[2])
		stadium.environment.glow_enabled = set_[4] and stadium.spec.light in ["night", "indoor"]
