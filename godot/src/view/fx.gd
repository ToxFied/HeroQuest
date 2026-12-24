class_name Fx
extends Node3D
## Particles, flashes and projectiles. These are smooth on purpose, next to the pixel art.


func _dots(colour: Color, size: float, additive: bool = true) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = colour
	m.albedo_texture = Geo.glow_texture()
	quad.material = m
	return quad


static func _fade(from: Color, to: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, Color(to, 0.0))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


static func _shrink() -> CurveTexture:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.15, 1.0))
	c.add_point(Vector2(1, 0.0))
	var t := CurveTexture.new()
	t.curve = c
	return t


## A flame that keeps burning. Add it as a child wherever it should sit.
func flame(size: float = 1.0, colour: Color = Color(1.0, 0.55, 0.15)) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = int(16 * size) + 6
	p.lifetime = 0.7
	p.preprocess = 1.0
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.07 * size
	m.direction = Vector3.UP
	m.spread = 12
	m.initial_velocity_min = 0.5 * size
	m.initial_velocity_max = 1.0 * size
	m.gravity = Vector3(0, 0.6, 0)
	m.scale_curve = _shrink()
	m.color_ramp = _fade(Color(colour.lightened(0.1), 0.6), Color(colour.r, colour.g * 0.35, colour.b * 0.3))
	p.process_material = m
	p.draw_pass_1 = _dots(Color(1.15, 0.95, 0.8), 0.24 * size)
	return p


## Slow dust hanging in the air around the board.
func dust(extent: Vector3, colour: Color = Color(1.0, 0.85, 0.65)) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 90
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(-extent, extent * 2)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = extent
	m.gravity = Vector3.ZERO
	m.direction = Vector3(1, 0.4, 0.2)
	m.spread = 180
	m.initial_velocity_min = 0.03
	m.initial_velocity_max = 0.14
	m.scale_curve = _shrink()
	m.color = Color(colour, 0.5)
	p.process_material = m
	p.draw_pass_1 = _dots(Color.WHITE, 0.035)
	return p


func burst(at: Vector3, colour: Color, count: int = 18, speed: float = 3.0, size: float = 0.13, gravity: float = -7.0, additive: bool = true, life: float = 0.55) -> void:
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.12
	m.direction = Vector3.UP
	m.spread = 85
	m.initial_velocity_min = speed * 0.4
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, gravity, 0)
	m.scale_min = 0.5
	m.scale_max = 1.2
	m.scale_curve = _shrink()
	m.color_ramp = _fade(colour, colour.darkened(0.4))
	p.process_material = m
	p.draw_pass_1 = _dots(Color.WHITE * (1.4 if additive else 1.0), size, additive)
	p.position = at
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func smoke(at: Vector3, count: int = 10, size: float = 0.5, colour: Color = Color(0.35, 0.32, 0.4, 0.6)) -> void:
	burst(at, colour, count, 1.1, size, 0.7, false, 1.0)


func sparkle(at: Vector3, colour: Color) -> void:
	burst(at + Vector3(0, 0.3, 0), colour, 16, 1.4, 0.1, 1.2, true, 0.9)


func flash(at: Vector3, colour: Color, energy: float = 6.0, reach: float = 6.0, time: float = 0.35) -> void:
	if Settings.calm:
		energy *= 0.25
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	add_child(l)
	var tween := create_tween()
	tween.tween_property(l, "light_energy", 0.0, time).set_ease(Tween.EASE_OUT)
	tween.tween_callback(l.queue_free)


func ring(at: Vector3, colour: Color, size: float = 4.0, time: float = 0.45) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/ring.gdshader")
	m.set_shader_parameter("colour", colour)
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = at + Vector3(0, 0.08, 0)
	add_child(node)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: m.set_shader_parameter("t", t), 0.0, 1.0, time)
	tween.tween_callback(node.queue_free)


func explosion(at: Vector3, colour: Color = Color(1.0, 0.5, 0.15), size: float = 1.0) -> void:
	flash(at + Vector3(0, 0.6, 0), colour, 14.0 * size, 9.0, 0.5)
	ring(at, colour, 4.4 * size)
	burst(at + Vector3(0, 0.3, 0), colour.lightened(0.3), int(46 * size), 5.5, 0.42, -3.0, true, 0.6)
	burst(at + Vector3(0, 0.3, 0), Color(1, 0.8, 0.4), 26, 7.5, 0.1, -10.0)
	smoke(at + Vector3(0, 0.4, 0), 14, 0.9)


## Flies a glowing ball, or an arrow, from one point to another.
func projectile(from: Vector3, to: Vector3, colour: Color, time: float, arc: float = 0.0, arrow: bool = false) -> void:
	var node := Node3D.new()
	node.position = from
	add_child(node)
	if arrow:
		var shaft := Geo.instance(Geo.box(Vector3(0.035, 0.035, 0.6)), [Geo.plain(Color("d39c62")), Geo.plain(Color("d39c62"))])
		var tip := Geo.instance(Geo.box(Vector3(0.09, 0.05, 0.12)), [Geo.plain(Color("e3edf5"), 0.4), Geo.plain(Color("e3edf5"), 0.4)], Vector3(0, -0.01, -0.32))
		node.add_child(shaft)
		node.add_child(tip)
		if from.distance_to(to) > 0.05:
			node.look_at_from_position(from, to)
	else:
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.16
		sphere.height = 0.32
		sphere.material = Geo.plain(colour, 5.0)
		ball.mesh = sphere
		node.add_child(ball)
		node.add_child(flame(1.1, colour))
		var l := OmniLight3D.new()
		l.light_color = colour
		l.light_energy = 3.0
		l.omni_range = 5.0
		node.add_child(l)
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		node.position = from.lerp(to, t) + Vector3(0, sin(t * PI) * arc, 0), 0.0, 1.0, time)
	await tween.finished
	node.queue_free()


## A jagged bolt between two points.
func bolt(from: Vector3, to: Vector3, colour: Color) -> void:
	flash(to, colour, 7.0, 5.0, 0.3)
	flash(from, colour, 4.0, 4.0, 0.25)
	for k in 3:
		var mesh := ImmediateMesh.new()
		var m := Geo.plain(colour, 6.0)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = colour.lightened(0.5) * 2.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var steps := maxi(4, int(from.distance_to(to) * 3))
		var side := (to - from).cross(Vector3.UP).normalized()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, m)
		for i in steps + 1:
			var t := float(i) / steps
			var sway := 0.0 if i == 0 or i == steps else 0.17
			var p := from.lerp(to, t) + side * randf_range(-sway, sway) + Vector3(0, randf_range(-sway, sway), 0)
			var w := 0.035 * (1.0 if k == 0 else 0.5)
			mesh.surface_add_vertex(p + Vector3(0, w, 0) + side * w)
			mesh.surface_add_vertex(p - Vector3(0, w, 0) - side * w)
		mesh.surface_end()
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		var tween := create_tween()
		tween.tween_interval(0.07 + k * 0.05)
		tween.tween_callback(node.queue_free)
