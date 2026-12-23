extends Node3D
## Practice session against a ball machine.

const Court := preload("res://scripts/court.gd")
const Physics := preload("res://scripts/ball_physics.gd")
const Shots := preload("res://scripts/shots.gd")
const Stadium := preload("res://scripts/stadium.gd")
const Ball := preload("res://scripts/ball.gd")
const Player := preload("res://scripts/player.gd")
const Hud := preload("res://scripts/hud.gd")
const Sounds := preload("res://scripts/sounds.gd")

const MACHINE := Vector3(0, 1.05, -12.4)
const TARGET_RADIUS := 1.15
const TARGETS := [Vector3(-2.9, 0, -10.2), Vector3(2.9, 0, -10.2)]

var ball: Ball
var player: Player
var camera: Camera3D
var hud: Hud
var sounds: Sounds
var rng := RandomNumberGenerator.new()

var balls := 0
var landed_in := 0
var streak := 0
var best := 0
var corners := [0, 0]
var last_result := ""

var _next_ball := 2.0
var _struck := false      # the player has hit the current ball
var _settled := true      # the current ball has been called
var _incoming_bounces := 0
var _speed := 0
var _rings: Array[MeshInstance3D] = []
var _landing: MeshInstance3D


func _ready() -> void:
	rng.seed = int(OS.get_environment("TENNIS_SEED")) if OS.has_environment("TENNIS_SEED") else randi()
	_bind_controls()
	add_child(Stadium.new())
	sounds = Sounds.new()
	add_child(sounds)
	ball = Ball.new()
	add_child(ball)
	ball.touched.connect(_on_touched)
	player = Player.new()
	player.ball = ball
	add_child(player)
	player.reset(Vector3(0, 0, 13.0))
	player.hit.connect(_on_hit)
	_machine()
	for at in TARGETS:
		_rings.append(_ring(at, TARGET_RADIUS, Color(1.0, 0.85, 0.3, 0.55)))
	_landing = _ring(Vector3.ZERO, 0.28, Color(0.9, 1.0, 0.4, 0.8))
	_landing.visible = false

	camera = Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	_aim_camera(1.0)
	camera.make_current()

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.player = player
	hud.camera = camera
	layer.add_child(hud)
	player.released.connect(hud.rate)


func _bind_controls() -> void:
	var keys := {
		"left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
		"up": [KEY_W, KEY_UP], "down": [KEY_S, KEY_DOWN],
		"sprint": [KEY_SHIFT], "flat": [KEY_J], "topspin": [KEY_K],
	}
	var pads := {"flat": JOY_BUTTON_A, "topspin": JOY_BUTTON_B, "sprint": JOY_BUTTON_LEFT_SHOULDER}
	var sticks := {
		"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
		"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for key in keys[action]:
			var press := InputEventKey.new()
			press.physical_keycode = key  # by position, so AZERTY keyboards work too
			InputMap.action_add_event(action, press)
		if pads.has(action):
			var button := InputEventJoypadButton.new()
			button.button_index = pads[action]
			InputMap.action_add_event(action, button)
		if sticks.has(action):
			var axis := InputEventJoypadMotion.new()
			axis.axis = sticks[action][0]
			axis.axis_value = sticks[action][1]
			InputMap.action_add_event(action, axis)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_H:
			hud.help_time = 0.0 if hud.help_time > 0.0 else 14.0
		KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full
					else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _machine() -> void:
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.95, 0.5)
	box.material = Stadium.material(Color(0.85, 0.32, 0.18))
	body.mesh = box
	body.position = Vector3(MACHINE.x, 0.475, MACHINE.z - 0.35)
	add_child(body)
	var tube := MeshInstance3D.new()
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.07
	pipe.bottom_radius = 0.09
	pipe.height = 0.5
	pipe.material = Stadium.material(Color(0.12, 0.12, 0.14))
	tube.mesh = pipe
	tube.position = Vector3(MACHINE.x, 1.0, MACHINE.z - 0.2)
	tube.rotation_degrees.x = 75
	add_child(tube)


func _ring(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - 0.07
	mesh.rings = 48
	mesh.ring_segments = 4
	var look := StandardMaterial3D.new()
	look.albedo_color = color
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = look
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.scale.y = 0.15
	node.position = Vector3(at.x, 0.012, at.z)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _physics_process(delta: float) -> void:
	_next_ball -= delta
	if _next_ball <= 0.0 and _settled:
		_feed()
	if ball.live and not _settled and (absf(ball.position.z) > 20.5 or absf(ball.position.x) > 11.5):
		_call("Missed" if not _struck else "Out", false)
	var show_landing: bool = ball.live and not _struck and _incoming_bounces == 0 \
			and not ball.path.is_empty() and ball.path.landing != Vector3.INF
	_landing.visible = show_landing
	if show_landing:
		_landing.position = Vector3(ball.path.landing.x, 0.014, ball.path.landing.z)


func _process(delta: float) -> void:
	_aim_camera(1.0 - exp(-4.0 * delta))
	var rate := 100.0 * landed_in / balls if balls else 0.0
	hud.score = "In %d / %d  (%d%%)     Streak %d  (best %d)     Corners  left %d  right %d     %s" % [
			landed_in, balls, roundi(rate), streak, best, corners[0], corners[1],
			"%d km/h" % _speed if _speed else ""]


func _aim_camera(blend: float) -> void:
	var want := Vector3(player.position.x * 0.45, 5.6, maxf(player.position.z, 11.0) + 10.5)
	camera.position = want if blend >= 1.0 else camera.position.lerp(want, blend)
	camera.look_at(Vector3(camera.position.x * 0.55, 0.6, -0.5))


func _feed() -> void:
	var target := Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(7.4, 9.6))
	ball.launch(Shots.solve(MACHINE, target, "feed", rng.randf_range(0.6, 1.0)))
	sounds.play("hit", 0.3)
	_struck = false
	_settled = false
	_incoming_bounces = 0


func _on_hit(info: Dictionary) -> void:
	ball.launch(info.shot)
	_struck = true
	_speed = roundi(info.shot.vel.length() * 3.6)
	sounds.play("hit", lerpf(0.55, 1.0, info.power * info.rating.quality))


func _on_touched(event: int, at: Vector3) -> void:
	if event == Physics.BOUNCE:
		sounds.play("bounce", 0.5)
	else:
		sounds.play("net", 0.7)
	if _settled:
		return
	if not _struck:
		if event == Physics.BOUNCE:
			_incoming_bounces += 1
			if _incoming_bounces >= 2:
				_call("Missed", false)
		return
	if event == Physics.NET:
		_call("Net", false)
	elif event == Physics.BOUNCE:
		if not Court.is_in(at, -1.0):
			_call("Out", false)
			return
		for i in TARGETS.size():
			if Vector2(at.x - TARGETS[i].x, at.z - TARGETS[i].z).length() <= TARGET_RADIUS:
				corners[i] += 1
				_flash(_rings[i])
				sounds.play("target", 0.6)
				_call("Corner!", true)
				return
		_call("In", true)


func _call(result: String, good: bool) -> void:
	_settled = true
	last_result = result
	balls += 1
	if good:
		landed_in += 1
		streak += 1
		best = maxi(best, streak)
	else:
		streak = 0
	hud.say(result, Hud.GREEN if good else Hud.RED)
	_next_ball = 1.3


func _flash(ring: MeshInstance3D) -> void:
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3(1.25, 0.15, 1.25), 0.12)
	tween.tween_property(ring, "scale", Vector3(1, 0.15, 1), 0.35)
