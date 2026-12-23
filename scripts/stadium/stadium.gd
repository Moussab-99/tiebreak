extends Node3D
## Builds a court with its net, walls, stands, crowd, sky and lights.

const Court := preload("res://scripts/rules/court.gd")
const Physics := preload("res://scripts/rules/ball_physics.gd")
const People := preload("res://scripts/stadium/people.gd")
const HEAVY := preload("res://assets/font/SairaSemiCondensed-ExtraBold.ttf")

## Invented messages for the boards around the court.
const BOARDS := ["DROP SHOT OPEN", "GAME  SET  MATCH", "PLAY YOUR SHOT", "CENTRE COURT", "DROP SHOT OPEN", "HOLD YOUR SERVE"]

var spec: Dictionary
var _crowd_look: ShaderMaterial
var _excitement := 0.0
var _marks: Array[MeshInstance3D] = []
var _next_mark := 0
var near_side: Node3D        # the end behind the camera, shown only when the camera looks at it
var environment: Environment
var _crowds: Array[MultiMeshInstance3D] = []
var _score_lines: Array[Label3D] = []
var _dust: CPUParticles3D
var _into: Node3D            # where _box and friends put things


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
	_into.add_child(node)
	return node


func _ready() -> void:
	_into = self
	near_side = Node3D.new()
	add_child(near_side)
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
	_staff()
	_lettering()
	_scoreboard()
	_make_dust()
	_make_marks()


func _process(delta: float) -> void:
	_excitement = move_toward(_excitement, 0.0, delta * 0.45)
	_crowd_look.set_shader_parameter("excitement", minf(_excitement, 1.0))


## Makes the crowd bounce and clap for a moment.
func cheer(amount: float) -> void:
	_excitement = maxf(_excitement, amount)


## Fewer spectators on slower computers.
func fill_seats(share: float) -> void:
	for c in _crowds:
		c.multimesh.visible_instance_count = int(c.multimesh.instance_count * share)


func _sky() -> void:
	var env := Environment.new()
	environment = env
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var sun := DirectionalLight3D.new()
	if spec.light in ["day", "sunset"]:
		var picture := PanoramaSkyMaterial.new()
		picture.panorama = load("res://assets/sky/%s.hdr" % spec.light)
		picture.energy_multiplier = 0.85
		var sky := Sky.new()
		sky.sky_material = picture
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	if spec.light == "day":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.72, 0.82, 0.98)
		env.ambient_light_energy = 0.72
		sun.rotation_degrees = Vector3(-56, 38, 0)
		sun.light_color = Color(1.0, 0.95, 0.86)
		sun.light_energy = 1.25
	elif spec.light == "sunset":
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.72, 0.68, 0.88)
		env.ambient_light_energy = 0.62
		sun.rotation_degrees = Vector3(-27, 62, 0)
		sun.light_color = Color(1.0, 0.70, 0.42)
		sun.light_energy = 1.7
	else:
		var night: bool = spec.light == "night"
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.025, 0.07) if night else Color(0.02, 0.02, 0.03)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.70, 0.78, 1.0) if night else Color(0.95, 0.93, 0.90)
		env.ambient_light_energy = 0.42
		env.glow_enabled = true
		env.glow_intensity = 0.55
		env.glow_bloom = 0.04
		sun.rotation_degrees = Vector3(-74, 24, 0)
		sun.light_color = Color(0.94, 0.97, 1.0)
		sun.light_energy = 1.45
		for x in [-1.0, 1.0]:
			if night:
				for z in [-27.0, 27.0]:
					_into = self if z < 0.0 else near_side
					_box(Vector3(0.35, 13, 0.35), Vector3(x * 17, 7.5, z), Color(0.25, 0.27, 0.30))
					for lamp in 6:
						_box(Vector3(1.1, 0.62, 0.25), Vector3(x * 17 + (lamp % 3 - 1) * 1.3, 13.6 + (lamp / 3) * 0.8, z * 0.992),
								Color(1.0, 0.98, 0.92), 3.0)
				_into = self
			else:
				_box(Vector3(0.5, 0.15, 50), Vector3(x * 7, 13.5, 0), Color(1.0, 0.98, 0.94), 2.0)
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


## Stands on all four sides, in blocks with stairs between them.
func _stands() -> void:
	var dark: bool = spec.light in ["night", "indoor"]
	var concrete := Color(0.52, 0.55, 0.58)
	if dark:
		concrete = concrete.darkened(0.55)
	_crowd_look = ShaderMaterial.new()
	_crowd_look.shader = preload("res://shaders/people.gdshader")
	_crowd_look.set_shader_parameter("dim", {"day": 0.92, "sunset": 0.85}.get(spec.light, 0.55))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for end in [-1.0, 1.0]:
		_into = self if end < 0.0 else near_side
		_box(Vector3(26, 1.2, 0.2), Vector3(0, 0.6, 21 * end), spec.wall)
		_stand(Vector3(0, 0, 21.0 * end), PI if end < 0.0 else 0.0, 46.0, [-1, 0, 1], concrete, rng)
	_into = self
	for side in [-1.0, 1.0]:
		_box(Vector3(0.2, 1.2, 50), Vector3(side * 12.0, 0.6, 2), spec.wall)
		_stand(Vector3(12.0 * side, 0, 0), side * PI / 2, 46.0, [-1, 0, 1], concrete, rng)


## One side. Its people face -z before turning.
func _stand(at: Vector3, turned: float, length: float, blocks: Array, concrete: Color, rng: RandomNumberGenerator) -> void:
	var place := Transform3D(Basis(Vector3.UP, turned), at)
	var holder := Node3D.new()
	holder.transform = place
	_into.add_child(holder)
	var outer := _into
	_into = holder
	var shirts := [Color(0.80, 0.80, 0.78), Color(0.74, 0.70, 0.58), Color(0.10, 0.18, 0.40), Color(0.55, 0.07, 0.07),
			Color(0.05, 0.06, 0.09), Color(0.28, 0.46, 0.64), Color(0.78, 0.50, 0.10), Color(0.12, 0.28, 0.16),
			Color(0.62, 0.32, 0.42), Color(0.85, 0.85, 0.88)]
	var seats: Array[Transform3D] = []
	var stairs: Array[Transform3D] = []
	var width := length / blocks.size()
	for block: int in blocks:
		var men := []
		var women := []
		for row in 10:
			var rise := 1.2 + row * 0.55
			var back := 0.55 + row * 0.95
			var count := int((width - 1.7) / 0.62)
			for i in count:
				var x := block * width + (i - (count - 1) / 2.0) * 0.62
				seats.append(Transform3D(Basis.IDENTITY, Vector3(x, rise + 0.22, back + 0.18)))
				if rng.randf() < 0.90:
					var spot := Transform3D(Basis(Vector3.UP, rng.randf_range(-0.22, 0.22)).scaled(Vector3.ONE * rng.randf_range(0.94, 1.05)),
							Vector3(x + rng.randf_range(-0.04, 0.04), rise, back + 0.16))
					var shirt: Color = shirts[rng.randi() % shirts.size()].darkened(rng.randf() * 0.25)
					(men if rng.randf() < 0.55 else women).append([spot, shirt])
			if block != blocks[-1]:
				for half in 2:
					stairs.append(Transform3D(Basis.IDENTITY, Vector3((block + 0.5) * width, rise + 0.09 + half * 0.18, back - 0.25 + half * 0.35)))
		men.shuffle()
		women.shuffle()
		for pair in [["man", men], ["woman", women]]:
			var node := People.group(pair[0], pair[1], _crowd_look, rng)
			holder.add_child(node)
			_crowds.append(node)
	for row in 10:
		var rise := 1.2 + row * 0.55
		_box(Vector3(length, rise, 0.95), Vector3(0, rise / 2, 0.6 + row * 0.95), concrete)
	var chair := BoxMesh.new()
	chair.size = Vector3(0.50, 0.44, 0.40)
	_many(chair, seats, spec.seats)
	var step := BoxMesh.new()
	step.size = Vector3(1.2, 0.18, 0.4)
	_many(step, stairs, concrete.lightened(0.22))
	_box(Vector3(length, 1.0, 0.12), Vector3(0, 1.2 + 9 * 0.55 + 1.0, 10.1), concrete.darkened(0.3))
	_boards(length)
	_into = outer


func _many(mesh: Mesh, spots: Array[Transform3D], color: Color) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for i in spots.size():
		many.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_into.add_child(node)


## Message boards along the wall in front of a stand.
func _boards(length: float) -> void:
	var lit: bool = spec.light in ["night", "indoor"]
	var count := int(length / 5.6)
	for i in count:
		var x := (i - (count - 1) / 2.0) * 5.6
		if absf(x) > 21.5:
			continue
		var back: Color = [spec.wall.lightened(0.10), spec.outer.darkened(0.45), spec.wall.darkened(0.25)][i % 3]
		_box(Vector3(5.5, 0.86, 0.06), Vector3(x, 0.60, -0.14), back, 0.5 if lit else 0.0)
		var text := _words(BOARDS[i % BOARDS.size()], 0.50, Color(1.0, 0.98, 0.92) if i % 3 else Color(0.90, 0.96, 0.35))
		text.position = Vector3(x, 0.60, -0.18)
		text.rotation.y = PI
		text.visibility_range_end = 60.0
		_into.add_child(text)
		if lit:
			text.modulate *= Color(1.25, 1.25, 1.25)


func _words(text: String, height: float, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = HEAVY
	l.font_size = 72
	l.pixel_size = height / 72.0 * 1.35
	l.outline_size = 0
	l.modulate = color
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return l


## The tournament's name painted on the ground behind both baselines.
func _lettering() -> void:
	for end in [-1.0, 1.0]:
		var text := _words("DROP SHOT OPEN", 1.35, Color(1, 1, 1, 0.42 if spec.kind != 2 else 0.25))
		text.position = Vector3(0, 0.008, 16.4 * end)
		text.rotation.x = -PI / 2  # both read from your side
		text.shaded = true
		add_child(text)


# ---------------------------------------------------------------- people at work

func _staff() -> void:
	var look: ShaderMaterial = _crowd_look.duplicate()
	look.set_shader_parameter("dim", 1.0 if spec.light in ["day", "sunset"] else 0.75)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var navy := Color(0.03, 0.06, 0.16)
	var bright: Color = {0: Color(0.85, 0.42, 0.05), 1: Color(0.05, 0.22, 0.42), 2: Color(0.30, 0.08, 0.36)}[spec.kind]
	var ways := func(x: float, z: float, facing: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, facing), Vector3(x, 0, z))
	var far := [[ways.call(-4.1, -20.2, PI), navy], [ways.call(4.1, -20.2, PI), navy], [ways.call(11.2, -11.9, PI / 2), navy], [ways.call(-11.2, -6.4, -PI / 2), navy]]
	var close := [[ways.call(-4.1, 20.2, 0.0), navy], [ways.call(4.1, 20.2, 0.0), navy]]
	add_child(People.group("judge", far, look, rng))
	near_side.add_child(People.group("judge", close, look, rng))
	add_child(People.group("kid", [[ways.call(7.3, -0.7, PI / 2), bright], [ways.call(-10.2, -20.1, PI), bright], [ways.call(10.2, -20.1, PI), bright]], look, rng))
	near_side.add_child(People.group("kid", [[ways.call(-10.2, 20.1, 0.0), bright], [ways.call(10.2, 20.1, 0.0), bright]], look, rng))
	var chair := Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-8.0, 1.24, 0))
	add_child(People.group("umpire", [[chair, navy]], look, rng))


## A real scoreboard above the far stand. match.gd keeps it up to date.
func _scoreboard() -> void:
	for end in [-1.0, 1.0]:
		_into = self if end < 0.0 else near_side
		_box(Vector3(8.6, 2.7, 0.3), Vector3(0, 9.0, 31.6 * end), Color(0.03, 0.05, 0.09))
		for x in [-3.0, 3.0]:
			_box(Vector3(0.25, 2.6, 0.25), Vector3(x, 6.9, 31.8 * end), Color(0.2, 0.22, 0.25))
		for line in 3:
			var text := _words(["DROP SHOT OPEN", "", ""][line], [0.50, 0.62, 0.62][line], [Color(0.86, 0.95, 0.30), Color.WHITE, Color.WHITE][line])
			text.position = Vector3(0, 9.88 - line * 0.86, 31.42 * end)
			text.rotation.y = 0.0 if end < 0.0 else PI
			_into.add_child(text)
			_score_lines.append(text)
	_into = self


func show_score(rows: Array) -> void:
	for i in _score_lines.size():
		if i % 3 == 0:
			continue
		var row: Dictionary = rows[i % 3 - 1]
		var sets := ""
		for done in row.sets:
			sets += "%d  " % done
		_score_lines[i].text = "%s %s   %s%d   %s" % ["•" if row.serving else " ", row.name, sets, row.games, row.points]


# ---------------------------------------------------------------- dust

func _make_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.one_shot = true
	_dust.explosiveness = 0.95
	_dust.amount = 14
	_dust.lifetime = 0.55
	_dust.direction = Vector3.UP
	_dust.spread = 55.0
	_dust.initial_velocity_min = 0.4
	_dust.initial_velocity_max = 1.5
	_dust.gravity = Vector3(0, -2.2, 0)
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	_dust.color_ramp = fade
	var puff := SphereMesh.new()
	puff.radius = 0.035
	puff.height = 0.07
	puff.radial_segments = 6
	puff.rings = 3
	var look := StandardMaterial3D.new()
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = {0: Color(0.8, 0.85, 0.9, 0.35), 1: Color(0.80, 0.45, 0.28), 2: Color(0.75, 0.74, 0.55, 0.7)}[spec.kind]
	puff.material = look
	_dust.mesh = puff
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)


func _furniture() -> void:
	# Umpire's chair and the players' benches, beside the net.
	var frame := Color(0.16, 0.30, 0.26) if spec.kind != 0 else Color(0.18, 0.22, 0.30)
	for x in [-0.32, 0.32]:
		for z in [-0.35, 0.35]:
			_box(Vector3(0.06, 1.7, 0.06), Vector3(-7.9 + x, 0.85, z), frame)
	_box(Vector3(0.75, 0.08, 0.8), Vector3(-7.9, 1.7, 0), frame)
	_box(Vector3(0.08, 0.7, 0.8), Vector3(-8.25, 2.05, 0), frame)
	for z in [-3.2, 3.2]:
		_box(Vector3(0.5, 0.08, 1.7), Vector3(-9.6, 0.46, z), Color(0.85, 0.85, 0.82))
		_box(Vector3(0.4, 0.42, 1.5), Vector3(-9.6, 0.21, z), frame)
		_box(Vector3(0.36, 0.34, 0.8), Vector3(-9.0, 0.17, z + 0.6), Color(0.74, 0.22, 0.20))
		if spec.light != "indoor":  # a parasol over each bench
			_box(Vector3(0.05, 2.5, 0.05), Vector3(-10.1, 1.25, z), Color(0.85, 0.85, 0.85))
			var shade := CylinderMesh.new()
			shade.top_radius = 0.03
			shade.bottom_radius = 1.25
			shade.height = 0.42
			shade.radial_segments = 8
			shade.material = material(spec.seats.lightened(0.15))
			var node := MeshInstance3D.new()
			node.mesh = shade
			node.position = Vector3(-10.1, 2.55, z)
			add_child(node)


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
	_dust.position = Vector3(at.x, 0.02, at.z)
	_dust.restart()
