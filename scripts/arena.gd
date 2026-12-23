extends Node3D
## What a match and a training session share: court, ball, camera, HUD, sound.

const Court := preload("res://scripts/court.gd")
const Physics := preload("res://scripts/ball_physics.gd")
const Shots := preload("res://scripts/shots.gd")
const Stadium := preload("res://scripts/stadium.gd")
const Courts := preload("res://scripts/courts.gd")
const Roster := preload("res://scripts/roster.gd")
const Ball := preload("res://scripts/ball.gd")
const Athlete := preload("res://scripts/athlete.gd")
const Human := preload("res://scripts/human.gd")
const Ai := preload("res://scripts/ai.gd")
const Hud := preload("res://scripts/hud.gd")
const Sounds := preload("res://scripts/sounds.gd")
const Controls := preload("res://scripts/controls.gd")

signal finished(result: Dictionary)

var config: Dictionary
var stadium: Stadium
var ball: Ball
var near: Athlete
var camera: Camera3D
var hud: Hud
var sounds: Sounds
var rng := RandomNumberGenerator.new()
var _landing: MeshInstance3D
var _look := Vector3(0, 0.6, -0.5)


func _init(settings: Dictionary) -> void:
	config = settings


func _ready() -> void:
	rng.seed = int(OS.get_environment("TENNIS_SEED")) if OS.has_environment("TENNIS_SEED") else randi()
	stadium = Stadium.new(Courts.LIST[config.court])
	add_child(stadium)
	sounds = Sounds.new()
	add_child(sounds)
	ball = Ball.new()
	add_child(ball)
	ball.touched.connect(_ball_touched)
	near = Ai.new() if config.get("watch", false) else Human.new()
	near.setup(Roster.PLAYERS[config.you], 1.0, ball, rng)
	add_child(near)
	_landing = ring(Vector3.ZERO, 0.28, Color(0.9, 1.0, 0.4, 0.8))
	_landing.visible = false
	camera = Camera3D.new()
	camera.fov = 36.0
	add_child(camera)
	near.position = Vector3(0, 0, 13)
	aim_camera(1.0)
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.player = near
	hud.camera = camera
	layer.add_child(hud)
	near.released.connect(hud.rate)


func _ball_touched(event: int, at: Vector3) -> void:
	if event == Physics.BOUNCE:
		sounds.play("bounce", clampf(absf(ball.state.vel.y) * 0.13, 0.15, 0.6))
		stadium.mark(at, ball.state.vel)
	else:
		sounds.play("net", 0.7)


func ring(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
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


## Shows where the ball coming at you will bounce.
func _physics_process(_delta: float) -> void:
	var coming: bool = near.can_play and ball.live and not ball.path.is_empty() \
			and ball.path.bounces[0] == 0 and ball.path.landing != Vector3.INF \
			and ball.path.landing.z > 0.0 and ball.position.y > 0.05
	_landing.visible = coming and ball.state.vel.z > 0.0 and ball.position.z < ball.path.landing.z
	if _landing.visible:
		_landing.position = Vector3(ball.path.landing.x, 0.014, ball.path.landing.z)


func _process(delta: float) -> void:
	aim_camera(1.0 - exp(-4.0 * delta))


func aim_camera(blend: float) -> void:
	var back := maxf(near.position.z, 10.5) + 10.6
	var place := Vector3(near.position.x * 0.5, 5.3, back)
	camera.position = place if blend >= 1.0 else camera.position.lerp(place, blend)
	var focus := Vector3(camera.position.x * 0.5, 0.7, -0.5)
	_look = focus if blend >= 1.0 else _look.lerp(focus, blend)
	camera.look_at(_look)
