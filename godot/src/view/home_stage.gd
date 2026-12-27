class_name HomeStage
extends Node3D
## The table on game night, seen from the players' side.

var table := Tabletop.new()
var fx := Fx.new()
var _camera := Camera3D.new()
var _flames: Array[OmniLight3D] = []
var _lens := CameraAttributesPractical.new()
var _lean := Vector2.ZERO


func _ready() -> void:
	add_child(fx)
	add_child(_camera)
	_camera.fov = 34
	_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = 24.0
	_lens.dof_blur_far_transition = 8.0
	_lens.dof_blur_near_enabled = true
	_lens.dof_blur_near_distance = 7.5
	_lens.dof_blur_near_transition = 3.0
	_lens.dof_blur_amount = 0.05
	if Settings.blur and Settings.quality == 2:
		_camera.attributes = _lens
	_light()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_top()
	table.seat(Vector3(3.3, 0, -4.6), 20.0)
	add_child(table)
	_board(rng)
	_mess(rng)
	_aim()


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a5490")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = Settings.quality == 2
	env.adjustment_enabled = true
	env.adjustment_brightness = Settings.brightness
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.15
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	# A lamp hanging over the board.
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(1.6, 8.0, 2.6)
	lamp.rotation_degrees = Vector3(-82, 0, 0)
	lamp.light_color = Color("ffd9a4")
	lamp.light_energy = 9.0
	lamp.spot_range = 13
	lamp.spot_angle = 42
	lamp.spot_attenuation = 0.8
	lamp.shadow_enabled = true
	add_child(lamp)
	var rim := OmniLight3D.new()
	rim.position = Vector3(2.6, 3.6, -0.6)
	rim.light_color = Color("ff9a5a")
	rim.light_energy = 2.4
	rim.omni_range = 9.0
	add_child(rim)
	# Candlelight from our side, so the figures have faces.
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.5, 2.6, 6.5)
	fill.light_color = Color("ffc890")
	fill.light_energy = 2.6
	fill.omni_range = 9.0
	add_child(fill)


func _top() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/table.gdshader")
	m.set_shader_parameter("planks", Geo.tile_texture("table"))
	m.set_shader_parameter("normal_map", Geo.tile_texture("table_n"))
	m.set_shader_parameter("centre", Vector3(2, 0, 0))
	m.set_shader_parameter("radius", 20.0)
	m.set_shader_parameter("strength", 2.6)
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	add_child(node)


## A corner of dungeon with the figures set out for a fight.
func _board(rng: RandomNumberGenerator) -> void:
	var places: Array[StringName] = [&"cellar", &"sewer", &"crypt", &"forge", &"library"]
	var look := Look.all[places[rng.randi_range(0, places.size() - 1)]]
	var at := Vector3(-1.4, 0.0, 0.2)
	var wide := 9
	var deep := 4
	for z in range(-1, deep):
		for x in range(-1, wide + 1):
			var spot := at + Vector3(x, 0, z)
			if z == -1 or x == -1 or x == wide:
				var tall := 0.9 if z == -1 else 0.42
				if z == deep - 1 and x in [-1, wide]:
					continue
				var side := Geo.surface(look.tile("wall%d" % (1 if rng.randf() < 0.3 else 0)), look.tint)
				add_child(Geo.instance(Geo.box(Vector3(1, tall + 0.2, 1)), [side, Geo.surface(look.tile("top"), look.tint * World.CAP)], spot))
				if z == -1 and x in [1, 4, 7]:
					_flame(spot + Vector3(0, 0.95, 0.62), 0.7, look.torch, 2.0, 4.5)
			else:
				var id := "floor%d" % [0, 0, 1, 2, 0, 1][rng.randi_range(0, 5)]
				add_child(Geo.instance(Geo.box(Vector3(1, 0.2, 1)), [Geo.surface(look.tile("wall0"), look.tint.darkened(0.3)), Geo.surface(look.tile(id), look.tint)], spot))
	var party: Array[StringName] = []
	for kind in Defs.HERO_ORDER:
		if Profile.unlocked(kind):
			party.append(kind)
	party.shuffle()
	var seats: Array[Vector2] = [Vector2(1, 1), Vector2(2, 2.4), Vector2(0, 2.3), Vector2(3.3, 0.8)]
	for i in mini(4, party.size()):
		_figure(Unit.hero(party[i], i), at + Vector3(seats[i].x, 0.2, seats[i].y), 1)
	var foes: Array[StringName] = Places.biomes[StringName(look.place)].monsters.duplicate()
	foes.shuffle()
	var spots: Array[Vector2] = [Vector2(5.2, 1.0), Vector2(6.5, 2.3), Vector2(7.9, 1.1), Vector2(5.0, 2.6)]
	for i in 4:
		_figure(Unit.monster(foes[i % foes.size()], 10 + i), at + Vector3(spots[i].x, 0.2, spots[i].y), -1)


func _figure(u: Unit, at: Vector3, way: int) -> void:
	var v := UnitView.make(u)
	add_child(v)
	v.position = at
	v.face(Vector2i(way, 0))


func _flame(at: Vector3, size: float, colour: Color, energy: float, reach: float) -> void:
	var f := fx.flame(size, colour)
	f.position = at
	add_child(f)
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.position = at + Vector3(0, 0.3, 0.1)
	l.set_meta("base", energy)
	add_child(l)
	_flames.append(l)


func _mess(rng: RandomNumberGenerator) -> void:
	var spots: Dictionary[StringName, Vector3] = {
		&"mug": Vector3(9.0, 0, 2.3), &"books": Vector3(10.4, 0, -0.4), &"snacks": Vector3(9.9, 0, 3.0),
		&"pencil": Vector3(1.2, 0, 5.0), &"coin": Vector3(6.4, 0, 5.4), &"dice": Vector3(4.2, 0, 4.9), &"laptop": Vector3(-3.7, 0, 1.3),
	}
	for kind: StringName in spots:
		var thing := Tabletop.make(kind, rng)
		thing.position = spots[kind]
		thing.rotation.y = rng.randf_range(-0.5, 0.5) if kind != &"laptop" else 0.3
		add_child(thing)
	var wax := Geo.plain(Color("e8dcc0"), 0.0, 0.7)
	for spot: Vector4 in [Vector4(-4.6, -1.8, 1.9, 0.3), Vector4(-3.8, -2.4, 1.1, 0.26), Vector4(9.8, -2.8, 1.5, 0.3), Vector4(10.8, -3.2, 2.3, 0.28)]:
		add_child(Geo.instance(Geo.lathe([Vector2(spot.w * 1.7, 0), Vector2(spot.w * 1.2, 0.08), Vector2(spot.w, 0.14), Vector2(spot.w, spot.z), Vector2(spot.w * 0.6, spot.z - 0.08), Vector2(0, spot.z - 0.08)], 12), [wax], Vector3(spot.x, 0, spot.y)))
		_flame(Vector3(spot.x, spot.z + 0.08, spot.y), 1.1, Color("ffa040"), 3.0, 8.0)
	var motes := fx.dust(Vector3(9, 3, 6))
	motes.position = Vector3(2, 3, 0)
	add_child(motes)


func _aim() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_camera.position = Vector3(-0.4 + sin(t * 0.13) * 0.25 + _lean.x * 0.5, 5.2 + sin(t * 0.17) * 0.08 - _lean.y * 0.3, 17.4)
	_camera.look_at(Vector3(-0.4 + _lean.x * 0.15, 4.2, 0))


func _process(delta: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var mouse := Vector2.ZERO if Touch.on else (get_viewport().get_mouse_position() / view - Vector2(0.5, 0.5)).clampf(-0.6, 0.6)
	_lean = _lean.lerp(mouse, 1.0 - exp(-3.0 * delta))
	_aim()
	var t := Time.get_ticks_msec() / 1000.0
	for i in _flames.size():
		_flames[i].light_energy = float(_flames[i].get_meta("base")) * (0.88 + 0.1 * sin(t * 9.0 + i * 1.7) + 0.07 * sin(t * 23.0 + i * 4.1))


## Where on the screen his mouth is.
func mouth() -> Vector2:
	return _camera.unproject_position(table.host.global_position + Vector3(0, 5.6, 0))
