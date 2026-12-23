extends Node3D
## Builds the court, net, walls, stands, sky and lights.

const Court := preload("res://scripts/court.gd")


static func material(color: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material(color)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	return node


func _ready() -> void:
	_sky()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(26, 46)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/court.gdshader")
	plane.material = paint
	ground.mesh = plane
	add_child(ground)
	_net()
	_stands()


func _sky() -> void:
	var sky_look := ProceduralSkyMaterial.new()
	sky_look.sky_top_color = Color(0.20, 0.44, 0.78)
	sky_look.sky_horizon_color = Color(0.72, 0.82, 0.90)
	sky_look.ground_horizon_color = Color(0.72, 0.82, 0.90)
	sky_look.ground_bottom_color = Color(0.30, 0.34, 0.36)
	var sky := Sky.new()
	sky.sky_material = sky_look
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, 38, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.25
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
	var wall := Color(0.07, 0.20, 0.30)
	var concrete := Color(0.52, 0.55, 0.58)
	var seats := Color(0.16, 0.33, 0.50)
	_box(Vector3(26, 1.2, 0.2), Vector3(0, 0.6, -21), wall)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.2, 1.2, 46), Vector3(side * 12.0, 0.6, 0), wall)
	for row in 9:
		var rise := 1.2 + row * 0.55
		var back := row * 0.95
		_box(Vector3(44, rise, 0.95), Vector3(0, rise / 2, -21.6 - back), concrete)
		_box(Vector3(42, 0.35, 0.4), Vector3(0, rise + 0.17, -21.7 - back), seats)
		for side in [-1.0, 1.0]:
			_box(Vector3(0.95, rise, 46), Vector3(side * (12.6 + back), rise / 2, 0), concrete)
			_box(Vector3(0.4, 0.35, 44), Vector3(side * (12.7 + back), rise + 0.17, 0), seats)
