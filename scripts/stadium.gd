extends Node3D
## Builds a court with its net, walls, stands, crowd, sky and lights.

const Court := preload("res://scripts/court.gd")
const Physics := preload("res://scripts/ball_physics.gd")

var spec: Dictionary
var _crowd_look: ShaderMaterial
var _excitement := 0.0
var _marks: Array[MeshInstance3D] = []
var _next_mark := 0


static func material(color: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _init(court: Dictionary) -> void:
	spec = court
	Physics.restitution = court.restitution
	Physics.friction = court.friction


func _box(size: Vector3, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var look := material(color)
	if glow > 0.0:
		look.emission_enabled = true
		look.emission = color
		look.emission_energy_multiplier = glow
	mesh.material = look
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	return node


func _ready() -> void:
	_sky()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(26, 50)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/court.gdshader")
	paint.set_shader_parameter("inner", spec.inner)
	paint.set_shader_parameter("outer", spec.outer)
	paint.set_shader_parameter("kind", spec.kind)
	plane.material = paint
	ground.mesh = plane
	add_child(ground)
	_net()
	_stands()
	_furniture()
	_make_marks()


func _process(delta: float) -> void:
	_excitement = move_toward(_excitement, 0.0, delta * 0.45)
	_crowd_look.set_shader_parameter("excitement", minf(_excitement, 1.0))


## Makes the crowd bounce and clap for a moment.
func cheer(amount: float) -> void:
	_excitement = maxf(_excitement, amount)


func _sky() -> void:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sun := DirectionalLight3D.new()
	if spec.light == "day":
		var sky_look := ProceduralSkyMaterial.new()
		sky_look.sky_top_color = Color(0.20, 0.44, 0.78)
		sky_look.sky_horizon_color = Color(0.72, 0.82, 0.90)
		sky_look.ground_horizon_color = Color(0.72, 0.82, 0.90)
		sky_look.ground_bottom_color = Color(0.30, 0.34, 0.36)
		var sky := Sky.new()
		sky.sky_material = sky_look
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = 0.75
		sun.rotation_degrees = Vector3(-56, 38, 0)
		sun.light_color = Color(1.0, 0.95, 0.86)
		sun.light_energy = 1.25
	else:
		var night: bool = spec.light == "night"
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.025, 0.07) if night else Color(0.02, 0.02, 0.03)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.70, 0.78, 1.0) if night else Color(0.95, 0.93, 0.90)
		env.ambient_light_energy = 0.42
		sun.rotation_degrees = Vector3(-74, 24, 0)
		sun.light_color = Color(0.94, 0.97, 1.0)
		sun.light_energy = 1.45
		for x in [-1.0, 1.0]:
			if night:
				_box(Vector3(0.35, 13, 0.35), Vector3(x * 17, 7.5, -27), Color(0.25, 0.27, 0.30))
				_box(Vector3(4.2, 1.6, 0.3), Vector3(x * 17, 14, -26.8), Color(1.0, 0.98, 0.92), 2.5)
			else:
				_box(Vector3(0.5, 0.15, 34), Vector3(x * 7, 13.5, -14), Color(1.0, 0.98, 0.94), 2.0)
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 55.0
	add_child(sun)


func _strip(low: Callable, high: Callable, look: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 16
	for i in count:
		var a := lerpf(-Court.POST_X, Court.POST_X, float(i) / count)
		var b := lerpf(-Court.POST_X, Court.POST_X, float(i + 1) / count)
		var corners := [Vector2(a, low.call(a)), Vector2(b, low.call(b)),
				Vector2(b, high.call(b)), Vector2(a, high.call(a))]
		for k in [0, 1, 2, 0, 2, 3]:
			var c: Vector2 = corners[k]
			tool.set_normal(Vector3(0, 0, 1))
			tool.set_uv(c)
			tool.add_vertex(Vector3(c.x, c.y, 0))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = look
	add_child(node)


func _net() -> void:
	var cords := ShaderMaterial.new()
	cords.shader = preload("res://shaders/net.gdshader")
	var tape := material(Color(0.95, 0.95, 0.95))
	tape.cull_mode = BaseMaterial3D.CULL_DISABLED
	_strip(func(_x: float) -> float: return 0.02,
			func(x: float) -> float: return Court.net_height(x) - 0.06, cords)
	_strip(func(x: float) -> float: return Court.net_height(x) - 0.065,
			func(x: float) -> float: return Court.net_height(x), tape)
	_box(Vector3(0.05, 0.86, 0.012), Vector3(0, 0.44, 0), Color(0.95, 0.95, 0.95))
	for side in [-1.0, 1.0]:
		_box(Vector3(0.09, 1.12, 0.09), Vector3(side * Court.POST_X, 0.56, 0), Color(0.10, 0.22, 0.20))


func _stands() -> void:
	var concrete := Color(0.52, 0.55, 0.58)
	if spec.light != "day":
		concrete = concrete.darkened(0.55)
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_box(Vector3(26, 1.2, 0.2), Vector3(0, 0.6, -21), spec.wall)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.2, 1.2, 50), Vector3(side * 12.0, 0.6, 2), spec.wall)
	for row in 10:
		var rise := 1.2 + row * 0.55
		var back := row * 0.95
		_box(Vector3(46, rise, 0.95), Vector3(0, rise / 2, -21.6 - back), concrete)
		_box(Vector3(44, 0.35, 0.4), Vector3(0, rise + 0.17, -21.75 - back), spec.seats)
		for i in 72:
			if rng.randf() < 0.86:
				spots.append(Transform3D(Basis.IDENTITY, Vector3(-21.3 + i * 0.6 + rng.randf_range(-0.08, 0.08),
						rise + 0.35, -21.7 - back)))
		for side in [-1.0, 1.0]:
			_box(Vector3(0.95, rise, 46), Vector3(side * (12.6 + back), rise / 2, 0), concrete)
			_box(Vector3(0.4, 0.35, 44), Vector3(side * (12.75 + back), rise + 0.17, 0), spec.seats)
			for i in 60:
				if rng.randf() < 0.86:
					spots.append(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(side * (12.7 + back),
							rise + 0.35, -20.5 + i * 0.6 + rng.randf_range(-0.08, 0.08))))
	_crowd(spots, rng)


func _crowd(spots: Array[Transform3D], rng: RandomNumberGenerator) -> void:
	_crowd_look = ShaderMaterial.new()
	_crowd_look.shader = preload("res://shaders/crowd.gdshader")
	var body := CapsuleMesh.new()
	body.radius = 0.20
	body.height = 0.72
	body.radial_segments = 7
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.12
	head.height = 0.26
	head.radial_segments = 7
	head.rings = 4
	var dim := 0.80 if spec.light == "day" else 0.45
	var shirts := [Color(0.9, 0.9, 0.88), Color(0.85, 0.82, 0.72), Color(0.25, 0.36, 0.58), Color(0.70, 0.24, 0.22),
			Color(0.20, 0.22, 0.26), Color(0.52, 0.66, 0.78), Color(0.86, 0.70, 0.34), Color(0.36, 0.50, 0.38)]
	var skins := [Color(0.88, 0.70, 0.58), Color(0.74, 0.54, 0.40), Color(0.48, 0.32, 0.22), Color(0.16, 0.10, 0.07)]
	for part in 2:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = body if part == 0 else head
		many.instance_count = spots.size()
		for i in spots.size():
			var t := spots[i]
			t.origin.y += 0.22 if part == 0 else 0.68
			many.set_instance_transform(i, t)
			var pool: Array = shirts if part == 0 else skins
			many.set_instance_color(i, pool[rng.randi() % pool.size()].darkened(rng.randf() * 0.25) * dim)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = _crowd_look
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _furniture() -> void:
	# Umpire's chair and the players' benches, beside the net.
	var frame := Color(0.16, 0.30, 0.26) if spec.kind != 0 else Color(0.18, 0.22, 0.30)
	for x in [-0.32, 0.32]:
		for z in [-0.35, 0.35]:
			_box(Vector3(0.06, 1.7, 0.06), Vector3(-7.9 + x, 0.85, z), frame)
	_box(Vector3(0.75, 0.08, 0.8), Vector3(-7.9, 1.7, 0), frame)
	_box(Vector3(0.08, 0.7, 0.8), Vector3(-8.25, 2.05, 0), frame)
	_box(Vector3(0.32, 0.62, 0.42), Vector3(-7.95, 2.1, 0), Color(0.12, 0.16, 0.28))
	_box(Vector3(0.45, 0.16, 0.36), Vector3(-7.75, 1.82, 0), Color(0.80, 0.78, 0.70))
	var head := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.125
	ball.height = 0.27
	ball.material = material(Color(0.80, 0.60, 0.47))
	head.mesh = ball
	head.position = Vector3(-7.93, 2.57, 0)
	add_child(head)
	for z in [-3.2, 3.2]:
		_box(Vector3(0.5, 0.08, 1.7), Vector3(-9.6, 0.46, z), Color(0.85, 0.85, 0.82))
		_box(Vector3(0.4, 0.42, 1.5), Vector3(-9.6, 0.21, z), frame)
		_box(Vector3(0.36, 0.34, 0.8), Vector3(-9.0, 0.17, z + 0.6), Color(0.74, 0.22, 0.20))


func _make_marks() -> void:
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.32, 0.12, 0.06, 0.55) if spec.kind == 1 else Color(0, 0, 0, 0.10)
	look.roughness = 1.0
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.045
	mesh.bottom_radius = 0.045
	mesh.height = 0.002
	mesh.radial_segments = 12
	mesh.material = look
	for i in 40:
		var mark := MeshInstance3D.new()
		mark.mesh = mesh
		mark.visible = false
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mark)
		_marks.append(mark)


## Leaves a ball mark, stretched along the direction of travel.
func mark(at: Vector3, vel: Vector3) -> void:
	var m := _marks[_next_mark]
	_next_mark = (_next_mark + 1) % _marks.size()
	m.position = Vector3(at.x, 0.006, at.z)
	m.rotation.y = atan2(vel.x, vel.z)
	m.scale = Vector3(1, 1, 1.0 + minf(Vector2(vel.x, vel.z).length() * 0.06, 1.8))
	m.visible = true
