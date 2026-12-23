extends Node3D
## What a match and a training session share: court, ball, camera, HUD, sound.

const Court := preload("res://scripts/rules/court.gd")
const Physics := preload("res://scripts/rules/ball_physics.gd")
const Shots := preload("res://scripts/rules/shots.gd")
const Stadium := preload("res://scripts/stadium/stadium.gd")
const Courts := preload("res://scripts/rules/courts.gd")
const Roster := preload("res://scripts/rules/roster.gd")
const Ball := preload("res://scripts/match/ball.gd")
const Athlete := preload("res://scripts/players/athlete.gd")
const Human := preload("res://scripts/players/human.gd")
const Ai := preload("res://scripts/players/ai.gd")
const Hud := preload("res://scripts/interface/hud.gd")
const Sounds := preload("res://scripts/system/sounds.gd")
const Controls := preload("res://scripts/system/controls.gd")
const Quality := preload("res://scripts/system/quality.gd")
const Settings := preload("res://scripts/system/settings.gd")

## Camera height, distance behind the player, and zoom for each setting.
const VIEWS := [[3.9, 8.6, 38.0], [5.3, 10.6, 36.0], [8.2, 12.2, 36.0]]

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
var _aim_ring: MeshInstance3D
var _time := 0.0
var _look := Vector3(0, 0.6, -0.5)


func _init(settings: Dictionary) -> void:
	config = settings


func _ready() -> void:
	rng.seed = int(OS.get_environment("TENNIS_SEED")) if OS.has_environment("TENNIS_SEED") else randi()
	stadium = Stadium.new(Courts.LIST[config.court])
	add_child(stadium)
	sounds = Sounds.new()
	sounds.muted = config.get("demo", false)
	add_child(sounds)
	sounds.crowd(true)
	ball = Ball.new()
	add_child(ball)
	ball.touched.connect(_ball_touched)
	near = Ai.new() if config.get("watch", false) else Human.new()
	near.setup(Roster.PLAYERS[config.you], 1.0, ball, rng)
	add_child(near)
	_landing = ring(Vector3.ZERO, 0.28, Color(0.9, 1.0, 0.4, 0.8))
	_landing.visible = false
	_aim_ring = ring(Vector3.ZERO, 0.42, Color(1.0, 1.0, 1.0, 0.75))
	_aim_ring.visible = false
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
	hud.visible = not config.get("demo", false)
	near.released.connect(hud.rate)
	if near is Human:
		near.struck.connect(_feel)
		if Input.has_joy_light(Controls.device):
			Input.set_joy_light(Controls.device, near.profile.shirt)


## Controller vibration: a short, solid knock for a clean hit, a rattle for a bad one.
func _feel(_who: Athlete, info: Dictionary) -> void:
	if not Controls.pad or not Settings.values.vibration:
		return
	var clean: float = info.rating.quality
	Input.start_joy_vibration(Controls.device, lerpf(0.9, 0.25, clean), lerpf(0.15, 0.45 + 0.45 * info.power, clean), lerpf(0.24, 0.11, clean))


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
	_time += delta
	stadium.near_side.visible = camera.position.z < 18.9
	if Input.is_action_just_pressed("camera") and hud.visible:
		Settings.change("camera", (Settings.values.camera + 1) % VIEWS.size())
		hud.say("Camera: " + Settings.CAMERAS[Settings.values.camera])
	var spot: Vector3 = (near as Human).aim_spot() if near is Human and Settings.values.aim else Vector3.INF
	_aim_ring.visible = spot != Vector3.INF
	if _aim_ring.visible:
		_aim_ring.position = Vector3(spot.x, 0.016, spot.z)
	if config.get("demo", false):
		_drift()
	else:
		aim_camera(1.0 - exp(-4.0 * delta))


## Blurs everything well behind `distance`, as a television lens does. 0 turns it off.
func lens(distance: float) -> void:
	if distance <= 0.0 or Quality.level < 2:
		camera.attributes = null
		return
	var a := camera.attributes as CameraAttributesPractical
	if not a:
		a = CameraAttributesPractical.new()
		a.dof_blur_far_enabled = true
		a.dof_blur_amount = 0.055
		a.dof_blur_far_transition = 9.0
		camera.attributes = a
	a.dof_blur_far_distance = distance


## Behind the menus: a slow glide around the court.
func _drift() -> void:
	var turn := 0.55 + sin(_time * 0.05) * 0.5
	camera.position = Vector3(sin(turn) * 17.5, 4.6 + sin(_time * 0.07) * 1.2, cos(turn) * 17.5)
	camera.look_at(Vector3(-2.2, 0.9, 0))


func aim_camera(blend: float) -> void:
	var view: Array = VIEWS[Settings.values.camera]
	var back: float = maxf(near.position.z, 10.5) + view[1]
	var place := Vector3(near.position.x * 0.5, view[0], back)
	camera.fov = view[2]
	camera.position = place if blend >= 1.0 else camera.position.lerp(place, blend)
	var focus := Vector3(camera.position.x * 0.5, 0.7, -0.5)
	_look = focus if blend >= 1.0 else _look.lerp(focus, blend)
	camera.look_at(_look)
