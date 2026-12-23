extends Node3D
## A jointed human figure built and posed entirely by code. Faces -z.
## Left-handers are the same figure mirrored.

const Stadium := preload("res://scripts/stadium.gd")

enum { GROUND, VOLLEY, OVERHEAD, UNDER }

var profile: Dictionary
var _root: Node3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _arm: Node3D
var _elbow: Node3D
var _hand: Node3D
var _off_arm: Node3D
var _off_elbow: Node3D
var _phase := 0.0
var _turn := 0.0
var _looks := {}


func _init(who: Dictionary) -> void:
	profile = who


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _shape(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = turn
	if not _looks.has(color):
		_looks[color] = Stadium.material(color, 0.75)
	node.material_override = _looks[color]
	parent.add_child(node)
	return node


func _ball(radius: float, stretch := 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * stretch
	mesh.radial_segments = 20
	mesh.rings = 12
	return mesh


## A smooth body part through oval slices: [height, half width, half depth, z offset].
func _loft(slices: Array, sides := 18) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for s in slices:
		for i in sides:
			var a := TAU * i / sides
			tool.add_vertex(Vector3(cos(a) * s[1], s[0], sin(a) * s[2] + (s[3] if s.size() > 3 else 0.0)))
	var rising: bool = slices[-1][0] > slices[0][0]
	for r in slices.size() - 1:
		for i in sides:
			var a := r * sides + i
			var b := r * sides + (i + 1) % sides
			var c := a + sides
			var d := b + sides
			for v in ([a, b, c, b, d, c] if rising else [a, c, b, b, c, d]):
				tool.add_index(v)
	# Close both ends.
	for end in [0, slices.size() - 1]:
		var s: Array = slices[end]
		tool.add_vertex(Vector3(0, s[0], s[3] if s.size() > 3 else 0.0))
		var middle: int = slices.size() * sides + (0 if end == 0 else 1)
		for i in sides:
			var a: int = end * sides + i
			var b: int = end * sides + (i + 1) % sides
			var up: bool = (end != 0) == rising
			for v in ([a, b, middle] if up else [b, a, middle]):
				tool.add_index(v)
	tool.generate_normals()
	return tool.commit()


func _ready() -> void:
	_root = _joint(self, Vector3.ZERO)
	var size: float = profile.height / 1.85
	_root.scale = Vector3(size * profile.hand, size, size)
	_build_legs()
	_build_torso()
	_build_head()
	_build_arms()
	pose(0.0, Vector3.ZERO, -1.0, 1.0, 1.0, 1.0, 0.4, GROUND)


func _build_legs() -> void:
	var skin: Color = profile.skin
	var sock := Color(0.95, 0.95, 0.95)
	_hips = _joint(_root, Vector3(0, 0.95, 0))
	_shape(_hips, _loft([[-0.10, 0.150, 0.115], [-0.03, 0.170, 0.125], [0.05, 0.146, 0.104], [0.10, 0.125, 0.088]]),
			Vector3.ZERO, profile.shorts)
	for side in [-1.0, 1.0]:
		var leg := _joint(_hips, Vector3(side * 0.092, -0.04, 0))
		# Shorts flare a little and stop above the knee.
		_shape(leg, _loft([[0.05, 0.088, 0.105], [-0.08, 0.102, 0.116], [-0.22, 0.106, 0.114], [-0.28, 0.108, 0.114], [-0.281, 0.080, 0.084]]),
				Vector3.ZERO, profile.shorts)
		_shape(leg, _loft([[-0.10, 0.082, 0.092], [-0.24, 0.076, 0.086], [-0.36, 0.060, 0.066], [-0.43, 0.053, 0.060], [-0.47, 0.050, 0.055]]),
				Vector3.ZERO, skin)
		var knee := _joint(leg, Vector3(0, -0.44, 0))
		_shape(knee, _ball(0.054), Vector3(0, 0, -0.004), skin)
		_shape(knee, _loft([[0.02, 0.050, 0.055], [-0.09, 0.056, 0.064, 0.010], [-0.17, 0.052, 0.060, 0.012], [-0.29, 0.036, 0.040, 0.004], [-0.38, 0.031, 0.036]]),
				Vector3.ZERO, skin)
		_shape(knee, _loft([[-0.27, 0.041, 0.046, 0.004], [-0.33, 0.038, 0.043], [-0.41, 0.038, 0.046]]), Vector3.ZERO, sock)
		var foot := _joint(knee, Vector3(0, -0.42, 0))
		_shape(foot, _loft([[0.11, 0.028, 0.030], [0.04, 0.043, 0.046], [-0.07, 0.049, 0.048, -0.004], [-0.15, 0.040, 0.034, -0.012], [-0.19, 0.020, 0.018, -0.018]]),
				Vector3(0, -0.012, 0.015), Color(0.95, 0.95, 0.96), Vector3(90, 0, 0))
		_shape(foot, _loft([[0.115, 0.038, 0.010], [0.0, 0.048, 0.011], [-0.10, 0.052, 0.011], [-0.18, 0.030, 0.009]]),
				Vector3(0, -0.055, 0.012), profile.trim, Vector3(90, 0, 0))
		_legs.append(leg)
		_knees.append(knee)
		_feet.append(foot)


func _build_torso() -> void:
	_torso = _joint(_hips, Vector3(0, 0.09, 0))
	_shape(_torso, _loft([[-0.12, 0.186, 0.142], [-0.03, 0.176, 0.130], [0.04, 0.160, 0.115], [0.14, 0.158, 0.110], [0.28, 0.186, 0.124, -0.004],
			[0.38, 0.196, 0.122], [0.45, 0.176, 0.100, 0.006], [0.495, 0.105, 0.074, 0.010], [0.515, 0.062, 0.060, 0.010]]),
			Vector3.ZERO, profile.shirt)
	_shape(_torso, _loft([[0.488, 0.072, 0.068, 0.008], [0.522, 0.066, 0.064, 0.006]]), Vector3.ZERO, profile.trim)
	_shape(_torso, _loft([[0.47, 0.058, 0.058, 0.008], [0.55, 0.052, 0.054, 0.002], [0.60, 0.053, 0.056, -0.004]]),
			Vector3.ZERO, profile.skin)


func _build_head() -> void:
	var skin: Color = profile.skin
	var hair: Color = profile.hair
	_head = _joint(_torso, Vector3(0, 0.555, 0))
	_head.scale = Vector3.ONE * 1.06
	_shape(_head, _loft([[0.0, 0.034, 0.040, -0.030], [0.025, 0.052, 0.066, -0.020], [0.075, 0.068, 0.086, -0.008], [0.13, 0.076, 0.094],
			[0.18, 0.075, 0.094, 0.003], [0.22, 0.060, 0.076, 0.004], [0.245, 0.030, 0.038, 0.004]]), Vector3.ZERO, skin)
	_shape(_head, _loft([[0.075, 0.013, 0.012, 0.0], [0.125, 0.007, 0.007, 0.008]], 8), Vector3(0, 0, -0.096), skin)
	for side in [-1.0, 1.0]:
		_shape(_head, _ball(0.012), Vector3(side * 0.030, 0.128, -0.080), Color(0.96, 0.96, 0.96))
		_shape(_head, _ball(0.007), Vector3(side * 0.030, 0.128, -0.089), Color(0.12, 0.08, 0.06))
		var brow := BoxMesh.new()
		brow.size = Vector3(0.030, 0.006, 0.010)
		_shape(_head, brow, Vector3(side * 0.031, 0.149, -0.086), hair)
		_shape(_head, _ball(0.018, 1.5), Vector3(side * 0.077, 0.115, 0.008), skin)
	var lips := BoxMesh.new()
	lips.size = Vector3(0.036, 0.007, 0.008)
	_shape(_head, lips, Vector3(0, 0.050, -0.088), skin.darkened(0.28))
	# Hair wraps the back and top and leaves the face clear.
	_shape(_head, _loft([[0.050, 0.060, 0.058, 0.040], [0.10, 0.080, 0.078, 0.030], [0.155, 0.083, 0.088, 0.018],
			[0.20, 0.080, 0.094, 0.007], [0.235, 0.062, 0.078, 0.004], [0.262, 0.028, 0.036, 0.004]]), Vector3.ZERO, hair)
	match profile["head"]:
		"cap":
			_shape(_head, _loft([[0.155, 0.085, 0.102, 0.004], [0.20, 0.084, 0.100, 0.004], [0.245, 0.064, 0.078, 0.006], [0.268, 0.026, 0.032, 0.006]]),
					Vector3.ZERO, profile.shirt)
			_shape(_head, _loft([[0.156, 0.066, 0.070], [0.166, 0.062, 0.068]]), Vector3(0, 0, -0.098), profile.shirt)
		"band":
			_shape(_head, _loft([[0.160, 0.086, 0.103, 0.004], [0.192, 0.085, 0.101, 0.004]]), Vector3.ZERO, profile.trim)
		"curly":
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 46:
				var a := rng.randf() * TAU
				var up := rng.randf()
				var out := sqrt(1.0 - up * up * 0.92)
				var spot := Vector3(cos(a) * out * 0.082, 0.165 + up * 0.095, sin(a) * out * 0.092 + 0.010)
				if spot.z < -0.055 and spot.y < 0.205:
					continue
				_shape(_head, _ball(rng.randf_range(0.018, 0.028)), spot, hair)


func _build_arms() -> void:
	var skin: Color = profile.skin
	_off_arm = _joint(_torso, Vector3(-0.205, 0.425, 0))
	_off_elbow = _arm_parts(_off_arm)
	var palm := _joint(_off_elbow, Vector3(0, 0, -0.25))
	_shape(palm, _loft([[0.02, 0.026, 0.020], [-0.04, 0.036, 0.018], [-0.10, 0.028, 0.013], [-0.13, 0.014, 0.008]]),
			Vector3.ZERO, skin, Vector3(90, 0, 0))
	_arm = _joint(_torso, Vector3(0.205, 0.425, 0))
	_elbow = _arm_parts(_arm)
	_hand = _joint(_elbow, Vector3(0, 0, -0.26))
	_shape(_elbow, _loft([[0.0, 0.031, 0.031], [-0.045, 0.030, 0.030]]), Vector3(0, 0, -0.185), Color(0.95, 0.95, 0.95), Vector3(90, 0, 0))
	_shape(_hand, _ball(0.040), Vector3(0, 0, -0.02), skin)
	_racket(_hand)


## Upper arm with a short sleeve, then the forearm. Arms point along -z.
func _arm_parts(arm: Node3D) -> Node3D:
	var skin: Color = profile.skin
	_shape(arm, _ball(0.054), Vector3.ZERO, profile.shirt)
	_shape(arm, _loft([[0.0, 0.052, 0.054], [-0.09, 0.052, 0.054], [-0.17, 0.056, 0.058], [-0.171, 0.044, 0.046]]),
			Vector3.ZERO, profile.shirt, Vector3(90, 0, 0))
	_shape(arm, _loft([[-0.155, 0.0562, 0.0582], [-0.176, 0.0572, 0.0592]]), Vector3.ZERO, profile.trim, Vector3(90, 0, 0))
	_shape(arm, _loft([[-0.10, 0.044, 0.046], [-0.18, 0.043, 0.046], [-0.26, 0.036, 0.038], [-0.29, 0.034, 0.036]]),
			Vector3.ZERO, skin, Vector3(90, 0, 0))
	var elbow := _joint(arm, Vector3(0, 0, -0.28))
	_shape(elbow, _ball(0.036), Vector3.ZERO, skin)
	_shape(elbow, _loft([[0.0, 0.035, 0.037], [-0.07, 0.039, 0.040], [-0.16, 0.030, 0.032], [-0.25, 0.023, 0.026]]),
			Vector3.ZERO, skin, Vector3(90, 0, 0))
	return elbow


func _racket(hand: Node3D) -> void:
	var frame_color := Color(0.10, 0.11, 0.13)
	_shape(hand, _loft([[0.09, 0.018, 0.016], [-0.12, 0.016, 0.014]], 8), Vector3.ZERO, Color(0.93, 0.93, 0.93), Vector3(90, 0, 0))
	for side in [-1.0, 1.0]:  # open throat
		_shape(hand, _loft([[0.0, 0.007, 0.010], [-0.17, 0.007, 0.010]], 8), Vector3(0, side * 0.006, -0.11),
				profile.trim if profile.trim.get_luminance() > 0.2 else Color(0.85, 0.30, 0.20), Vector3(90 + side * 18, 0, 0))
	var frame := TorusMesh.new()
	frame.inner_radius = 0.116
	frame.outer_radius = 0.134
	# The head stands on edge, strings facing the way the swing travels.
	var head := _joint(hand, Vector3(0, 0, -0.42))
	head.rotation_degrees.z = 90
	head.scale = Vector3(1, 1, 1.28)
	_shape(head, frame, Vector3.ZERO, frame_color)
	var strings := CylinderMesh.new()
	strings.top_radius = 0.118
	strings.bottom_radius = 0.118
	strings.height = 0.003
	var node := MeshInstance3D.new()
	node.mesh = strings
	var look := StandardMaterial3D.new()
	look.albedo_color = Color(0.95, 0.97, 0.90, 0.38)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(node)


## Where the tossing hand is, in world space.
func off_hand() -> Vector3:
	return _off_elbow.to_global(Vector3(0, 0, -0.33))


## `swing` runs from -1 (racket fully back) through 0 (contact) to 1 (finished).
## `ready` is 1 when not swinging at all. `side` is +1 forehand, -1 backhand.
## `velocity` is relative to the way the player faces.
func pose(delta: float, velocity: Vector3, swing: float, ready: float, side: float,
		height: float, lift: float, mode: int) -> void:
	velocity.x *= profile.hand  # the mirrored figure runs mirrored too
	var speed := velocity.length()
	_phase = fmod(_phase + delta * (5.0 + speed * 1.75), TAU)
	var stride := clampf(speed / 6.0, 0.0, 1.0)
	# Turn the body towards a run, but keep facing the net when shuffling or going back.
	var want := 0.0
	if speed > 2.6 and velocity.z < 1.5:
		want = clampf(atan2(-velocity.x, maxf(-velocity.z, 0.3)), -1.25, 1.25) * lerpf(0.35, 1.0, ready)
	_turn = lerpf(_turn, want, 1.0 - exp(-10.0 * delta))
	var local := velocity.rotated(Vector3.UP, -_turn)
	var forward := -local.z / maxf(speed, 0.1)
	var sideways := local.x / maxf(speed, 0.1)
	var active := 1.0 - ready
	var crouch := 0.055 + 0.13 * clampf((1.0 - height) * 1.3, 0.0, 1.0) * active
	if mode == OVERHEAD:
		crouch = lerpf(0.02, 0.16, clampf(-swing, 0.0, 1.0)) * active + 0.05 * ready
	var stance := lerpf(0.10, 0.17, active) * (1.0 - stride * 0.7)
	for i in 2:
		var beat := sin(_phase + PI * i)
		var rise := maxf(0.0, cos(_phase + PI * i))
		var way := 1.0 if i == 1 else -1.0
		var bend := crouch * 3.0
		_legs[i].rotation = Vector3(beat * 0.80 * stride * forward + bend + rise * 0.35 * stride, 0,
				beat * 0.40 * stride * sideways + way * stance)
		_knees[i].rotation.x = -bend * 2.0 - rise * 1.25 * stride
		_feet[i].rotation.x = bend - minf(beat, 0.0) * 0.3 * stride
	_hips.position.y = 0.955 - crouch * 0.85 + absf(sin(_phase)) * 0.035 * stride
	if mode == OVERHEAD and swing > -0.35 and swing < 0.5 and active > 0.5:
		_hips.position.y += 0.22 * cos((swing - 0.05) * 2.2)  # jumps into serve and smash
	_hips.rotation = Vector3(-0.13 * stride * forward - 0.07, _turn, -0.10 * stride * sideways)

	var arm := Vector3.ZERO     # x lifts the arm, y swings it (0 = at the net, - = right)
	var bend_arm := Vector3.ZERO
	var twist := 0.0
	var lean := -0.10
	match mode:
		OVERHEAD:
			if swing < 0.0:
				var t := clampf(swing + 1.0, 0.0, 1.0)
				var snap := t * t * t
				arm = Vector3(lerpf(0.55, 1.52, t), lerpf(-1.5, -0.12, t), 0)
				bend_arm = Vector3(lerpf(1.9, 0.0, snap), 0, 0)
				twist = lerpf(-1.05, 0.10, t)
				lean = lerpf(0.22, -0.14, t)
			else:
				var t := 1.0 - (1.0 - swing) * (1.0 - swing)
				arm = Vector3(lerpf(1.52, -0.75, t), lerpf(-0.12, 0.75, t), 0)
				bend_arm = Vector3(0.0, lerpf(0.0, 0.4, t), 0)
				twist = lerpf(0.10, 0.70, t)
				lean = lerpf(-0.14, -0.50, t)
		UNDER:
			var t := swing * 0.5 + 0.5
			arm = Vector3(lerpf(-1.1, -0.15, t), lerpf(-2.3, 0.2, t), 0)
			twist = lerpf(-0.5, 0.2, t)
		_:
			# Angles in radians for: racket back, contact, finish.
			var short := 0.45 if mode == VOLLEY else 1.0
			var hit := -1.05 if side > 0.0 else 0.95
			var back := hit + (-1.10 if side > 0.0 else 0.80) * short
			var done := hit + (2.20 if side > 0.0 else -2.20) * short * (0.6 if mode == VOLLEY else 1.0)
			var turn_back := (-0.75 if side > 0.0 else 0.95) * short
			var turn_done := (0.55 if side > 0.0 else -0.45) * short
			var level := asin(clampf((height - 1.40) / 1.05, -0.95, 0.95))
			var pitch: float
			var yaw: float
			if swing < 0.0:
				var t := (swing + 1.0) * (swing + 1.0)
				yaw = lerpf(back - turn_back * 0.35, hit, t)
				twist = lerpf(turn_back, 0.0, t)
				pitch = lerpf(level - lift * 0.5 + 0.25, level, t)
			else:
				var t := 1.0 - (1.0 - swing) * (1.0 - swing)
				yaw = lerpf(hit, done - turn_done, t)
				twist = lerpf(0.0, turn_done, t)
				pitch = lerpf(level, 0.25 + lift, t)
				bend_arm = Vector3(0, (0.9 if side > 0.0 else -0.2) * t * short, 0)
			arm = Vector3(pitch, yaw, 0)
			bend_arm.x += 0.08
	_torso.rotation = Vector3(lerpf(lean, -0.14, ready), lerpf(twist, -_turn * 0.55, ready), 0)
	var pump := sin(_phase) * 0.35 * stride
	_arm.rotation = arm.lerp(Vector3(-0.75 + pump, -0.10, 0), ready)
	_elbow.rotation = bend_arm.lerp(Vector3(0.95, 0.55, 0), ready)
	# Keep the eyes level and on the net.
	_head.rotation = Vector3(-_torso.rotation.x * 0.7 - _hips.rotation.x, -(_torso.rotation.y + _turn) * 0.75, 0)

	# The other arm: on the racket, balancing, or up for the toss.
	var rest := Vector3(-0.75 - pump, -0.05, 0)
	var rest_bend := Vector3(0.85, -0.55, 0)
	if mode == OVERHEAD:
		var up := clampf(-swing * 1.6, 0.0, 1.0)
		rest = rest.lerp(Vector3(lerpf(-0.6, 1.25, up), 0.15, 0), active)
		rest_bend = rest_bend.lerp(Vector3(lerpf(0.9, 0.05, up), 0, 0), active)
	elif mode == UNDER:
		rest = rest.lerp(Vector3(-0.15, 0.0, 0), active)
		rest_bend = rest_bend.lerp(Vector3.ZERO, active)
	elif side > 0.0 or not profile.two_handed or mode == VOLLEY:
		rest = rest.lerp(Vector3(-0.20, 0.55 + twist * 0.4, 0), active)
		rest_bend = rest_bend.lerp(Vector3(0.25, -0.25, 0), active)
	_off_arm.rotation = rest
	_off_elbow.rotation = rest_bend
	if side < 0.0 and profile.two_handed and mode == GROUND and active > 0.05:
		# Two-handed backhand: reach for the grip with a natural elbow bend.
		var grip := _torso.global_transform.affine_inverse() * _hand.to_global(Vector3(0, 0, -0.09)) - _off_arm.position
		var far := clampf(grip.length(), 0.12, 0.55)
		var fold := acos(clampf((0.28 * 0.28 + far * far - 0.30 * 0.30) / (2.0 * 0.28 * far), -1.0, 1.0))
		var aim := _towards(grip) * Basis(Vector3.RIGHT, -fold)
		var there := Vector3(0, 0, -far).rotated(Vector3.RIGHT, fold) - Vector3(0, 0, -0.28)
		var inner := _towards(there)
		_off_arm.basis = Basis(_off_arm.basis.get_rotation_quaternion().slerp(aim.get_rotation_quaternion(), active))
		_off_elbow.basis = Basis(_off_elbow.basis.get_rotation_quaternion().slerp(inner.get_rotation_quaternion(), active))


static func _towards(way: Vector3) -> Basis:
	if way.length() < 0.001:
		return Basis.IDENTITY
	way = way.normalized()
	return Basis.looking_at(way, Vector3.BACK if absf(way.y) > 0.99 else Vector3.UP)
