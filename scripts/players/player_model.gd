extends Node3D
## A realistic player: a skinned human whose skeleton is posed entirely by code.
## Faces -z. Poses are worked out for a right-hander; for a left-hander each one
## is mirrored as it is applied to the bones.
##
## All maths happens in skeleton space. In the model files every bone rests with
## no rotation, so a bone's pose is simply "where it points now" against "where
## it points at rest" (see _aim).

const Racket := preload("res://scripts/players/racket.gd")

enum { GROUND, VOLLEY, OVERHEAD, UNDER }
enum { PLAY, RELAXED, CELEBRATE, DOWN }

const WRIST := -0.30        # how the hand drops from the forearm line
const GRIP := 0.72          # angle of the handle across the palm

## Keyframes per stroke: [swing, hip turn, chest twist, lean, arm lift, arm yaw, elbow, roll].
## Roll turns the bend of the elbow: 0 folds upwards, positive folds to the left.
## Arm yaw is relative to the chest: 0 is straight ahead, negative is out to the right.
const FOREHAND := [
	[-1.0, -0.62, -0.62, -0.10, -0.42, -1.30, 1.05, 0.0],
	[-0.45, -0.50, -0.50, -0.14, -0.62, -1.45, 0.62, 0.0],
	[0.0, -0.05, -0.05, -0.12, -0.20, -0.95, 0.45, 0.0],
	[0.40, 0.25, 0.35, -0.10, 0.10, -0.10, 0.95, 0.55],
	[1.0, 0.38, 0.50, -0.06, 0.12, 0.05, 2.15, 1.05],
]
const BACKHAND_TWO := [
	[-1.0, 0.62, 0.66, -0.10, -0.50, 0.95, 0.75, 0.0],
	[-0.45, 0.52, 0.58, -0.14, -0.70, 0.98, 0.55, 0.0],
	[0.0, 0.15, 0.18, -0.12, -0.30, 0.55, 0.50, 0.0],
	[0.40, -0.10, -0.15, -0.10, -0.05, 0.10, 0.95, -0.40],
	[1.0, -0.30, -0.42, -0.06, 0.28, 0.25, 2.05, -0.95],
]
const BACKHAND_ONE := [
	[-1.0, 0.75, 0.75, -0.12, -0.35, 0.85, 1.10, 0.0],
	[-0.45, 0.70, 0.66, -0.16, -0.70, 0.75, 0.55, 0.0],
	[0.0, 0.52, 0.38, -0.12, -0.20, -0.10, 0.15, 0.0],
	[0.40, 0.48, 0.28, -0.06, 0.25, -0.90, 0.10, 0.0],
	[1.0, 0.45, 0.25, -0.02, 0.62, -1.35, 0.20, 0.0],
]
const SERVE := [
	[-1.0, -0.95, -0.35, 0.20, 0.28, -1.30, 1.75, 0.0],
	[-0.45, -0.70, -0.25, 0.10, 0.62, -1.30, 2.35, 0.0],
	[0.0, -0.20, 0.05, -0.16, 1.45, -0.35, 0.05, 0.0],
	[0.35, 0.10, 0.30, -0.42, 0.10, 0.25, 0.15, 0.0],
	[1.0, 0.25, 0.45, -0.52, -0.75, 0.80, 0.45, 0.0],
]
const SMASH := SERVE
const UNDERARM := [
	[-1.0, -0.55, -0.35, -0.10, -1.35, -2.20, 0.20, 0.0],
	[0.0, -0.15, 0.0, -0.18, -0.95, -0.40, 0.10, 0.0],
	[1.0, 0.10, 0.25, -0.08, 0.15, 0.20, 0.50, 0.0],
]

var profile: Dictionary
var look_at_point := Vector3.INF    # what the eyes follow, in the world
var contact_point := Vector3.INF    # where racket and ball meet, in the world
var hand_target := Vector3.INF      # what the free hand reaches for (the ball, when serving)
var mood := PLAY

var _root: Node3D
var _bones: Skeleton3D
var _racket: Node3D
var _id := {}
var _bone_for: PackedInt32Array = []   # the bone that shows bone i (the other side's, if left-handed)
var _rest: Array[Vector3] = []
var _up: PackedInt32Array = []
var _now: Array[Basis] = []
var _at: Array[Vector3] = []
var _frames := {}                    # rest direction frames, by bone
var _clock := 0.0
var _turn := 0.0
var _hop := 0.0
var _mood_blend := [1.0, 0.0, 0.0, 0.0]
var _hips_low := 0.0
var _head_look := Vector2.ZERO
var _feet := []                      # {at, from, to, t, stepping, yaw}
var _arm := Vector4(-0.8, 0, 0, 0)
var _stick := Transform3D()          # the racket, before any mirroring


func _init(who: Dictionary) -> void:
	profile = who
	for i in 2:
		_feet.append({"at": Vector3.INF, "from": Vector3.ZERO, "to": Vector3.ZERO, "t": 1.0, "stepping": false, "way": Vector3.FORWARD})


func _ready() -> void:
	_root = Node3D.new()
	add_child(_root)
	var scene: Node3D = load("res://assets/players/%s.glb" % profile.id).instantiate()
	_root.add_child(scene)
	_bones = scene.find_children("*", "Skeleton3D", true, false)[0]
	for i in _bones.get_bone_count():
		_id[_bones.get_bone_name(i)] = i
		_rest.append(_bones.get_bone_global_rest(i).origin)
		_up.append(_bones.get_bone_parent(i))
		_now.append(Basis.IDENTITY)
		_at.append(_rest[i])
	for i in _bones.get_bone_count():
		var title := _bones.get_bone_name(i)
		if profile.hand < 0.0 and title.ends_with("_R"):
			title = title.trim_suffix("_R") + "_L"
		elif profile.hand < 0.0 and title.ends_with("_L"):
			title = title.trim_suffix("_L") + "_R"
		_bone_for.append(_id[title])
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 2.0
		for s in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(s, _material(mesh.mesh.surface_get_material(s).resource_name))
	_rest_frames()
	_racket = Racket.new(profile.trim if profile.trim.get_luminance() > 0.15 else profile.shirt)
	_root.add_child(_racket)
	_curl("R", 1.0)
	pose(0.0, Vector3.ZERO, -1.0, 1.0, 1.0, 1.0, 0.4, GROUND)


# ---------------------------------------------------------------- appearance

static func _picture(file: String) -> Texture2D:
	return load("res://assets/players/" + file)


func _material(part: String) -> Material:
	if part in ["shirt", "shorts"]:
		var kit := ShaderMaterial.new()
		kit.shader = preload("res://shaders/kit.gdshader")
		var shirt := part == "shirt"
		kit.set_shader_parameter("main_color", profile.shirt if shirt else profile.shorts)
		kit.set_shader_parameter("trim_color", profile.trim if shirt else profile.shorts.lightened(0.12))
		kit.set_shader_parameter("style", profile.kit if shirt else 9)
		var s := _rest[_id.upperarm1_R]
		var e := _rest[_id.forearm1_R]
		kit.set_shader_parameter("shoulder", Vector2(absf(s.x), s.y))
		kit.set_shader_parameter("elbow", Vector2(absf(e.x), e.y))
		kit.set_shader_parameter("hem", _rest[_id.shin_R].y + 0.075)
		kit.set_shader_parameter("textured", shirt)
		if shirt:
			kit.set_shader_parameter("shade", _picture("shirt_shade.jpg"))
			kit.set_shader_parameter("folds", _picture("shirt_normal.jpg"))
		return kit
	var m := StandardMaterial3D.new()
	m.roughness = 0.62
	match part:
		"skin":
			m.albedo_texture = _picture("skin_%s.jpg" % profile.skin)
			m.metallic_specular = 0.35
		"hair":
			m.albedo_texture = _picture("hair_%s.webp" % profile.hair_style)
			m.albedo_color = profile.hair.lightened(0.10)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.35
			m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.7
		"eyes":
			m.albedo_texture = _picture("eyes_%s.webp" % profile.eyes)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.roughness = 0.15
		"brows":
			m.albedo_texture = _picture("brows_%s.webp" % profile.brows)
			m.albedo_color = profile.hair.lightened(0.05)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"lashes":
			m.albedo_texture = _picture("lashes.webp")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"shoes":
			m.albedo_texture = _picture("shoes.jpg")
			m.roughness = 0.8
		"cap":
			m.albedo_color = profile.shirt
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.9
		"band":
			m.albedo_color = profile.trim
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.95
	return m


# ---------------------------------------------------------------- bone maths

static func _frame(way: Vector3, hint: Vector3) -> Basis:
	if way.length_squared() < 0.000001:
		return Basis.IDENTITY
	way = way.normalized()
	if absf(way.dot(hint.normalized())) > 0.995:
		hint = Vector3(hint.y, hint.z, hint.x) + Vector3(0.01, 0.02, 0.03)
	return Basis.looking_at(way, hint)


func _rest_frames() -> void:
	for s in ["L", "R"]:
		var shoulder: Vector3 = _rest[_id["upperarm1_" + s]]
		var elbow: Vector3 = _rest[_id["forearm1_" + s]]
		var wrist: Vector3 = _rest[_id["hand_" + s]]
		var knuckle: Vector3 = _rest[_id["finger31_" + s]]
		var thumb: Vector3 = _rest[_id["finger12_" + s]]
		_frames["arm" + s] = _frame(elbow - shoulder, Vector3.FORWARD).inverse()
		_frames["fore" + s] = _frame(wrist - elbow, Vector3.FORWARD).inverse()
		_frames["hand" + s] = _frame(knuckle - wrist, thumb - wrist).inverse()
		var hip: Vector3 = _rest[_id["thigh_" + s]]
		var knee: Vector3 = _rest[_id["shin_" + s]]
		var ankle: Vector3 = _rest[_id["foot_" + s]]
		_frames["thigh" + s] = _frame(knee - hip, Vector3.FORWARD).inverse()
		_frames["shin" + s] = _frame(ankle - knee, Vector3.FORWARD).inverse()


## Closes the fingers of one hand: 0 is open, 1 is a fist around the racket.
func _curl(s: String, amount: float) -> void:
	var wrist: Vector3 = _rest[_id["hand_" + s]]
	var way := (_rest[_id["finger31_" + s]] - wrist).normalized()
	var frame: Basis = _frames["hand" + s].inverse()
	var palm := -frame.x if s == "R" else frame.x
	var axis := way.cross(palm).normalized()
	var bends := [1.05, 1.15, 0.75]
	for f in range(2, 6):
		for k in 3:
			var spread := (f - 3.5) * 0.06
			_show_bone(_id["finger%d%d_%s" % [f, k + 1, s]],
					Quaternion(axis, bends[k] * lerpf(0.22, 1.0, amount) * (1.0 + spread)))
	var thumb_way: Vector3 = (_rest[_id["finger13_" + s]] - _rest[_id["finger11_" + s]]).normalized()
	var thumb_axis := thumb_way.cross(palm - way * 0.2).normalized()
	for k in 3:
		_show_bone(_id["finger1%d_%s" % [k + 1, s]], Quaternion(thumb_axis, [0.30, 0.40, 0.55][k] * lerpf(0.2, 1.0, amount)))


func _show_bone(i: int, turn: Quaternion) -> void:
	if profile.hand < 0.0:
		turn = Quaternion(turn.x, -turn.y, -turn.z, turn.w)
	_bones.set_bone_pose_rotation(_bone_for[i], turn)


func _place(bone: String, basis: Basis) -> int:
	var i: int = _id[bone]
	var p := _up[i]
	_now[i] = basis
	_at[i] = _at[p] + _now[p] * (_rest[i] - _rest[p])
	_show_bone(i, (_now[p].inverse() * basis).get_rotation_quaternion())
	return i


static func _blend(a: Basis, b: Basis, t: float) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), t))


static func _turn_to(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized()
	b = b.normalized()
	if a.dot(b) > 0.99999:
		return Quaternion.IDENTITY
	if a.dot(b) < -0.9999:
		return Quaternion(Vector3.UP, PI)
	return Quaternion(a, b)


## Two-bone reach. Returns the directions of the upper and lower part.
static func _reach(from: Vector3, to: Vector3, a: float, b: float, pole: Vector3) -> Array[Vector3]:
	var line := to - from
	var far := clampf(line.length(), absf(a - b) + 0.01, (a + b) * 0.9995)
	var way := line.normalized()
	var side := (pole - way * pole.dot(way)).normalized()
	var cosine := clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0)
	var joint := way * a * cosine + side * a * sqrt(1.0 - cosine * cosine)
	return [joint.normalized(), (way * far - joint).normalized()]


static func _keys(table: Array, at: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in table.size() - 1:
		if at <= table[k + 1][0] or k == table.size() - 2:
			var a: Array = table[k]
			var b: Array = table[k + 1]
			var t := clampf(inverse_lerp(a[0], b[0], at), 0.0, 1.0)
			for i in range(1, a.size()):
				out.append(lerpf(a[i], b[i], t))
			break
	return out


# ---------------------------------------------------------------- posing

## A small hop, as players do just before the opponent hits.
func split_step() -> void:
	_hop = 0.30


## `velocity` is relative to the way the player faces. `swing` runs from -1 (racket
## back) through 0 (contact) to 1 (finished); `ready` is 1 when not swinging.
## `side` is +1 forehand, -1 backhand. `lift` is how much the stroke rises.
func pose(delta: float, velocity: Vector3, swing: float, ready: float, side: float,
		height: float, lift: float, mode: int) -> void:
	_clock += delta
	_hop = maxf(_hop - delta, 0.0)
	for k in 4:
		_mood_blend[k] = move_toward(_mood_blend[k], 1.0 if mood == k else 0.0, delta * 3.0 if delta > 0.0 else 1.0)
	var active := 1.0 - ready
	var speed := velocity.length()
	var stride := clampf(speed / 5.5, 0.0, 1.0)
	var mirror := Basis.from_scale(Vector3(profile.hand, 1, 1))
	var to_bones := Transform3D(mirror) * _root.global_transform.affine_inverse()
	var local := Vector3(velocity.x * profile.hand, 0, velocity.z)

	# --- which stroke, and where its body parts should be
	var table: Array = FOREHAND
	if mode == OVERHEAD:
		table = SERVE
	elif mode == UNDER:
		table = UNDERARM
	elif side < 0.0:
		table = BACKHAND_TWO if profile.two_handed else BACKHAND_ONE
	var two_hands: bool = side < 0.0 and profile.two_handed and mode == GROUND
	var k := _keys(table, swing)
	if mode == VOLLEY:  # a short punch around the contact position
		var hit := _keys(table, 0.0)
		for i in k.size():
			k[i] = lerpf(hit[i], k[i], 0.42 if swing < 0.0 else 0.30)
		k[3] += 0.25 * clampf(-swing, 0.0, 1.0)
	if mode in [GROUND, VOLLEY]:
		k[3] += (height - 1.05) * 0.55
		if swing < 0.0:
			k[3] -= (lift - 0.3) * 0.55 * clampf(-swing * 1.4, 0.0, 1.0)
		else:
			k[3] += (lift - 0.4) * 0.9 * swing
			if lift < 0.0:  # slices finish low and long
				k[5] = lerpf(k[5], 0.35, swing)
				k[6] *= 1.0 - swing

	# --- hips: turn into runs and swings, sink for low balls, rise into serves
	var want_turn := 0.0
	if speed > 2.4 and local.z < 1.8:
		want_turn = clampf(atan2(-local.x, maxf(-local.z, 0.4)), -1.35, 1.35) * lerpf(0.25, 1.0, ready) * stride
	_turn = lerpf(_turn, want_turn, 1.0 - exp(-11.0 * delta)) if delta > 0.0 else want_turn
	var play: float = _mood_blend[PLAY]
	var hip_yaw := _turn + k[0] * active
	var breath := sin(_clock * 1.9) * 0.006
	var crouch := lerpf(0.02, 0.085, play) + stride * 0.035 + absf(sin(_clock * 2.6)) * 0.012 * play * (1.0 - stride)
	if mode == OVERHEAD:
		crouch = lerpf(crouch, 0.13 * clampf(-swing * 1.6 - 0.2, 0.0, 1.0), active)
	else:
		crouch += active * (0.05 + 0.24 * clampf(1.0 - height, 0.0, 0.7))
	_hips_low = lerpf(_hips_low, crouch, 1.0 - exp(-14.0 * delta)) if delta > 0.0 else crouch
	var jump := 0.0
	if mode == OVERHEAD and active > 0.5:
		jump = 0.24 * maxf(cos(clampf((swing - 0.02) * 2.6, -PI / 2, PI / 2)), 0.0)
	if _hop > 0.0:
		jump = maxf(jump, 0.07 * sin(_hop / 0.30 * PI))
	var ahead := -local.z / maxf(speed, 0.1) * stride
	var lean := lerpf(-0.10 * play - 0.02, k[2], active) - 0.12 * maxf(ahead, 0.0)
	var hips := Basis(Vector3.UP, hip_yaw) * Basis(Vector3.RIGHT, lean * 0.35)
	var run_frame := Basis(Vector3.UP, _turn)

	_step_feet(delta, velocity, active, side, mode, swing)

	var root_at := _rest[0] + Vector3(0, jump - _hips_low, 0)
	root_at += Vector3(0, 0, -lean * -0.10)
	# The weight moves over the feet, from back foot to front foot in a swing.
	root_at += Vector3(0, 0, lerpf(0.07, -0.10, clampf(swing + 0.8, 0.0, 1.0)) * active)
	_now[0] = hips
	_at[0] = root_at
	_bones.set_bone_pose_position(0, root_at * Vector3(profile.hand, 1, 1))
	_show_bone(0, hips.get_rotation_quaternion())

	# --- spine and head
	var twist := k[1] * active - (_turn * 0.55) * ready
	var pump := 0.0
	if stride > 0.05:
		var a: Vector3 = to_bones * (_feet[0].at as Vector3)
		var b: Vector3 = to_bones * (_feet[1].at as Vector3)
		pump = clampf((b - a).dot(run_frame.z) * 1.1, -1.0, 1.0) * stride
	twist += pump * 0.16 * ready
	var slump: float = _mood_blend[DOWN] * 0.22
	var part := Basis(Vector3.UP, twist / 3.0) * Basis(Vector3.RIGHT, (lean * 0.65 - slump) / 3.0 + breath)
	if mode == OVERHEAD:  # shoulders tilt: up on the tossing side, then over the top
		part *= Basis(Vector3.BACK, lerpf(-0.10, 0.13, clampf(swing + 1.0, 0.0, 1.0)) * active)
	for bone in ["spine1", "spine2", "chest"]:
		var i: int = _id[bone]
		_place(bone, _now[_up[i]] * part)
	var chest := _now[_id.chest]
	_look(delta, to_bones, chest, slump)

	# --- racket arm
	var ready_arm := Vector4(-0.92 + pump * 0.45, 0.10, 1.35 + absf(pump) * 0.2, 0)
	ready_arm = ready_arm.lerp(Vector4(-1.32 + pump * 0.25 + sin(_clock * 1.2) * 0.015, -0.14, 0.32, 0), _mood_blend[RELAXED] + _mood_blend[DOWN])
	ready_arm = ready_arm.lerp(Vector4(-0.35, -0.55, 1.9 + sin(_clock * 11.0) * 0.22, 0), _mood_blend[CELEBRATE])
	var arm := ready_arm.lerp(Vector4(k[3], k[4], k[5], k[6]), active)
	_arm = _arm.lerp(arm, 1.0 - exp(-32.0 * delta)) if delta > 0.0 else arm
	_racket_arm(to_bones, chest, active, swing, side, mode)
	_free_arm(to_bones, chest, active, swing, pump, two_hands, mode)
	_legs(to_bones, jump)


func _look(delta: float, to_bones: Transform3D, chest: Basis, slump: float) -> void:
	var want := Vector2.ZERO
	var base := chest.get_euler()
	if look_at_point != Vector3.INF and mood == PLAY:
		var way := to_bones * look_at_point - (_at[_id.chest] + Vector3(0, 0.25, 0))
		want.x = atan2(-way.x, -way.z)
		want.y = atan2(way.y, Vector2(way.x, way.z).length())
	elif mood == DOWN:
		want.y = -0.55
	want.x = clampf(wrapf(want.x - base.y, -PI, PI), -1.15, 1.15) + base.y
	want.y = clampf(want.y, -0.75, 0.95)
	_head_look = _head_look.lerp(want, 1.0 - exp(-14.0 * delta)) if delta > 0.0 else want
	var gaze := Basis(Vector3.UP, _head_look.x) * Basis(Vector3.RIGHT, _head_look.y * 0.85 - slump * 0.4)
	_place("neck", _blend(chest, gaze, 0.45))
	_place("head", _blend(chest, gaze, 0.95))


## Shoulder blades rise and slide with the arm, so raised arms look natural.
func _shoulder(s: String, chest: Basis, way: Vector3) -> Vector3:
	var sign_ := 1.0 if s == "R" else -1.0
	var up := clampf(way.dot(chest.y), -0.3, 1.0)
	var front := clampf(-way.dot(chest.z), -0.4, 1.0)
	_place("clavicle_" + s, chest * Basis(Vector3.BACK, sign_ * maxf(up + 0.15, 0.0) * 0.42) * Basis(Vector3.UP, sign_ * front * 0.20))
	var i: int = _id["upperarm1_" + s]
	return _at[_up[i]] + _now[_up[i]] * (_rest[i] - _rest[_up[i]])


## Sets all arm bones from frames that point along each part (-z) with +y on the
## side the elbow bends towards.
func _set_arm(s: String, upper: Basis, fore: Basis, hand: Basis) -> void:
	var full: Basis = upper * _frames["arm" + s]
	var clavicle: Basis = _now[_id["clavicle_" + s]]
	var i: int = _id["upperarm1_" + s]
	var rest_way: Vector3 = _rest[_id["forearm1_" + s]] - _rest[i]
	var plain := Basis(_turn_to(clavicle * rest_way, -upper.z)) * clavicle
	_place("upperarm1_" + s, _blend(plain, full, 0.45))
	_place("upperarm2_" + s, _blend(plain, full, 0.85))
	var fore_basis: Basis = fore * _frames["fore" + s]
	var hand_basis: Basis = hand * _frames["hand" + s]
	_place("forearm1_" + s, _blend(full, fore_basis, 1.0))
	# Half of the wrist's twist happens along the forearm.
	var rest_fore: Basis = _frames["fore" + s]
	var untwisted: Basis = Basis(_turn_to(hand_basis * (rest_fore.inverse() * Vector3.FORWARD), -fore.z)) * hand_basis
	_place("forearm2_" + s, _blend(fore_basis, untwisted, 0.5))
	_place("hand_" + s, hand_basis)


func _length(a: String, b: String) -> float:
	return _rest[_id[a]].distance_to(_rest[_id[b]])


func _racket_arm(to_bones: Transform3D, chest: Basis, active: float, swing: float, side: float, mode: int) -> void:
	var upper := chest * Basis.from_euler(Vector3(_arm.x, _arm.y, 0)) * Basis(Vector3.BACK, _arm.w)
	var shoulder := _shoulder("R", chest, -upper.z)
	var bend := _arm.z
	var a := _length("upperarm1_R", "forearm1_R")
	var b := _length("forearm1_R", "hand_R")
	var palm_at := 0.085
	var near := 0.0
	if contact_point != Vector3.INF and active > 0.3:
		near = smoothstep(0.0, 1.0, clampf(1.0 - absf(swing) / (0.55 if swing < 0.0 else 0.22), 0.0, 1.0)) * active
	if near > 0.0:  # line the strings up with the ball
		var ball := to_bones * contact_point - shoulder
		var low := 0.0
		var high := 2.2
		for i in 9:
			var mid := (low + high) * 0.5
			if _sweet(mid, a, b, palm_at).length() > ball.length():
				low = mid
			else:
				high = mid
		bend = lerpf(bend, (low + high) * 0.5, near)
		var hit := upper * _sweet(bend, a, b, palm_at)
		upper = Basis(Quaternion.IDENTITY.slerp(_turn_to(hit, ball), near)) * upper
	var fore := upper * Basis(Vector3.RIGHT, bend)
	var hand := fore * Basis(Vector3.RIGHT, WRIST)
	var stick := hand * Basis(Vector3.RIGHT, GRIP)
	if near > 0.0:  # and turn the string bed to face the net
		var net := Vector3(0, 0.05, -1)
		var x := -net if side > 0.0 or mode == OVERHEAD else net
		x = (x - stick.z * x.dot(stick.z)).normalized()
		var square := Basis(x, stick.z.cross(x), stick.z)
		stick = _blend(stick, square, near * 0.9)
		hand = stick * Basis(Vector3.RIGHT, -GRIP)
	_set_arm("R", upper, fore, hand)
	var wrist: Vector3 = _at[_id.hand_R]
	_stick = Transform3D(stick, wrist - hand.z * palm_at - hand.x * 0.022)
	var mirror := Basis.from_scale(Vector3(profile.hand, 1, 1))
	_racket.transform = Transform3D(mirror * stick * mirror, mirror * _stick.origin)


## Where the middle of the strings is, from the shoulder, in the upper arm's frame.
static func _sweet(bend: float, a: float, b: float, palm_at: float) -> Vector3:
	var fore := Basis(Vector3.RIGHT, bend)
	var hand := fore * Basis(Vector3.RIGHT, WRIST)
	return Vector3(0, 0, -a) - fore.z * b - hand.z * palm_at - (hand * Basis(Vector3.RIGHT, GRIP)).z * Racket.SWEET


func _free_arm(to_bones: Transform3D, chest: Basis, active: float, swing: float, pump: float,
		two_hands: bool, mode: int) -> void:
	# A pose from angles first: pumping in a run, hanging when relaxed, balancing in a swing.
	var idle := Vector3(-0.92 - pump * 0.55, 0.0, 1.35)
	idle = idle.lerp(Vector3(-1.32 - pump * 0.3, 0.14, 0.25), _mood_blend[RELAXED] + _mood_blend[DOWN])
	idle = idle.lerp(Vector3(-0.75, 0.1, 1.75), _mood_blend[CELEBRATE])
	var busy := Vector3(-0.22, 0.55, 0.55)
	if mode == OVERHEAD:
		busy = Vector3(1.30, 0.25, 0.10).lerp(Vector3(-0.70, 0.0, 1.9), clampf(swing + 1.0, 0.0, 1.0) if swing < 0.0 else 1.0)
	elif mode == UNDER:
		busy = Vector3(-0.5, 0.0, 0.3)
	elif swing > 0.0:
		busy = busy.lerp(Vector3(-0.55, 0.35, 1.5), swing)
	var arm := idle.lerp(busy, active)
	var upper := chest * Basis.from_euler(Vector3(arm.x, arm.y, 0))
	var fore := upper * Basis(Vector3.RIGHT, arm.z)
	var hand := fore
	var shoulder := _shoulder("L", chest, -upper.z)

	# Then, if there is something to hold, reach for it.
	var goal := Vector3.INF
	var hold := 0.0
	var pointing := Vector3.ZERO
	if hand_target != Vector3.INF:
		goal = to_bones * hand_target + Vector3(0, -0.045, 0)
		hold = 1.0
		var reach := _length("upperarm1_L", "hand_L") + 0.08
		if goal.distance_to(shoulder) > reach:  # the ball has left the hand: point up at it
			goal = shoulder + (goal - shoulder).normalized() * reach
		pointing = Vector3(0, 0.3, -1)
	elif two_hands and active > 0.02:
		goal = _stick * Vector3(0, 0, -0.105)
		hold = active
		pointing = -_stick.basis.z
	elif mood == PLAY or active > 0.02:
		goal = _stick * Vector3(-0.01, -0.01, -0.235)
		hold = (1.0 - active) * play_hold() * clampf(1.0 - absf(pump) * 2.0, 0.0, 1.0)
		pointing = -_stick.basis.z
	if hold > 0.01:
		var a := _length("upperarm1_L", "forearm1_L")
		var b := _length("forearm1_L", "hand_L")
		var palm := (goal - shoulder).normalized() * 0.07
		var ways := _reach(shoulder, goal - palm, a, b, chest * Vector3(-0.55, -1.0, 0.25))
		var up := -ways[0] + ways[1]
		var u2 := _frame(ways[0], up)
		var f2 := _frame(ways[1], up)
		var h2 := _frame(ways[1].lerp(pointing.normalized(), 0.35), chest.y + chest.x * 0.3)
		if hand_target != Vector3.INF:  # palm up under the ball
			h2 = _frame(ways[1], chest * Vector3(-1, 0.25, 0))
		upper = _blend(upper, u2, hold)
		fore = _blend(fore, f2, hold)
		hand = _blend(hand, h2, hold)
	_set_arm("L", upper, fore, hand)
	_curl("L", clampf(maxf(hold * 0.75, _mood_blend[CELEBRATE]), 0.25, 1.0))


func play_hold() -> float:
	return _mood_blend[PLAY]


# ---------------------------------------------------------------- replays

func snapshot() -> Array:
	var turns := []
	for i in _bones.get_bone_count():
		turns.append(_bones.get_bone_pose_rotation(i))
	return [_bones.get_bone_pose_position(0), _racket.transform, turns]


func show_snapshot(shot: Array) -> void:
	_bones.set_bone_pose_position(0, shot[0])
	_racket.transform = shot[1]
	for i in _bones.get_bone_count():
		_bones.set_bone_pose_rotation(i, shot[2][i])


# ---------------------------------------------------------------- feet

## Feet stay where they are planted until the body has moved on, then step.
func _step_feet(delta: float, velocity: Vector3, active: float, side: float, mode: int, swing: float) -> void:
	var speed := velocity.length()
	var world := global_transform
	var move := world.basis * Vector3(velocity.x, 0, velocity.z)
	var time := clampf(0.33 - speed * 0.023, 0.165, 0.33)
	var wide: float = lerpf(0.13, 0.23, _mood_blend[PLAY]) + active * 0.05
	wide = lerpf(wide, 0.09, clampf(speed / 5.0, 0.0, 1.0))
	var facing := Basis(Vector3.UP, _turn * profile.hand)
	var homes := []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var spot := Vector3(s * wide, 0, 0)
		if active > 0.4 and speed < 4.5:
			if mode == OVERHEAD or mode == UNDER:
				spot = Vector3(-0.10, 0, -0.24) if i == 0 else Vector3(0.12, 0, 0.20)
				if swing > 0.25:  # land on the front foot, inside the court
					spot = Vector3(-0.08, 0, -0.42) if i == 0 else Vector3(0.16, 0, 0.05)
			else:  # step into the ball with the foot opposite the hitting side
				var front := i == (0 if side > 0.0 else 1)
				spot.z = -0.26 if front else 0.16
		spot.x *= profile.hand
		var home := world * (facing * spot)
		home.y = 0.0
		homes.append(home)
	for i in 2:
		var foot: Dictionary = _feet[i]
		var home: Vector3 = homes[i]
		if foot.at == Vector3.INF or foot.at.distance_to(home) > 1.7 or delta <= 0.0:
			foot.at = home
			foot.stepping = false
			foot.t = 1.0
		var way := world.basis * facing * Vector3(0.18 * (1.0 if i == 1 else -1.0) * profile.hand * (1.0 - clampf(speed / 4.0, 0.0, 1.0)), 0, -1)
		if active > 0.4 and mode in [OVERHEAD, UNDER]:
			way = world.basis * Vector3((0.7 if i == 0 else 1.6) * profile.hand, 0, -1)
		foot.way = foot.way.lerp(way.normalized(), 1.0 - exp(-(16.0 if foot.stepping else 3.0) * delta)).normalized() if delta > 0.0 else way.normalized()
		if foot.stepping:
			foot.t = minf(foot.t + delta / time, 1.0)
			foot.to = home + move * ((1.0 - foot.t) * time + time * 0.52)
			var e: float = foot.t * foot.t * (3.0 - 2.0 * foot.t)
			foot.at = foot.from.lerp(foot.to, e)
			foot.at.y = sin(foot.t * PI) * (0.05 + minf(speed, 7.0) * 0.024)
			if foot.t >= 1.0:
				foot.at.y = 0.0
				foot.stepping = false
	# Start the next step with whichever foot is further out of place.
	var need := [0.0, 0.0]
	for i in 2:
		if not _feet[i].stepping:
			need[i] = (_feet[i].at as Vector3).distance_to(homes[i])
	var next := 0 if need[0] > need[1] else 1
	var other: Dictionary = _feet[1 - next]
	var free: bool = not other.stepping or (speed > 3.2 and other.t > 0.62)
	if free and need[next] > 0.10 + speed * 0.018:
		var foot: Dictionary = _feet[next]
		foot.stepping = true
		foot.t = 0.0
		foot.from = foot.at


func _legs(to_bones: Transform3D, jump: float) -> void:
	for i in 2:
		var s: String = "L" if i == 0 else "R"
		var foot: Dictionary = _feet[i]
		var at: Vector3 = to_bones * foot.at
		var way: Vector3 = (to_bones.basis * foot.way)
		way.y = 0
		way = way.normalized()
		var hip_i: int = _id["thigh_" + s]
		var hip: Vector3 = _at[0] + _now[0] * (_rest[hip_i] - _rest[0])
		var a := _length("thigh_" + s, "shin_" + s)
		var b := _length("shin_" + s, "foot_" + s)
		var ankle := at + Vector3(0, _rest[_id["foot_" + s]].y + jump * 0.9, 0)
		# Heel up while the foot swings through, and whenever the leg is at full stretch.
		var pitch := 0.0
		if foot.stepping:
			pitch = sin(clampf(foot.t * 1.25, 0.0, 1.0) * PI) * lerpf(0.25, 1.15, clampf(foot.from.distance_to(foot.to) / 1.4, 0.0, 1.0))
			pitch -= smoothstep(0.75, 1.0, foot.t) * 0.22 * clampf(foot.from.distance_to(foot.to), 0.0, 1.0)
		if jump > 0.05:
			pitch = maxf(pitch, minf(jump * 3.0, 0.7))
		ankle += Vector3(0, sin(maxf(pitch, 0.0)) * 0.12, 0) + way * (1.0 - cos(pitch)) * 0.10
		var far := hip.distance_to(ankle)
		var most := (a + b) * 0.992
		if far > most:
			var pull := (hip - ankle).normalized() * (far - most)
			ankle += pull
			pitch = maxf(pitch, clampf(pull.y * 7.0 + pull.length() * 1.5, 0.0, 1.0))
		var ways := _reach(hip, ankle, a, b, way + Vector3((0.10 if s == "R" else -0.10), 0, 0))
		_place("thigh_" + s, _frame(ways[0], way) * _frames["thigh" + s])
		_place("shin_" + s, _frame(ways[1], way) * _frames["shin" + s])
		var flat := _frame(way, Vector3.UP)
		_place("foot_" + s, flat * Basis(Vector3.RIGHT, -pitch))
		_place("toe_" + s, flat * Basis(Vector3.RIGHT, -minf(pitch, 0.0)))
