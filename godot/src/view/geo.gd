class_name Geo
## Small mesh and material helpers. One world unit is one 32-pixel tile.

static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _boxes: Dictionary[String, ArrayMesh] = {}
static var _flat_normal: ImageTexture
static var _glow: GradientTexture2D


static func tile_texture(id: String) -> Texture2D:
	return load("res://assets/tiles/%s.png" % id)


## A shared material for a texture in assets/tiles. `extra` sets shader parameters.
static func surface(id: String, tint: Color = Color.WHITE, extra: Dictionary = {}) -> ShaderMaterial:
	var key := "%s%s%s" % [id, tint, extra]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/tile.gdshader")
	m.set_shader_parameter("albedo_map", tile_texture(id))
	var bumps := "res://assets/tiles/%s_n.png" % id
	m.set_shader_parameter("normal_map", load(bumps) if ResourceLoader.exists(bumps) else flat_normal())
	m.set_shader_parameter("tint", tint)
	for k: String in extra:
		m.set_shader_parameter(k, extra[k])
	_materials[key] = m
	return m


static func flat_normal() -> ImageTexture:
	if _flat_normal == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color(0.5, 0.5, 1.0))
		_flat_normal = ImageTexture.create_from_image(img)
	return _flat_normal


## A soft round dot for flames, sparks and glows.
static func glow_texture() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 64
		_glow.height = 64
	return _glow


## A box standing on y = 0. Surface 0 is the sides, surface 1 the top.
## With `fit` each face shows the whole texture; otherwise textures repeat per unit.
static func box(size: Vector3, fit: bool = false) -> ArrayMesh:
	var key := "%s%s" % [size, fit]
	if _boxes.has(key):
		return _boxes[key]
	var h := size / 2.0
	var mesh := ArrayMesh.new()
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2.0)
		var wide := size.x if i % 2 == 0 else size.z
		var deep := h.z if i % 2 == 0 else h.x
		var uv := Vector2.ONE if fit else Vector2(wide, size.y)
		_quad(sides, [
			turn * Vector3(-wide / 2, size.y, deep), turn * Vector3(wide / 2, size.y, deep),
			turn * Vector3(wide / 2, 0, deep), turn * Vector3(-wide / 2, 0, deep)], turn * Vector3.BACK, uv)
	sides.generate_tangents()
	sides.commit(mesh)
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(top, [
		Vector3(-h.x, size.y, -h.z), Vector3(h.x, size.y, -h.z),
		Vector3(h.x, size.y, h.z), Vector3(-h.x, size.y, h.z)], Vector3.UP, Vector2.ONE if fit else Vector2(size.x, size.z))
	top.generate_tangents()
	top.commit(mesh)
	_boxes[key] = mesh
	return mesh


static func _quad(st: SurfaceTool, p: Array[Vector3], normal: Vector3, uv: Vector2) -> void:
	var uvs: Array[Vector2] = [Vector2.ZERO, Vector2(uv.x, 0), uv, Vector2(0, uv.y)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(uvs[i])
		st.add_vertex(p[i])


## A turned shape, like a barrel or a bowl. `profile` holds (radius, height) pairs, bottom to top.
static func lathe(profile: Array[Vector2], segments: int = 12, around: float = 4.0) -> ArrayMesh:
	var key := "%s%d%s" % [profile, segments, around]
	if _boxes.has(key):
		return _boxes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bottom := profile[0].y
	var height := maxf(0.001, profile[-1].y - bottom)
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		for j in profile.size() - 1:
			var p := profile[j]
			var q := profile[j + 1]
			var v0 := 1.0 - (p.y - bottom) / height
			var v1 := 1.0 - (q.y - bottom) / height
			var n0 := Vector3(sin(a0) * (q.y - p.y), p.x - q.x, cos(a0) * (q.y - p.y)).normalized()
			var n1 := Vector3(sin(a1) * (q.y - p.y), p.x - q.x, cos(a1) * (q.y - p.y)).normalized()
			var ring := [
				[Vector3(sin(a0) * q.x, q.y, cos(a0) * q.x), Vector2(around * i / segments, v1), n0],
				[Vector3(sin(a1) * q.x, q.y, cos(a1) * q.x), Vector2(around * (i + 1) / segments, v1), n1],
				[Vector3(sin(a1) * p.x, p.y, cos(a1) * p.x), Vector2(around * (i + 1) / segments, v0), n1],
				[Vector3(sin(a0) * p.x, p.y, cos(a0) * p.x), Vector2(around * i / segments, v0), n0],
			]
			for k: int in [0, 1, 2, 0, 2, 3]:
				var corner: Array = ring[k]
				st.set_normal(corner[2])
				st.set_uv(corner[1])
				st.add_vertex(corner[0])
	st.generate_tangents()
	var mesh := st.commit()
	_boxes[key] = mesh
	return mesh


static func instance(mesh: Mesh, materials: Array[Material], at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	for i in mini(materials.size(), mesh.get_surface_count()):
		m.set_surface_override_material(i, materials[i])
	m.position = at
	return m


## A flat picture lying on the floor.
static func decal(id: String, size: float = 1.0, tint: Color = Color.WHITE) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	var m := instance(plane, [surface(id, tint, {"cutout": true})])
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A standing pixel-art picture that faces the camera. `ground` is the row of its feet.
static func sprite(sheet: Texture2D, normals: Texture2D, frames: int, ground: int, pixels: float = 32.0) -> MeshInstance3D:
	var w := sheet.get_width() / float(frames)
	var h := float(sheet.get_height())
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h) / pixels
	quad.center_offset = Vector3(0, (ground - h / 2.0) / pixels, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/sprite.gdshader")
	m.set_shader_parameter("sheet", sheet)
	m.set_shader_parameter("normals", normals)
	m.set_shader_parameter("frames", frames)
	quad.material = m
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.extra_cull_margin = 2.0
	return node


static func plain(colour: Color, energy: float = 0.0, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	if energy > 0:
		m.emission_enabled = true
		m.emission = colour
		m.emission_energy_multiplier = energy
	return m
