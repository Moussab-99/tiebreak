extends Node3D
## A jointed figure made of simple shapes, posed entirely by code. Faces -z.

const Stadium := preload("res://scripts/stadium.gd")

var _hips: Node3D
var _torso: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arm: Node3D
var _elbow: Node3D
var _off_arm: Node3D
var _phase := 0.0


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _shape(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = turn
	node.material_override = Stadium.material(color)
	parent.add_child(node)


func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	return mesh


func _ball(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return mesh


func _ready() -> void:
	var skin := Color(0.78, 0.56, 0.42)
	var shirt := Color(0.93, 0.94, 0.96)
	var shorts := Color(0.10, 0.14, 0.24)
	var accent := Color(0.90, 0.33, 0.20)
	_hips = _joint(self, Vector3(0, 0.92, 0))
	_shape(_hips, _capsule(0.155, 0.36), Vector3.ZERO, shorts, Vector3(0, 0, 90))
	for side in [-1.0, 1.0]:
		var leg := _joint(_hips, Vector3(side * 0.105, -0.04, 0))
		_shape(leg, _capsule(0.095, 0.34), Vector3(0, -0.13, 0), shorts)
		_shape(leg, _capsule(0.072, 0.46), Vector3(0, -0.24, 0), skin)
		var knee := _joint(leg, Vector3(0, -0.43, 0))
		_shape(knee, _capsule(0.055, 0.44), Vector3(0, -0.19, 0), skin)
		_shape(knee, _capsule(0.058, 0.16), Vector3(0, -0.34, 0), shirt)
		var shoe := BoxMesh.new()
		shoe.size = Vector3(0.10, 0.08, 0.27)
		_shape(knee, shoe, Vector3(0, -0.41, -0.05), accent)
		_legs.append(leg)
		_knees.append(knee)

	_torso = _joint(_hips, Vector3(0, 0.08, 0))
	_shape(_torso, _capsule(0.165, 0.56), Vector3(0, 0.22, 0), shirt)
	_shape(_torso, _capsule(0.095, 0.46), Vector3(0, 0.42, 0), shirt, Vector3(0, 0, 90))
	_shape(_torso, _capsule(0.05, 0.16), Vector3(0, 0.55, 0), skin)
	_shape(_torso, _ball(0.115), Vector3(0, 0.70, 0), skin)
	_shape(_torso, _ball(0.121), Vector3(0, 0.725, 0.014), Color(0.16, 0.10, 0.07))
	var band := CylinderMesh.new()
	band.top_radius = 0.123
	band.bottom_radius = 0.123
	band.height = 0.03
	_shape(_torso, band, Vector3(0, 0.725, 0), accent)

	_off_arm = _joint(_torso, Vector3(-0.23, 0.44, 0))
	_shape(_off_arm, _capsule(0.045, 0.32), Vector3(0, 0, -0.13), skin)
	_shape(_off_arm, _capsule(0.038, 0.30), Vector3(0.06, 0.03, -0.36), skin, Vector3(90, 25, 0))
	(_off_arm.get_child(0) as Node3D).rotation_degrees.x = 90

	_arm = _joint(_torso, Vector3(0.23, 0.44, 0))
	_shape(_arm, _capsule(0.047, 0.30), Vector3(0, 0, -0.13), skin, Vector3(90, 0, 0))
	_elbow = _joint(_arm, Vector3(0, 0, -0.27))
	_shape(_elbow, _capsule(0.039, 0.28), Vector3(0, 0, -0.12), skin, Vector3(90, 0, 0))
	_racket(_joint(_elbow, Vector3(0, 0, -0.26)), accent)


func _racket(hand: Node3D, accent: Color) -> void:
	_shape(hand, _ball(0.045), Vector3.ZERO, Color(0.78, 0.56, 0.42))
	_shape(hand, _capsule(0.016, 0.24), Vector3(0, 0, -0.08), Color(0.08, 0.08, 0.09), Vector3(90, 0, 0))
	_shape(hand, _capsule(0.012, 0.20), Vector3(0, 0, -0.24), accent, Vector3(90, 0, 0))
	var frame := TorusMesh.new()
	frame.inner_radius = 0.115
	frame.outer_radius = 0.140
	# The head stands on edge, strings facing the way the swing travels.
	var head := _joint(hand, Vector3(0, 0, -0.46))
	head.rotation_degrees.z = 90
	head.scale = Vector3(1, 1, 1.25)
	_shape(head, frame, Vector3.ZERO, accent)
	var strings := CylinderMesh.new()
	strings.top_radius = 0.118
	strings.bottom_radius = 0.118
	strings.height = 0.004
	var node := MeshInstance3D.new()
	node.mesh = strings
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(1, 1, 1, 0.45)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(node)


## `swing` runs from -1 (racket fully back) through 0 (contact) to 1 (finished).
## `ready` is 1 when not swinging at all. `side` is +1 forehand, -1 backhand.
func pose(delta: float, velocity: Vector3, swing: float, ready: float, side: float,
		height: float, lift: float) -> void:
	var speed := velocity.length()
	_phase += delta * (4.0 + speed * 2.0)
	var stride := clampf(speed / 6.0, 0.0, 1.0)
	var forward := -velocity.z / maxf(speed, 0.1)
	var sideways := velocity.x / maxf(speed, 0.1)
	for i in 2:
		var beat := sin(_phase + PI * i)
		_legs[i].rotation = Vector3(beat * 0.75 * stride * forward + 0.22, 0,
				beat * 0.42 * stride * sideways + (0.09 if i == 1 else -0.09))
		_knees[i].rotation.x = -0.42 - maxf(0.0, cos(_phase + PI * i)) * 1.0 * stride
	var crouch := 0.05 + 0.10 * clampf((1.0 - height) * 1.3, 0.0, 1.0) * (1.0 - ready)
	_hips.position.y = 0.92 - crouch + absf(sin(_phase)) * 0.035 * stride
	_hips.rotation = Vector3(-0.10 * stride * forward - 0.08, 0, -0.10 * stride * sideways)

	# Shoulder angles in radians: 0 points at the net, negative points right.
	var back := -2.15 if side > 0.0 else 1.75
	var hit := -1.05 if side > 0.0 else 0.95
	var done := 1.15 if side > 0.0 else -1.25
	var turn_back := -0.75 if side > 0.0 else 0.95
	var turn_done := 0.55 if side > 0.0 else -0.45
	var yaw: float
	var turn: float
	var pitch: float
	var level := asin(clampf((height - 1.36) / 1.05, -0.95, 0.9))
	if swing < 0.0:
		var t := (swing + 1.0) * (swing + 1.0)
		yaw = lerpf(back - turn_back, hit, t)
		turn = lerpf(turn_back, 0.0, t)
		pitch = lerpf(level - lift * 0.5 + 0.25, level, t)
	else:
		var t := 1.0 - (1.0 - swing) * (1.0 - swing)
		yaw = lerpf(hit, done - turn_done, t)
		turn = lerpf(0.0, turn_done, t)
		pitch = lerpf(level, 0.25 + lift, t)
	_torso.rotation = Vector3(-0.10, lerpf(turn, 0.0, ready), 0)
	_arm.rotation = Vector3(lerpf(pitch, -0.55, ready), lerpf(yaw, 0.12, ready), 0)
	_elbow.rotation = Vector3(lerpf(0.08, 0.75, ready), lerpf(0.0, 0.45, ready), 0)
	_off_arm.rotation = Vector3(lerpf(-0.25, -0.45, ready), lerpf(yaw * 0.35, -0.25, ready), 0)
