extends RefCounted
## The people around the court, from assets/people.bin (see tools/build_people.py).

static var _meshes := {}


static func mesh(kind: String) -> ArrayMesh:
	if _meshes.is_empty():
		_load()
	return _meshes[kind]


static func _vectors(file: FileAccess, count: int) -> PackedVector3Array:
	return file.get_buffer(count * 12).to_vector3_array()


static func _load() -> void:
	var file := FileAccess.open("res://assets/people.bin", FileAccess.READ)
	for k in file.get_32():
		var title := file.get_buffer(16).get_string_from_ascii()
		var count := file.get_32()
		var corners := file.get_32()
		var layers := file.get_32()
		var points := _vectors(file, count)
		var low := INF
		for p in points:
			low = minf(low, p.y)
		for i in count:
			points[i].y -= low
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = _vectors(file, count)
		var flags := 0
		if layers == 3:
			arrays[Mesh.ARRAY_CUSTOM0] = file.get_buffer(count * 12).to_float32_array()
			arrays[Mesh.ARRAY_CUSTOM1] = file.get_buffer(count * 12).to_float32_array()
			flags = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
		var parts := file.get_buffer(count * 4).to_int32_array()
		var uv := PackedVector2Array()
		for p in parts:
			uv.append(Vector2(p, 0))
		arrays[Mesh.ARRAY_TEX_UV] = uv
		var index := file.get_buffer(corners * 4).to_int32_array()
		for i in range(0, corners, 3):  # this engine wants the other winding
			var swap := index[i + 1]
			index[i + 1] = index[i + 2]
			index[i + 2] = swap
		arrays[Mesh.ARRAY_INDEX] = index
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		_meshes[title] = made


## One multimesh for people of the same kind. Each entry: [transform, shirt colour].
static func group(kind: String, who: Array, look: Material, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh(kind)
	many.instance_count = who.size()
	for i in who.size():
		many.set_instance_transform(i, who[i][0])
		many.set_instance_color(i, who[i][1])
		many.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
