extends Node3D
## A tennis racket. The origin is where the hand grips; it points along -z and
## the strings face along x.

const SWEET := 0.50         # distance from the grip to the middle of the strings


## A round tube through points, with a radius for each.
static func tube(points: PackedVector3Array, radii: PackedFloat32Array, closed := false, sides := 10) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var count := points.size()
	for i in count:
		var ahead := points[(i + 1) % count] if closed or i < count - 1 else points[i]
		var behind := points[(i - 1 + count) % count] if closed or i > 0 else points[i]
		var way := (ahead - behind).normalized()
		var out := Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP
		var up := way.cross(out).normalized()
		for s in sides:
			var a := TAU * s / sides
			tool.add_vertex(points[i] + (out * cos(a) + up * sin(a)) * radii[i])
	for i in (count if closed else count - 1):
		for s in sides:
			var a := i * sides + s
			var b := i * sides + (s + 1) % sides
			var c := ((i + 1) % count) * sides + s
			var d := ((i + 1) % count) * sides + (s + 1) % sides
			for v in [a, c, b, b, c, d]:
				tool.add_index(v)
	tool.generate_normals()
	return tool.commit()


func _init(color: Color) -> void:
	var frame := StandardMaterial3D.new()
	frame.albedo_color = Color(0.07, 0.07, 0.08)
	frame.roughness = 0.35
	frame.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint: StandardMaterial3D = frame.duplicate()
	paint.albedo_color = color
	var grip: StandardMaterial3D = frame.duplicate()
	grip.albedo_color = Color(0.92, 0.92, 0.90)
	grip.roughness = 0.95
	_add(tube([Vector3(0, 0, 0.095), Vector3(0, 0, 0.09), Vector3(0, 0, 0.075), Vector3(0, 0, -0.10)],
			[0.010, 0.0195, 0.0165, 0.0155]), grip)
	_add(tube([Vector3(0, 0, -0.10), Vector3(0, 0, -0.17)], [0.0135, 0.013]), frame)
	for side in [-1.0, 1.0]:
		_add(tube([Vector3(0, side * 0.004, -0.165), Vector3(0, side * 0.032, -0.25), Vector3(0, side * 0.074, -0.335)],
				[0.0095, 0.0085, 0.0085]), paint)
	var hoop := PackedVector3Array()
	var width := PackedFloat32Array()
	for i in 40:
		var a := TAU * i / 40.0
		hoop.append(Vector3(0, sin(a) * 0.128, -SWEET + cos(a) * 0.172))
		width.append(0.0098)
	_add(tube(hoop, width, true), paint if color.get_luminance() < 0.15 else frame)
	var disc := SurfaceTool.new()
	disc.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		for k in [Vector2.ZERO, Vector2.from_angle(TAU * i / 40.0), Vector2.from_angle(TAU * (i + 1) / 40.0)]:
			disc.set_normal(Vector3.RIGHT)
			disc.set_uv(k * 0.5 + Vector2(0.5, 0.5))
			disc.add_vertex(Vector3(0, k.y * 0.124, -SWEET + k.x * 0.168))
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/strings.gdshader")
	_add(disc.commit(), look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add(mesh: Mesh, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	add_child(node)
	return node
