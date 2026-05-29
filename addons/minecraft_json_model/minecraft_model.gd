@tool
@icon("minecraft_model_icon.svg")
class_name MinecraftJsonModel extends ArrayMesh

enum ModelFace{UP, DOWN, NORTH, SOUTH, EAST, WEST}

@export_tool_button("Reload") var reload = _load

@export var model: JSON
@export var textures: Dictionary[String, Texture2D]

var texture_size: Vector2i = Vector2i(16,16)
var texture_map: Dictionary[Texture2D, Vector2i]
var atlas_texture_size: Vector2i
var atlas: ImageTexture

#region Json Parsing
func _parse_face(from: Vector3, to: Vector3, dict: Dictionary) -> Dictionary[ModelFace, Array]:
	var ret = {} as Dictionary[ModelFace, Array]
	for faceName in dict.keys():
		var face: ModelFace
		var verts = PackedVector3Array()
		var top_y = to.y
		var bottom_y = from.y
		
		match(faceName):
			"up": 
				face = ModelFace.UP
				verts.append(Vector3(from.x, top_y, from.z))
				verts.append(Vector3(from.x, top_y, to.z))
				verts.append(Vector3(to.x, top_y, to.z))
				verts.append(Vector3(to.x, top_y, from.z))
				verts.reverse()
			"down": 
				face = ModelFace.DOWN
				verts.append(Vector3(from.x, bottom_y, from.z))
				verts.append(Vector3(from.x, bottom_y, to.z))
				verts.append(Vector3(to.x, bottom_y, to.z))
				verts.append(Vector3(to.x, bottom_y, from.z))
			"north": 
				face = ModelFace.NORTH
				verts.append(Vector3(from.x, top_y, from.z))
				verts.append(Vector3(from.x, bottom_y, from.z))
				verts.append(Vector3(to.x, bottom_y, from.z))
				verts.append(Vector3(to.x, top_y, from.z))
			"south": 
				face = ModelFace.SOUTH
				verts.append(Vector3(to.x, top_y, to.z))
				verts.append(Vector3(to.x, bottom_y, to.z))
				verts.append(Vector3(from.x, bottom_y, to.z))
				verts.append(Vector3(from.x, top_y, to.z))
			"east": 
				face = ModelFace.EAST
				verts.append(Vector3(to.x, top_y, from.z))
				verts.append(Vector3(to.x, bottom_y, from.z))
				verts.append(Vector3(to.x, bottom_y, to.z))
				verts.append(Vector3(to.x, top_y, to.z))
			_: 
				face = ModelFace.WEST
				verts.append(Vector3(from.x, top_y, from.z))
				verts.append(Vector3(from.x, bottom_y, from.z))
				verts.append(Vector3(from.x, bottom_y, to.z))
				verts.append(Vector3(from.x, top_y, to.z))
				verts.reverse()
		var faceRot = 0
		var dictRot = dict[faceName].get("rotation")
		if (dictRot != null):
			faceRot = dictRot
		ret[face] = [verts, _parse_uv(dict[faceName]["uv"]), _parse_texture_name(dict[faceName]["texture"]), faceRot]
	return ret

func _parse_uv(arr: Array):
	# minecraft uses ccw winding order for verts while godot uses cw
	# to account for the mirroring this causes on the x axis
	# we swap u1 and u2
	return Vector4(arr[2], arr[1], arr[0], arr[3])

func _parse_texture_name(st: String) -> Texture2D:
	if st.begins_with("#"): 
		return textures[st.substr(1)]
	else: 
		return textures[st]

func _parse_transform(dict: Dictionary) -> Transform3D:
	var tf = Transform3D.IDENTITY
	var origin = Vector3(dict["origin"][0], dict["origin"][1], dict["origin"][2])
	var angle = dict.get("angle")
	tf.origin = -origin
	if angle != null:
		angle = angle as float
		var axis = Vector3(0,0,0)
		match dict["axis"]:
			"x": axis.x = -1.0
			"y": axis.y = 1.0
			_: axis.z = -1.0
		tf = tf.rotated(axis, deg_to_rad(angle))
	else:
		tf = tf.rotated(Vector3(-1.0, 0.0, 0.0), deg_to_rad(dict["x"]))
		tf = tf.rotated(Vector3(0.0, 1.0, 0.0), deg_to_rad(dict["y"]))
		tf = tf.rotated(Vector3(0.0, 0.0, -1.0), deg_to_rad(dict["z"]))
	
	return tf.translated(origin)

#endregion
#region Material Building
func _build_material():
	var mtl = StandardMaterial3D.new()
	mtl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mtl.alpha_scissor_threshold = 0.01
	mtl.albedo_texture = atlas
	mtl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mtl.texture_repeat = true
	surface_set_material(0, mtl)
	
#endregion
#region Mesh Building
func _add_face(tool: SurfaceTool, face_map: Dictionary[ModelFace, Array], tf: Transform3D):
	for face_side in face_map.keys():
		var face_data = face_map[face_side]
		var uv = face_data[1] as Vector4
		var verts = (face_data[0] as PackedVector3Array) * tf
		var texture = face_data[2] as Texture2D
		var face_rot = face_data[3] as int
		var v1 = verts[0]
		var v2 = verts[1]
		var v3 = verts[2]
		var v4 = verts[3]
		match face_rot:
			90:
				v1 = verts[3]
				v2 = verts[0]
				v3 = verts[1]
				v4 = verts[2]
			180:
				v1 = verts[2]
				v2 = verts[3]
				v3 = verts[0]
				v4 = verts[1]
			270:
				v1 = verts[1]
				v2 = verts[2]
				v3 = verts[3]
				v4 = verts[0]
		# minecraft does some odd scaling here so we rescale
		# (my guess in relation to the commonly used 16x16 texture resolution)
		v1 /= 16.0
		v2 /= 16.0
		v3 /= 16.0
		v4 /= 16.0
		var uv_ofs = Vector2(texture_map[texture])  / Vector2(atlas_texture_size)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.x, uv.y) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.x, uv.y) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v1)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.x, uv.w) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.x, uv.w) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v2)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.z, uv.y) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.z, uv.y) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v4)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.x, uv.w) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.x, uv.w) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v2)
		tool.set_smooth_group(-1)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.z, uv.w) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.z, uv.w) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v3)
		tool.set_color(Color.WHITE)
		tool.set_uv(Vector2(uv.z, uv.y) / Vector2(atlas_texture_size) + uv_ofs)
		tool.set_uv2(Vector2(uv.z, uv.y) / Vector2(texture_size))
		tool.set_smooth_group(-1)
		tool.add_vertex(v4)

func _build_mesh(cuboids: Array):
	var tool = SurfaceTool.new()
	clear_surfaces()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cuboid in cuboids:
		var tf = cuboid[0]
		var face_data = cuboid[1]
		_add_face(tool, face_data, tf)
	tool.generate_normals()
	tool.generate_tangents()
	tool.commit(self)
	shadow_mesh = self.duplicate()

#endregion
#region Loading
func _stitch_texture():
	texture_size = Vector2i(16,16)
	var mdl = model
	if mdl == null: return
	var data = mdl.data
	if data is not Dictionary: return
	data = data as Dictionary
	var tex = data.get("textures")
	if (data.has("texture_size")): texture_size = Vector2i(data["texture_size"][0], data["texture_size"][1])
	var grid_size = ceil(sqrt(tex.size())) as int
	var i = 0
	for key in textures.values():
		var x = i % grid_size
		@warning_ignore("integer_division")
		var y = i / grid_size
		texture_map[key] = Vector2i(x, y) * texture_size

		i += 1
	atlas_texture_size = grid_size * texture_size
	var image = Image.create(
		atlas_texture_size.x,
		atlas_texture_size.y,
		false, Image.FORMAT_RGBA8
	)
	for texture: Texture2D in textures.values():
		image.blit_rect(texture.get_image(), Rect2i(
			Vector2i.ZERO,
			texture_size
		), texture_map[texture])
	atlas = ImageTexture.create_from_image(image)

func _load():
	for tex in textures.values():
		if tex is PlaceholderTexture2D:
			printerr("Textures must be set")
			return
	texture_map.clear()
	var mdl = model
	if mdl == null: return
	var data = mdl.data
	data = data as Dictionary
	var tex = data.get("textures")
	tex.erase("particle")
	if (data.has("texture_size")): texture_size = Vector2i(data["texture_size"][0], data["texture_size"][1])
	var grid_size = ceil(sqrt(tex.size())) as int
	atlas_texture_size = grid_size * texture_size
	if tex != null:
		var i = 0
		for key in tex:
			var x = i % grid_size
			@warning_ignore("integer_division")
			var y = i / grid_size
			var placeholder = PlaceholderTexture2D.new()
			placeholder.size = texture_size
			if !textures.has(key): 
				texture_map[placeholder] = Vector2i(x, y) * texture_size
				textures[key] = placeholder
			else:
				texture_map[textures[key]] = Vector2i(x, y) * texture_size
			i += 1
	var elements = data["elements"]
	var cuboids = []
	for element in elements:
		var from = Vector3(element["from"][0], element["from"][1], element["from"][2])
		var to = Vector3(element["to"][0], element["to"][1], element["to"][2])
		var tf = Transform3D.IDENTITY
		if element.has("rotation"):
			tf = _parse_transform(element["rotation"] as Dictionary[String, Variant])
		cuboids.append([tf, _parse_face(from, to, element["faces"])])
	_build_mesh(cuboids)
	_stitch_texture()
	_build_material()
#endregion
