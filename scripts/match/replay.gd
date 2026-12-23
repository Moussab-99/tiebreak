extends RefCounted
## Remembers the last few seconds of play and shows them again in slow motion.

const KEEP := 600            # physics ticks, five seconds
const SPEED := 0.5

var count := 0               # ticks recorded so far
var playing := false
var focus := Vector3.ZERO    # where the ball is, for the camera
var _frames := []
var _marks := []             # [tick, sound, loudness]
var _at := 0.0
var _last := 0
var _until := 0


func clear() -> void:
	_frames.clear()
	_marks.clear()
	playing = false


func record(players: Array, ball: Node3D) -> void:
	var frame := [ball.position, ball.visible]
	for p in players:
		frame.append(p.snapshot())
	_frames.append(frame)
	count += 1
	if _frames.size() > KEEP * 2:
		_frames = _frames.slice(KEEP)


func note(sound: String, loudness: float) -> void:
	_marks.append([count, sound, loudness])


func begin(from_tick: int, to_tick: int, players: Array, ball: Node3D) -> bool:
	var first := count - _frames.size()
	_at = maxf(from_tick, first)
	_last = floori(_at)
	_until = mini(to_tick, count - 1)
	if _until - _at < 60:
		return false
	playing = true
	for node: Node in players + [ball]:
		node.set_physics_process(false)
	return true


## Returns false when the replay has ended.
func advance(delta: float, players: Array, ball: Node3D, sounds: Node) -> bool:
	_at += delta * 120.0 * SPEED
	if _at >= _until:
		return false
	var i := floori(_at)
	var frame: Array = _frames[i - (count - _frames.size())]
	focus = frame[0]
	ball.replay(frame[0], frame[1])
	for k in players.size():
		players[k].show_snapshot(frame[k + 2])
	for mark in _marks:
		if mark[0] > _last and mark[0] <= i:
			sounds.play(mark[1], mark[2] * 0.6, 0.7)
	_last = i
	return true


func finish(players: Array, ball: Node3D) -> void:
	playing = false
	for node: Node in players + [ball]:
		node.set_physics_process(true)
