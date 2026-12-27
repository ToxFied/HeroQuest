class_name World
extends Node3D
## Builds the dungeon in 3D and keeps the figures on it.

const LOW := 0.42
const TALL := 1.15
## Wall tops sit in the dark so rooms stand out from what's between them.
const CAP := Color(0.5, 0.47, 0.6)

var dungeon: Dungeon
var board: Board
var rig := CameraRig.new()
var fx := Fx.new()
var views: Dictionary[int, UnitView] = {}
var look: Look
var table := Tabletop.new()
var lamp := OmniLight3D.new()
var _cells: Dictionary[Vector2i, Node3D] = {}
var _props: Dictionary[Vector2i, Node3D] = {}
var _doors: Dictionary[Vector2i, Node3D] = {}
var _traps: Dictionary[Vector2i, Node3D] = {}
var _shown: Dictionary[Vector2i, bool] = {}
var _overlays: Dictionary[StringName, Array] = {}
var _pools: Dictionary[Vector2i, Node3D] = {}  ## Webs, water, lava and pits.
var _fires: Dictionary[Vector2i, Node3D] = {}
var _env := Environment.new()
var _sky := DirectionalLight3D.new()
var _dark := false
var _gate: Node3D
var _gate_light: OmniLight3D
var _flames: Array[OmniLight3D] = []
var _flame_base: Array[float] = []
var _lamp_target := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


static func spot(c: Vector2i) -> Vector3:
	return Vector3(c.x, 0, c.y)


func _ready() -> void:
	add_child(rig)
	add_child(fx)


func build(d: Dungeon) -> void:
	dungeon = d
	board = d.board
	_rng.seed = d.run.seed_value + d.run.depth
	look = Look.all[d.run.biome]
	_dark = d.run.twist == &"dark"
	_environment()
	for y in board.size.y:
		for x in board.size.x:
			_cell(Vector2i(x, y))
	_torches()
	for c: Vector2i in board.props:
		_props[c] = _prop(c, board.props[c])
	for u: Unit in board.units.values():
		add_unit(u, u.is_hero)
	_table()
	rig.bounds = Rect2(1, 1, board.size.x - 3, board.size.y - 3)
	for r in board.rooms:
		if r.revealed:
			show_room(r, Vector2i(-1, -1), true)
	Settings.changed.connect(apply_settings)
	apply_settings()


func _environment() -> void:
	var env := _env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = look.ambient
	env.ambient_light_energy = look.ambient_energy * (0.4 if _dark else 1.0)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.ssao_radius = 0.7
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)
	_sky.rotation_degrees = Vector3(-58, -34, 0)
	_sky.light_color = look.ambient.lightened(0.45)
	_sky.light_energy = look.sky * (0.25 if _dark else 1.0)
	_sky.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sky.directional_shadow_max_distance = 45
	_sky.shadow_opacity = 0.8
	add_child(_sky)
	lamp.light_color = Color("ffd2a0")
	lamp.light_energy = 3.4
	lamp.omni_range = 6.5 if _dark else 9.0
	lamp.omni_attenuation = 1.1
	lamp.shadow_opacity = 0.75
	# The cheaper kind. Phones without Vulkan can't do it.
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		lamp.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	add_child(lamp)


## Picks up quality and brightness while the game runs.
func apply_settings() -> void:
	_env.ssao_enabled = Settings.quality == 2
	_env.adjustment_brightness = Settings.brightness
	_sky.shadow_enabled = Settings.quality >= 1
	lamp.shadow_enabled = Settings.quality >= 1


func _table() -> void:
	var middle := Vector3(board.size.x / 2.0, -0.62, board.size.y / 2.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(board.size.x + 50, board.size.y + 50)
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/table.gdshader")
	m.set_shader_parameter("planks", Geo.tile_texture("table"))
	m.set_shader_parameter("normal_map", Geo.tile_texture("table_n"))
	m.set_shader_parameter("centre", middle)
	m.set_shader_parameter("strength", 2.2)
	m.set_shader_parameter("radius", maxf(board.size.x, board.size.y) * 0.75 + 9.0)
	plane.material = m
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position = middle
	add_child(node)
	var motes := fx.dust(Vector3(board.size.x / 2.0 + 2, 1.6, board.size.y / 2.0 + 2), look.dust)
	motes.position = Vector3(middle.x, 1.7, middle.z)
	add_child(motes)
	table.position.y = -0.62
	add_child(table)
	table.litter(board.size, _rng)
	table.seat(Vector3(board.size.x / 2.0, 0, -3.4))


# --- Pieces of the board ----------------------------------------------------------

func _cell(c: Vector2i) -> void:
	var t := board.tile(c)
	if t == Board.Tile.VOID:
		return
	var holder := Node3D.new()
	holder.position = spot(c)
	holder.visible = false
	add_child(holder)
	_cells[c] = holder
	if t == Board.Tile.WALL or t == Board.Tile.SECRET:
		if _lone(c):
			_pillar(holder)
			return
		var tall := _wall_height(c)
		var side := Geo.surface(look.tile("wall%d" % (1 if _rng.randf() < 0.3 else 0)), look.tint)
		holder.add_child(Geo.instance(Geo.box(Vector3(1, tall + 0.5, 1)), [side, Geo.surface(look.tile("top"), look.tint * CAP)], Vector3(0, -0.5, 0)))
		if t == Board.Tile.SECRET:
			_loose(holder, tall)
		return
	if c == board.stairs:
		_stairs(holder)
		return
	var ground: StringName = board.ground.get(c, &"")
	if ground == &"" or ground == &"web":
		_slab(holder)
	else:
		_pool(c, ground, holder)
	if ground == &"web":
		add_web(c)
	if t == Board.Tile.DOOR:
		_door(c, holder)


## A piece of wall with floor all round it is a pillar.
func _lone(c: Vector2i) -> bool:
	return board.tile(c) == Board.Tile.WALL and Board.DIRS.all(func(d: Vector2i) -> bool: return board.tile(c + d) == Board.Tile.FLOOR)


func _slab(holder: Node3D) -> void:
	var pick := _rng.randf()
	var id := "floor%d" % (0 if pick < 0.46 else (1 if pick < 0.74 else (2 if pick < 0.93 else 3)))
	# A few shades, so the slabs vary but still share materials.
	var shade := look.tint.darkened(0.04 * _rng.randi_range(0, 3))
	var slab := Geo.instance(Geo.box(Vector3(1, 0.5, 1)), [Geo.surface(look.tile("wall0"), look.tint.darkened(0.3)), Geo.surface(look.tile(id), shade)], Vector3(0, -0.5, 0))
	if look.turns:
		slab.rotation.y = _rng.randi_range(0, 3) * PI / 2
	holder.add_child(slab)


func _pillar(holder: Node3D) -> void:
	_slab(holder)
	var side := Geo.surface(look.tile("wall0"), look.tint.lightened(0.1))
	var cap := Geo.surface(look.tile("top"), look.tint)
	holder.add_child(Geo.instance(Geo.box(Vector3(0.86, 0.16, 0.86)), [side, side]))
	holder.add_child(Geo.instance(Geo.box(Vector3(0.62, 0.62, 0.62)), [side, side], Vector3(0, 0.16, 0)))
	holder.add_child(Geo.instance(Geo.box(Vector3(0.82, 0.14, 0.82)), [side, cap], Vector3(0, 0.78, 0)))


## Cracks on every open face, for people who look at walls.
func _loose(holder: Node3D, tall: float) -> void:
	for i in 4:
		var quad := QuadMesh.new()
		quad.size = Vector2(0.9, minf(0.9, tall))
		var m := Geo.instance(quad, [Geo.surface("loose", Color.WHITE, {"cutout": true})])
		var turn := Basis(Vector3.UP, i * PI / 2)
		m.position = turn * Vector3(0, tall / 2.0, 0.505)
		m.rotation.y = i * PI / 2
		holder.add_child(m)


## Water, lava and holes sit lower than the floor.
func _pool(c: Vector2i, kind: StringName, holder: Node3D) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var top := MeshInstance3D.new()
	top.mesh = plane
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(top)
	match kind:
		&"pit":
			plane.material = _black()
			top.position.y = -0.49
		&"lava":
			plane.material = Furniture.liquid(&"lava")
			top.position.y = -0.14
			if (c.x + c.y * 2) % 3 == 0:
				var l := OmniLight3D.new()
				l.light_color = Color("ff6a20")
				l.light_energy = 1.5
				l.omni_range = 3.6
				l.position.y = 0.5
				holder.add_child(l)
		_:
			plane.material = Furniture.liquid(&"water")
			top.position.y = -0.1


static var _void: StandardMaterial3D

static func _black() -> StandardMaterial3D:
	if _void == null:
		_void = StandardMaterial3D.new()
		_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_void.albedo_color = Color.BLACK
	return _void


func _wall_height(c: Vector2i) -> float:
	# Walls in front of a room stay low so they never hide it.
	for x in range(-1, 2):
		var t := board.tile(c + Vector2i(x, -1))
		if t == Board.Tile.FLOOR:
			return LOW
	return TALL


func _door(c: Vector2i, holder: Node3D) -> void:
	var frame := Node3D.new()
	var across := board.tile(c + Vector2i.LEFT) == Board.Tile.WALL
	if not across:
		frame.rotation.y = PI / 2
	holder.add_child(frame)
	var stone := Geo.surface(look.tile("wall0"), look.tint)
	for s: float in [-1.0, 1.0]:
		frame.add_child(Geo.instance(Geo.box(Vector3(0.16, 1.12, 0.34)), [stone, stone], Vector3(s * 0.42, 0, 0)))
	frame.add_child(Geo.instance(Geo.box(Vector3(1.0, 0.16, 0.36)), [stone, stone], Vector3(0, 1.02, 0)))
	var hinge := Node3D.new()
	hinge.position = Vector3(-0.34, 0, 0)
	frame.add_child(hinge)
	var wood := Geo.surface("door")
	hinge.add_child(Geo.instance(Geo.box(Vector3(0.68, 1.0, 0.1), true), [wood, Geo.surface("planks")], Vector3(0.34, 0, 0)))
	_doors[c] = hinge


func _stairs(holder: Node3D) -> void:
	var stone := Geo.surface("stone", look.tint)
	for i in 5:
		holder.add_child(Geo.instance(Geo.box(Vector3(1, 0.14, 0.21)), [stone, stone], Vector3(0, -0.16 - i * 0.14, 0.4 - i * 0.2)))
	var dark := Geo.surface(look.tile("wall0"), look.tint.darkened(0.55))
	for s: float in [-1.0, 1.0]:
		holder.add_child(Geo.instance(Geo.box(Vector3(0.06, 0.9, 1)), [dark, stone], Vector3(s * 0.5, -0.88, 0)))
	_gate = Node3D.new()
	holder.add_child(_gate)
	var iron := Geo.surface("metal", Color(0.9, 0.9, 1.05), {"rough": 0.4, "shine": 0.6})
	for i in 5:
		_gate.add_child(Geo.instance(Geo.box(Vector3(0.07, 0.07, 1.0)), [iron, iron], Vector3(-0.4 + i * 0.2, 0.0, 0)))
	for i in 3:
		_gate.add_child(Geo.instance(Geo.box(Vector3(1.0, 0.06, 0.08)), [iron, iron], Vector3(0, 0.05, -0.35 + i * 0.35)))
	var lock := Geo.instance(Geo.box(Vector3(0.3, 0.12, 0.3)), [Geo.surface("chest"), Geo.surface("lock", Color.WHITE, {"cutout": true})], Vector3(0, 0.08, 0))
	_gate.add_child(lock)
	_gate_light = OmniLight3D.new()
	_gate_light.light_color = Color("9fd4ff")
	_gate_light.light_energy = 0.0
	_gate_light.omni_range = 4.5
	_gate_light.position = Vector3(0, 0.2, 0)
	holder.add_child(_gate_light)


func _torches() -> void:
	if look.fire == &"none":
		return
	for r in board.rooms:
		var y := r.rect.position.y - 1
		var x := r.rect.position.x + 1
		while x < r.rect.end.x:
			var c := Vector2i(x, y)
			if board.tile(c) == Board.Tile.WALL and _wall_height(c) == TALL and board.tile(c + Vector2i.LEFT) != Board.Tile.DOOR and board.tile(c + Vector2i.RIGHT) != Board.Tile.DOOR:
				_sconce(_cells[c])
				x += 6 if _dark else 3
			x += 1


func _sconce(holder: Node3D) -> void:
	var iron := Geo.surface("metal")
	if look.fire == &"lamp":
		var glass := Geo.plain(look.torch, 2.2)
		holder.add_child(Geo.instance(Geo.box(Vector3(0.05, 0.05, 0.16)), [iron, iron], Vector3(0, 0.86, 0.56)))
		holder.add_child(Geo.instance(Geo.lathe([Vector2(0.05, 0), Vector2(0.11, 0.05), Vector2(0.11, 0.2), Vector2(0.05, 0.26)], 8), [glass], Vector3(0, 0.6, 0.66)))
		_light(holder, Vector3(0, 0.75, 0.8), look.torch, 3.2, 6.5)
		return
	holder.add_child(Geo.instance(Geo.box(Vector3(0.07, 0.3, 0.07)), [Geo.surface("planks"), iron], Vector3(0, 0.4, 0.6)))
	fire(holder, Vector3(0, 0.72, 0.62), 0.85, 3.4, 6.5)


## A flame with its own flickering light.
func fire(parent: Node3D, at: Vector3, size: float, energy: float, reach: float, colour: Color = look.torch) -> void:
	var f := fx.flame(size, colour)
	f.position = at
	parent.add_child(f)
	_light(parent, at + Vector3(0, 0.25, 0.1), colour, energy, reach)


func _light(parent: Node3D, at: Vector3, colour: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.position = at
	parent.add_child(l)
	_flames.append(l)
	_flame_base.append(energy)


func _prop(c: Vector2i, p: Board.Prop) -> Node3D:
	var n := Furniture.make(p.kind, self, _rng, p.event)
	n.position = spot(c)
	n.visible = false
	add_child(n)
	return n


# --- Figures --------------------------------------------------------------------------

func add_unit(u: Unit, seen: bool = true) -> UnitView:
	var v := UnitView.make(u)
	v.visible = seen
	add_child(v)
	views[u.id] = v
	return v


## Rebuilds a figure whose looks have changed.
func replace_view(u: Unit) -> UnitView:
	var old := view_of(u)
	if old:
		old.queue_free()
	return add_unit(u)


func view_of(u: Unit) -> UnitView:
	return views.get(u.id) if is_instance_valid(views.get(u.id)) else null


func grave(c: Vector2i) -> void:
	var g := Geo.sprite(Geo.tile_texture("grave"), Geo.flat_normal(), 1, 31, 36.0)
	g.position = spot(c) + Vector3(0, 0, -0.2)
	add_child(g)


# --- Changes during play -----------------------------------------------------------------

## Raises a room out of the table, starting from the door.
func show_room(r: Board.Room, from: Vector2i, instant: bool) -> float:
	var longest := 0.0
	var area := r.rect.grow(1)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			var delay := 0.0 if instant else Vector2(c - from).length() * 0.045
			longest = maxf(longest, delay)
			if _cells.has(c) and not _shown.has(c):
				_shown[c] = true
				_rise(_cells[c], delay, instant)
			if _props.has(c) and r.rect.has_point(c) and not _props[c].visible:
				_drop(_props[c], delay + 0.22, instant)
			for held: Dictionary in [_pools, _fires]:
				if held.has(c) and r.rect.has_point(c):
					held[c].show()
	return longest + 0.45


func _rise(node: Node3D, delay: float, instant: bool) -> void:
	node.visible = true
	if instant:
		return
	node.position.y = -3.2
	node.scale = Vector3.ONE * 0.4
	var tween := create_tween().set_parallel()
	tween.tween_property(node, "position:y", 0.0, 0.42).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "scale", Vector3.ONE, 0.3).set_delay(delay).set_ease(Tween.EASE_OUT)


func _drop(node: Node3D, delay: float, instant: bool) -> void:
	if instant:
		node.visible = true
		return
	node.position.y = 2.4
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void: node.visible = true)
	tween.tween_property(node, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func open_door(c: Vector2i, from: Vector2i) -> void:
	var hinge := _doors[c]
	var swing := -1.75
	# Swing away from whoever pushes it.
	if from.y < c.y or from.x < c.x:
		swing = 1.75
	if from.x != c.x:
		swing = -swing
	create_tween().tween_property(hinge, "rotation:y", swing, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The false wall falls apart and leaves a gap.
func open_secret(c: Vector2i) -> void:
	var holder := _cells[c]
	for n in holder.get_children():
		n.queue_free()
	_slab(holder)
	for i in 3:
		fx.burst(spot(c) + Vector3(0, 0.2 + i * 0.35, 0), Color("8f8a96"), 12, 3.2, 0.2, -9.0, false, 0.8)
	fx.smoke(spot(c) + Vector3(0, 0.4, 0), 12, 0.8)


func add_web(c: Vector2i) -> void:
	drop_ground(c)
	var n := Geo.decal("web", 1.0, Color(1.15, 1.15, 1.25))
	n.position = spot(c) + Vector3(0, 0.016, 0)
	n.visible = board.revealed(c)
	add_child(n)
	_pools[c] = n


func drop_ground(c: Vector2i) -> void:
	if _pools.has(c):
		_pools[c].queue_free()
		_pools.erase(c)


func light_fire(c: Vector2i) -> void:
	if _fires.has(c):
		return
	var n := Node3D.new()
	n.position = spot(c)
	add_child(n)
	for at: Vector3 in [Vector3(-0.24, 0.05, 0.12), Vector3(0.2, 0.05, -0.16), Vector3(0.1, 0.05, 0.26)]:
		var f := fx.flame(1.15, Color("ff7a24"))
		f.position = at
		n.add_child(f)
	var l := OmniLight3D.new()
	l.light_color = Color("ff7a24")
	l.light_energy = 2.0
	l.omni_range = 3.4
	l.position.y = 0.5
	n.add_child(l)
	_fires[c] = n


func put_out(c: Vector2i) -> void:
	if _fires.has(c):
		fx.smoke(spot(c) + Vector3(0, 0.2, 0), 6, 0.5)
		_fires[c].queue_free()
		_fires.erase(c)


func remove_prop(c: Vector2i) -> void:
	if _props.has(c):
		var n := _props[c]
		_props.erase(c)
		fx.burst(spot(c) + Vector3(0, 0.4, 0), Color("a87043"), 14, 3.5, 0.16, -9.0, false)
		n.queue_free()


## Something somebody just put down.
func add_prop(c: Vector2i) -> void:
	var n := _prop(c, board.props[c])
	_props[c] = n
	n.visible = true
	n.scale = Vector3.ONE * 0.01
	create_tween().tween_property(n, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Takes a prop off the board so it can be thrown.
func lift_prop(c: Vector2i) -> Node3D:
	if not _props.has(c):
		return null
	var n := _props[c]
	_props.erase(c)
	return n


## Breaks the wax and lets the light out.
func break_seal(c: Vector2i) -> void:
	fx.burst(spot(c) + Vector3(0, 0.9, 0.2), Color("ff4a3a"), 26, 4.5, 0.16)
	_dim(c)


func empty_case(c: Vector2i) -> void:
	fx.burst(spot(c) + Vector3(0, 0.8, 0.2), Color("a8e6ff"), 22, 4.0, 0.1, -8.0)
	fx.sparkle(spot(c) + Vector3(0, 0.6, 0), Color("ffd060"))
	var case := _props[c].get_node("Case") as MeshInstance3D
	var m := (case.mesh as QuadMesh).material as ShaderMaterial
	m.set_shader_parameter("sheet", Geo.tile_texture("reliquary_empty"))
	m.set_shader_parameter("normals", Geo.tile_texture("reliquary_empty_n"))


## An event or a seal that is over: greyed out, light off.
func _dim(c: Vector2i) -> void:
	for n in _props[c].get_children():
		var light := n as OmniLight3D
		if light:
			create_tween().tween_property(light, "light_energy", 0.0, 0.4)
		var picture := n as MeshInstance3D
		if picture and picture.mesh is QuadMesh:
			((picture.mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("tint", Color(0.45, 0.45, 0.52))


func finish_event(c: Vector2i) -> void:
	if _props.has(c):
		_dim(c)


func open_chest(c: Vector2i) -> void:
	var lid := _props[c].get_node("Lid") as Node3D
	create_tween().tween_property(lid, "rotation:x", -1.9, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fx.flash(spot(c) + Vector3(0, 0.6, 0.1), Color("ffd060"), 4.0, 4.0, 1.2)
	fx.sparkle(spot(c) + Vector3(0, 0.3, 0), Color("ffd060"))


func drain(c: Vector2i) -> void:
	var water := _props[c].get_node("Water") as Node3D
	fx.sparkle(spot(c), Color("7fe0ff"))
	var tween := create_tween()
	tween.tween_property(water, "position:y", 0.12, 0.8)
	tween.tween_callback(water.queue_free)


func show_trap(c: Vector2i) -> void:
	if not _traps.has(c):
		var d := Geo.decal("trap", 0.92, Color(1.1, 0.95, 0.95))
		d.position = spot(c) + Vector3(0, 0.02, 0)
		add_child(d)
		_traps[c] = d


func hide_trap(c: Vector2i) -> void:
	if _traps.has(c):
		_traps[c].queue_free()
		_traps.erase(c)


func spring_trap(c: Vector2i) -> void:
	hide_trap(c)
	var spikes := Node3D.new()
	spikes.position = spot(c)
	add_child(spikes)
	var steel := Geo.plain(Color("a3b3c9"), 0.0, 0.3, 0.7)
	for x in 3:
		for z in 3:
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.06
			cone.height = 0.62
			cone.radial_segments = 6
			cone.material = steel
			var m := MeshInstance3D.new()
			m.mesh = cone
			m.position = Vector3(-0.28 + x * 0.28, 0.3, -0.28 + z * 0.28)
			spikes.add_child(m)
	spikes.scale.y = 0.05
	var tween := create_tween()
	tween.tween_property(spikes, "scale:y", 1.0, 0.07)
	tween.tween_interval(0.5)
	tween.tween_property(spikes, "scale:y", 0.02, 0.25)
	tween.tween_callback(spikes.queue_free)


func open_gate() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_gate, "position:x", 0.95, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_gate, "scale:x", 0.02, 0.9).set_ease(Tween.EASE_IN)
	tween.tween_property(_gate_light, "light_energy", 3.2, 0.9)
	tween.chain().tween_callback(_gate.hide)


func light_at(at: Vector3) -> void:
	_lamp_target = at + Vector3(0, 1.7, 0.7)


# --- Marked squares ---------------------------------------------------------------------

## `hatch` draws thin stripes instead of a wash. With `loose`, squares somebody stands on
## and pillars don't get a border around them.
func mark(layer: StringName, cells: Array[Vector2i], colour: Color, fill: float = 0.12, beat: float = 0.0, hatch: float = 0.0, loose: bool = false) -> void:
	unmark(layer)
	var set_of: Dictionary[Vector2i, bool] = {}
	for c in cells:
		set_of[c] = true
	var inside := func(c: Vector2i) -> float:
		return 0.0 if set_of.has(c) or (loose and (board.units.has(c) or board.props.has(c) or _lone(c))) else 1.0
	var made: Array[Node] = []
	var lift := 0.02 + 0.004 * _overlays.size()
	for c: Vector2i in set_of:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.material = _overlay_material()
		var m := MeshInstance3D.new()
		m.mesh = plane
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = spot(c) + Vector3(0, lift, 0)
		m.set_instance_shader_parameter("colour", colour)
		m.set_instance_shader_parameter("fill", fill)
		m.set_instance_shader_parameter("beat", beat)
		m.set_instance_shader_parameter("hatch", hatch)
		m.set_instance_shader_parameter("sides", Vector4(
			inside.call(c + Vector2i.LEFT), inside.call(c + Vector2i.RIGHT), inside.call(c + Vector2i.UP), inside.call(c + Vector2i.DOWN)))
		add_child(m)
		made.append(m)
	_overlays[layer] = made


func unmark(layer: StringName) -> void:
	for n: Node in _overlays.get(layer, []):
		n.queue_free()
	_overlays.erase(layer)


static var _overlay: ShaderMaterial

static func _overlay_material() -> ShaderMaterial:
	if _overlay == null:
		_overlay = ShaderMaterial.new()
		_overlay.shader = load("res://src/shaders/overlay.gdshader")
	return _overlay


# --- Picking ------------------------------------------------------------------------------

## The square under the mouse. `flat` ignores everything standing up, for aiming at the
## ground. `ignore` is a figure that should not hide the square behind it.
func cell_under(mouse: Vector2, flat: bool = false, ignore: Unit = null) -> Vector2i:
	var from := rig.camera.project_ray_origin(mouse)
	var d := rig.camera.project_ray_normal(mouse)
	if absf(d.y) < 0.001:
		return Vector2i(-1, -1)
	var p := from + d * (-from.y / d.y)
	var c := Vector2i(roundi(p.x), roundi(p.z))
	if flat or (board.units.has(c) and views.has(board.units[c].id)):
		return c
	# Doors and chests stand up too. They win over a hero standing in front of them.
	var useful := Vector2i(-1, -1)
	for up: float in [0.9, 0.7, 0.5, 0.3, 0.0]:
		var q := from + d * ((up - from.y) / d.y)
		var over := Vector2i(roundi(q.x), roundi(q.z))
		if board.revealed(over) and up <= _useful_height(over):
			useful = over
			break
	# Clicking a head means the figure, not the square behind it.
	var best := c
	var nearest := INF
	for u: Unit in board.units.values():
		var v := view_of(u)
		if v == null or not v.visible or (u.is_hero and useful.x >= 0) or u == ignore:
			continue
		var feet := rig.camera.unproject_position(v.global_position)
		var head := rig.camera.unproject_position(v.global_position + rig.camera.global_basis.y * v.height)
		var tall := feet.y - head.y
		if absf(mouse.x - feet.x) < tall * 0.3 and mouse.y < feet.y and mouse.y > head.y:
			var off := absf(mouse.x - feet.x)
			if off < nearest:
				nearest = off
				best = u.pos
	return useful if nearest == INF and useful.x >= 0 else best


func _useful_height(c: Vector2i) -> float:
	if board.tile(c) == Board.Tile.DOOR:
		return 0.95
	if dungeon.is_keg(c):
		return 0.7
	if board.props.has(c) and board.props[c].kind in [&"event", &"idol", &"seal", &"reliquary"]:
		return 0.9
	return 0.5 if dungeon.interactable(c) else -1.0


func on_screen(c: Vector2i, up: float = 0.0) -> Vector2:
	return rig.camera.unproject_position(spot(c) + Vector3(0, up, 0))


func _process(delta: float) -> void:
	lamp.position = lamp.position.lerp(_lamp_target, 1.0 - exp(-6.0 * delta))
	var t := Time.get_ticks_msec() / 1000.0
	for i in _flames.size():
		if is_instance_valid(_flames[i]):
			_flames[i].light_energy = _flame_base[i] * (0.88 + 0.1 * sin(t * 9.0 + i * 1.7) + 0.07 * sin(t * 23.0 + i * 4.1))
