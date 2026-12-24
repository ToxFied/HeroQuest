class_name CampStage
extends Node3D
## The party around a fire between floors.

const SEATS: Array[Vector3] = [Vector3(-2.5, 0, 0.5), Vector3(-1.15, 0, -0.3), Vector3(1.15, 0, -0.3), Vector3(2.5, 0, 0.5)]

const NEAR := 14.6

var fx := Fx.new()
var rig := CameraRig.new()
var table := Tabletop.new()
var _views: Dictionary[int, UnitView] = {}
var _graves: Dictionary[int, Node3D] = {}
var _light := OmniLight3D.new()


func build(run: Run) -> void:
	add_child(fx)
	add_child(rig)
	rig.bounds = Rect2(-2, -2, 4, 4)
	rig.zoom = NEAR
	rig.pitch = 12.0
	rig.jump(Vector3(0, 0.3, 1.5))

	var env := Environment.new()
	env.adjustment_enabled = true
	env.adjustment_brightness = Settings.brightness
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("4a4f86")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)

	var look := Look.all[run.biome]
	_table()
	table.seat(Vector3(0, -0.45, -5.0), 29.0, false)
	add_child(table)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in range(-5, 5):
		for x in range(-8, 9):
			if Vector2(x, y * 1.3).length() > 6.2 + rng.randf():
				continue
			var top := Geo.surface(look.tile("floor%d" % rng.randi_range(0, 3)), look.tint)
			add_child(Geo.instance(Geo.box(Vector3(1, 0.4, 1)), [Geo.surface(look.tile("wall0"), look.tint), top], Vector3(x, -0.4 - rng.randf() * 0.03, y)))
	var log_wood := Geo.surface("planks", Color("9a6a48"))
	for i in 4:
		var stick := Geo.instance(Geo.box(Vector3(0.13, 0.13, 0.75)), [log_wood, log_wood], Vector3(0, 0.02 + i * 0.03, 0.3))
		stick.rotation.y = i * PI / 4 + 0.2
		add_child(stick)
	var flame := fx.flame(1.9)
	flame.position = Vector3(0, 0.15, 0.3)
	add_child(flame)
	_light.light_color = Color("ff9a45")
	_light.light_energy = 5.0
	_light.omni_range = 7.5
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = true
	_light.position = Vector3(0, 0.9, 0.5)
	add_child(_light)
	var fill := OmniLight3D.new()
	fill.light_color = Color("ffb888")
	fill.light_energy = 9.0
	fill.omni_range = 8.5
	fill.position = Vector3(0, 2.0, 4.2)
	add_child(fill)
	var crate := Geo.surface("crate")
	for spot: Vector3 in [Vector3(-3.4, 0, -1.2), Vector3(-3.0, 0, -2.1), Vector3(3.5, 0, -1.6)]:
		var box := Geo.instance(Geo.box(Vector3.ONE * 0.75, true), [crate, crate], spot)
		box.rotation.y = spot.x * 0.7
		add_child(box)
	for spot: Vector3 in [Vector3(-2.2, 0, -2.3), Vector3(2.4, 0, -2.2)]:
		add_child(Geo.instance(Geo.lathe([Vector2(0.27, 0), Vector2(0.34, 0.18), Vector2(0.36, 0.36), Vector2(0.34, 0.54), Vector2(0.27, 0.72)], 14, 3.0), [Geo.surface("barrel")], spot))
		var lid := Geo.decal("barrel_top", 0.52)
		lid.position = spot + Vector3(0, 0.725, 0)
		add_child(lid)
	add_child(fx.dust(Vector3(4, 1.4, 3)))

	for i in run.heroes.size():
		var h := run.heroes[i]
		var v := UnitView.make(h)
		add_child(v)
		v.material.set_shader_parameter("own_light", 0.6)
		v.position = seat(run, i)
		v.face(Vector2i(-1 if v.position.x > 0 else 1, 0))
		v.visible = h.alive
		_views[h.id] = v
		if not h.alive:
			var stone := Geo.sprite(Geo.tile_texture("grave"), Geo.flat_normal(), 1, Geo.tile_texture("grave").get_height() - 2, 32.0)
			stone.position = v.position
			add_child(stone)
			_graves[h.id] = stone


func _table() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/table.gdshader")
	m.set_shader_parameter("planks", Geo.tile_texture("table"))
	m.set_shader_parameter("normal_map", Geo.tile_texture("table_n"))
	m.set_shader_parameter("centre", Vector3.ZERO)
	m.set_shader_parameter("radius", 16.0)
	m.set_shader_parameter("strength", 2.0)
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position.y = -0.45
	add_child(node)


static func seat(run: Run, i: int) -> Vector3:
	return SEATS[i] if run.heroes.size() > 2 else SEATS[i + 1]


## Where on the screen his head is.
func head() -> Vector2:
	return rig.camera.unproject_position(table.host.global_position + Vector3(0, 3.7, 0))


## Moves the camera back, so tall cards fit underneath without covering anybody.
func make_room(room: bool) -> void:
	rig.zoom = 17.2 if room else NEAR
	create_tween().tween_property(rig, "lowered", 0.045 if room else 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func cheer(h: Unit, colour: Color) -> void:
	var v := _views[h.id]
	fx.sparkle(v.position, colour)
	v.cheer(1.0)


func revive(h: Unit) -> void:
	if _graves.has(h.id):
		_graves[h.id].queue_free()
		_graves.erase(h.id)
	var v := _views[h.id]
	fx.smoke(v.position + Vector3(0, 0.3, 0), 12)
	fx.sparkle(v.position, Color("7ee06a"))
	v.show()
	v.appear(1.0)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_light.light_energy = 5.0 + sin(t * 9.0) * 0.35 + sin(t * 23.0) * 0.25
