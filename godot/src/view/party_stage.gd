class_name PartyStage
extends Node3D
## Everybody who could go, lined up along a wall. Whoever is picked steps forward into the light.

const GAP := 1.52
const BACK := -0.35
const FRONT := 0.75
const WIDE := 11.6  ## How much of the row the camera shows.

var fx := Fx.new()
var _camera := Camera3D.new()
var _views: Dictionary[StringName, UnitView] = {}
var _spots: Dictionary[StringName, SpotLight3D] = {}
var _moves: Dictionary[StringName, Tween] = {}
var _flames: Array[OmniLight3D] = []


func _ready() -> void:
	add_child(fx)
	add_child(_camera)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = 30
	_camera.position = Vector3(0, 3.6, WIDE / 2.0 / tan(deg_to_rad(15.0)))
	_camera.look_at(Vector3(0, -0.35, 0))
	if Touch.on:
		# Lifts everybody, because the words underneath take up more of a phone.
		_camera.v_offset = -0.75
	_light()
	_room()
	for i in Defs.HERO_ORDER.size():
		_hero(Defs.HERO_ORDER[i], (i - (Defs.HERO_ORDER.size() - 1) / 2.0) * GAP)


func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a5490")
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_enabled = Settings.quality == 2
	env.adjustment_enabled = true
	env.adjustment_brightness = Settings.brightness
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)


func _room() -> void:
	var look := Look.all[&"cellar"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var under := Geo.surface(look.tile("wall0"), look.tint.darkened(0.3))
	for x in range(-8, 9):
		var side := Geo.surface(look.tile("wall%d" % (1 if rng.randf() < 0.3 else 0)), look.tint)
		add_child(Geo.instance(Geo.box(Vector3(1, 2.0, 1)), [side, Geo.surface(look.tile("top"), look.tint * World.CAP)], Vector3(x, 0, -1.9)))
		for z in range(-1, 5):
			var id := "floor%d" % [0, 0, 1, 2, 0, 1][rng.randi_range(0, 5)]
			var slab := Geo.instance(Geo.box(Vector3(1, 0.2, 1)), [under, Geo.surface(look.tile(id), look.tint)], Vector3(x, -0.2, z + 0.1))
			slab.rotation.y = rng.randi_range(0, 3) * PI / 2
			add_child(slab)
	for i in 4:
		var x := (i - 1.5) * GAP * 2.0
		add_child(Geo.instance(Geo.box(Vector3(0.07, 0.3, 0.07)), [Geo.surface("planks"), Geo.surface("metal")], Vector3(x, 1.12, -1.34)))
		var f := fx.flame(0.8, look.torch)
		f.position = Vector3(x, 1.45, -1.3)
		add_child(f)
		var l := OmniLight3D.new()
		l.light_color = look.torch
		l.light_energy = 2.2
		l.omni_range = 4.2
		l.omni_attenuation = 1.3
		l.position = Vector3(x, 1.7, -1.0)
		add_child(l)
		_flames.append(l)
	# Light from our side, so they have faces.
	for x: float in [-3.4, 3.4]:
		var fill := OmniLight3D.new()
		fill.light_color = Color("ffd0a0")
		fill.light_energy = 2.6
		fill.omni_range = 7.0
		fill.position = Vector3(x, 1.6, 4.2)
		add_child(fill)
	var motes := fx.dust(Vector3(8, 2, 2))
	motes.position = Vector3(0, 1.4, 0)
	add_child(motes)


func _figure(kind: StringName, second: bool, x: float) -> UnitView:
	var v := UnitView.make(Unit.hero(kind, 0, second))
	add_child(v)
	v.material.set_shader_parameter("own_light", 0.55)
	v.position = Vector3(x, 0, BACK)
	v.face(Vector2i(1 if x <= 0.1 else -1, 0))
	_views[kind] = v
	return v


## Changes someone into their other kit on the spot.
func wear(kind: StringName, second: bool, show_off: bool = false) -> void:
	var old := _views[kind]
	if _moves.has(kind):
		_moves[kind].kill()
	var tint: Variant = old.material.get_shader_parameter("tint")
	var fresh := _figure(kind, second, old.position.x)
	fresh.position.z = old.position.z
	if tint != null:
		fresh.material.set_shader_parameter("tint", tint)
	old.queue_free()
	if show_off:
		fresh.outline(Color.WHITE)
		fresh.cheer(1.0)
		fx.burst(fresh.position + Vector3(0, 0.7, 0.2), fresh.unit.page().color, 26)


func _hero(kind: StringName, x: float) -> void:
	var v := _figure(kind, false, x)
	var spot := SpotLight3D.new()
	spot.light_color = Color("ffe6bd")
	spot.light_energy = 0.0
	spot.spot_range = 7.0
	spot.spot_angle = 13.0
	spot.spot_angle_attenuation = 1.6
	spot.position = Vector3(x, 4.6, FRONT + 2.4)
	add_child(spot)
	spot.look_at(Vector3(x, 0.35, FRONT))
	_spots[kind] = spot
	if not Profile.unlocked(kind):
		v.material.set_shader_parameter("tint", Color.BLACK)
		v.outline(Color("4a4468"))
		v.stand.set_surface_override_material(0, Geo.plain(Color("2b2838"), 0.0, 0.6))


## Moves someone in or out of the party. `at_once` skips the walk.
func pick(kind: StringName, going: bool, at_once: bool = false) -> void:
	if not Profile.unlocked(kind):
		return
	var v := _views[kind]
	var spot := _spots[kind]
	if _moves.has(kind):
		_moves[kind].kill()
	var goal := Vector3(v.position.x, 0, FRONT if going else BACK)
	var tint := Color.WHITE if going else Color(0.42, 0.4, 0.52)
	if at_once:
		v.position = goal
		v.material.set_shader_parameter("tint", tint)
		spot.light_energy = 16.0 if going else 0.0
		return
	var from: Color = v.material.get_shader_parameter("tint") if v.material.get_shader_parameter("tint") else Color.WHITE
	var tween := create_tween().set_parallel()
	tween.tween_property(v, "position:z", goal.z, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(v, "position:y", 0.0, 0.28).from(0.22 if going else 0.0).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.tween_property(spot, "light_energy", 16.0 if going else 0.0, 0.3)
	tween.tween_method(func(t: float) -> void: v.material.set_shader_parameter("tint", from.lerp(tint, t)), 0.0, 1.0, 0.25)
	_moves[kind] = tween


func point_at(kind: StringName) -> void:
	for other in _views:
		if Profile.unlocked(other):
			_views[other].outline(Color.WHITE if other == kind else Color.TRANSPARENT)


## The box on screen a figure and its name fill: head to toe, one gap wide.
func frame(kind: StringName) -> Rect2:
	var v := _views[kind]
	var feet := _camera.unproject_position(Vector3(v.position.x, 0, FRONT))
	var head := _camera.unproject_position(Vector3(v.position.x, 1.75, BACK))
	var wide := _camera.unproject_position(Vector3(v.position.x + GAP, 0, FRONT)).x - feet.x
	return Rect2(feet.x - wide / 2, head.y, wide, feet.y - head.y)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for i in _flames.size():
		_flames[i].light_energy = 2.2 * (0.9 + 0.08 * sin(t * 9.0 + i * 1.7) + 0.05 * sin(t * 23.0 + i * 4.1))
