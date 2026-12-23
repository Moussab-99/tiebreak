extends Node3D
## The ball on screen: runs the physics and keeps a prediction of its path.

const Physics := preload("res://scripts/rules/ball_physics.gd")

signal touched(event: int, at: Vector3)

const TRAIL := 16

var state := Physics.State.new(Vector3(0, -5, 0))
var live := false
var path := {}
var path_age := 0.0
var bounces := 0            # since it was last hit
var _dots: Array[MeshInstance3D] = []
var _history: Array[Vector3] = []
var _visual: MeshInstance3D


func _ready() -> void:
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.84, 0.95, 0.20)
	look.emission_enabled = true
	look.emission = Color(0.45, 0.55, 0.05)
	var mesh := SphereMesh.new()
	mesh.radius = 0.052  # drawn a little larger than life so it is easy to follow
	mesh.height = 0.104
	mesh.material = look
	_visual = MeshInstance3D.new()
	_visual.mesh = mesh
	add_child(_visual)
	for i in TRAIL:
		var fade := StandardMaterial3D.new()
		fade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fade.albedo_color = Color(0.95, 1.0, 0.55, 0.30 * (1.0 - float(i) / TRAIL))
		var dot := MeshInstance3D.new()
		var small := SphereMesh.new()
		small.radius = lerpf(0.045, 0.012, float(i) / TRAIL)
		small.height = small.radius * 2.0
		small.radial_segments = 8
		small.rings = 4
		small.material = fade
		dot.mesh = small
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.top_level = true
		add_child(dot)
		_dots.append(dot)
	visible = false


func launch(from: Physics.State) -> void:
	state = from
	position = state.pos  # so nothing reads where the previous ball ended up
	live = true
	visible = true
	bounces = 0
	_history.clear()
	_forecast()


## Carried by a server: shown at `at`, not flying.
func carry(at: Vector3) -> void:
	live = false
	visible = true
	path = {}
	position = at
	state = Physics.State.new(at)
	for dot in _dots:
		dot.visible = false


func stop() -> void:
	live = false
	visible = false
	path = {}
	for dot in _dots:
		dot.visible = false


## Shown somewhere without flying, leaving a trail.
func replay(at: Vector3, shown: bool) -> void:
	visible = shown
	position = at
	_history.push_front(at)
	if _history.size() > TRAIL * 2:
		_history.pop_back()
	_draw_trail()


func _forecast() -> void:
	path = Physics.predict(state, 4.0, 1.0 / 120.0, bounces)
	path_age = 0.0


func _physics_process(delta: float) -> void:
	if not live:
		return
	path_age += delta
	for i in 2:
		var event := Physics.step(state, delta / 2.0)
		if event != Physics.NONE and event != Physics.ROLL:
			if event == Physics.BOUNCE:
				bounces += 1
			_forecast()
			touched.emit(event, state.pos)
	replay(state.pos, true)


func _draw_trail() -> void:
	for i in TRAIL:
		var k := i * 2 + 1
		_dots[i].visible = visible and k < _history.size()
		if _dots[i].visible:
			_dots[i].global_position = _history[k]
