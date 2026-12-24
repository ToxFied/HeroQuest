class_name Furniture
## Builds every object that can stand in a room.

const FLAT: Array[StringName] = [&"bones", &"cobweb", &"cracks", &"moss", &"soot", &"papers", &"books", &"doodle", &"crumbs", &"rug"]


## `world` lends its flames and look. Returns a node with its origin on the floor.
static func make(kind: StringName, world: World, rng: RandomNumberGenerator, event: StringName = &"") -> Node3D:
	var n := Node3D.new()
	var wood := Geo.surface("planks")
	var stone := Geo.surface("stone", world.look.tint)
	var iron := Geo.surface("metal")
	match kind:
		&"table":
			n.add_child(Geo.instance(Geo.box(Vector3(0.92, 0.09, 0.74)), [wood, wood], Vector3(0, 0.46, 0)))
			for sx: float in [-0.38, 0.38]:
				for sz: float in [-0.28, 0.28]:
					n.add_child(Geo.instance(Geo.box(Vector3(0.1, 0.46, 0.1)), [wood, wood], Vector3(sx, 0, sz)))
			_candle(n, world, Vector3(0.2, 0.55, -0.1), 0.16)
			n.add_child(Geo.instance(Geo.lathe([Vector2(0, 0), Vector2(0.08, 0), Vector2(0.08, 0.16), Vector2(0.06, 0.16), Vector2(0.06, 0.1), Vector2(0, 0.1)], 8), [iron], Vector3(-0.2, 0.55, 0.12)))
		&"bookcase":
			n.add_child(Geo.instance(Geo.box(Vector3(0.96, 1.36, 0.4), true), [Geo.surface("bookcase"), wood], Vector3(0, 0, -0.26)))
		&"barrel", &"keg":
			var id := String(kind)
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.27, 0), Vector2(0.34, 0.18), Vector2(0.36, 0.36), Vector2(0.34, 0.54), Vector2(0.27, 0.72)], 14, 3.0), [Geo.surface(id)]))
			var top := Geo.decal(id + "_top", 0.52)
			top.position.y = 0.725
			n.add_child(top)
			if kind == &"keg":
				world.fire(n, Vector3(0.08, 0.8, 0), 0.2, 0.35, 1.8, Color("ff5030"))
		&"crate":
			var face := Geo.surface("crate")
			n.add_child(Geo.instance(Geo.box(Vector3.ONE * rng.randf_range(0.66, 0.8), true), [face, face]))
			n.rotation.y = rng.randf_range(-0.3, 0.3)
		&"tomb":
			n.add_child(Geo.instance(Geo.box(Vector3(0.82, 0.36, 0.96)), [stone, stone]))
			n.add_child(Geo.instance(Geo.box(Vector3(0.74, 0.12, 0.92), true), [stone, Geo.surface("tomb", world.look.tint)], Vector3(rng.randf_range(-0.06, 0.06), 0.36, 0)))
		&"statue", &"rack", &"server":
			_stand(n, String(kind), 46)
		&"mushroom":
			_stand(n, "mushroom", 30)
			_glow(n, Color("5fe0b0"), 0.9, 2.6, 0.5)
		&"urn":
			_stand(n, "urn", 30)
		&"hoard":
			_stand(n, "hoard", 30)
			_glow(n, Color("ffc94a"), 0.8, 2.2, 0.6)
		&"reliquary":
			_stand(n, "reliquary", 42).name = "Case"
			_glow(n, Color("ffd060"), 1.6, 3.0, 0.9)
		&"seal":
			_stand(n, "seal", 46).name = "Stone"
			_glow(n, Color("ff3a3a"), 1.6, 3.0, 0.9)
		&"idol":
			_stand(n, "idol", 46)
			_glow(n, Color("ffc94a"), 2.0, 3.4, 1.0)
		&"event":
			_stand(n, "event_" + event, 58, 40.0)
			_glow(n, Color("ffdca8"), 1.6, 3.4, 1.4)
		&"candles":
			for spot: Vector3 in [Vector3(-0.22, 0, 0.1), Vector3(0.05, 0, -0.18), Vector3(0.24, 0, 0.14), Vector3(-0.02, 0, 0.24)]:
				_candle(n, world, spot, rng.randf_range(0.16, 0.42), spot.x < 0)
		&"pipe":
			var copper := Geo.surface("metal", Color("e0a070"), {"rough": 0.45, "shine": 0.5})
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.24, 0), Vector2(0.24, 0.1), Vector2(0.17, 0.12), Vector2(0.17, 0.72), Vector2(0.25, 0.74), Vector2(0.25, 0.9), Vector2(0.19, 0.9), Vector2(0.17, 0.6), Vector2(0, 0.6)], 14), [copper]))
			var wheel := MeshInstance3D.new()
			var ring := TorusMesh.new()
			ring.inner_radius = 0.1
			ring.outer_radius = 0.15
			ring.material = Geo.plain(Color("c0342e"), 0.0, 0.4)
			wheel.mesh = ring
			wheel.position = Vector3(0, 0.42, 0.22)
			wheel.rotation.x = PI / 2
			n.add_child(wheel)
		&"anvil":
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.3, 0), Vector2(0.27, 0.34), Vector2(0, 0.34)], 9), [wood]))
			var dark := Geo.surface("metal", Color("7c7c92"), {"rough": 0.35, "shine": 0.6})
			n.add_child(Geo.instance(Geo.box(Vector3(0.36, 0.1, 0.26)), [dark, dark], Vector3(0, 0.34, 0)))
			n.add_child(Geo.instance(Geo.box(Vector3(0.2, 0.1, 0.18)), [dark, dark], Vector3(0, 0.44, 0)))
			n.add_child(Geo.instance(Geo.box(Vector3(0.74, 0.16, 0.28)), [dark, dark], Vector3(0.04, 0.54, 0)))
		&"globe":
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.26, 0), Vector2(0.06, 0.08), Vector2(0.05, 0.24), Vector2(0, 0.24)], 10), [wood]))
			var ball := SphereMesh.new()
			ball.radius = 0.31
			ball.height = 0.62
			ball.radial_segments = 20
			ball.rings = 10
			ball.material = Geo.surface("globe")
			var m := MeshInstance3D.new()
			m.mesh = ball
			m.position.y = 0.56
			m.rotation = Vector3(0.3, rng.randf() * TAU, 0.2)
			n.add_child(m)
		&"mug":
			n.add_child(mug(0.36, [Color("c8443c"), Color("3f78b8"), Color("e8e2d4"), Color("4d8a4a")][rng.randi_range(0, 3)]))
			n.rotation.y = rng.randf_range(-0.8, 0.8)
		&"cooler":
			var shell := Geo.plain(Color("d8dce4"), 0.0, 0.4)
			n.add_child(Geo.instance(Geo.box(Vector3(0.44, 0.74, 0.4)), [shell, shell]))
			n.add_child(Geo.instance(Geo.box(Vector3(0.26, 0.16, 0.04)), [iron, iron], Vector3(0, 0.44, 0.2)))
			for side: float in [-0.07, 0.07]:
				var tap := Geo.plain(Color("3f78d8") if side < 0 else Color("d8443c"), 0.0, 0.4)
				n.add_child(Geo.instance(Geo.box(Vector3(0.05, 0.06, 0.07)), [tap, tap], Vector3(side, 0.52, 0.23)))
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.08, 0), Vector2(0.18, 0.1), Vector2(0.18, 0.44), Vector2(0.12, 0.5), Vector2(0, 0.5)], 12), [Geo.plain(Color("5fb4e8"), 0.35, 0.1)], Vector3(0, 0.74, 0)))
		&"brazier":
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.22, 0), Vector2(0.08, 0.1), Vector2(0.07, 0.4), Vector2(0.28, 0.52), Vector2(0.32, 0.64), Vector2(0.26, 0.64), Vector2(0.0, 0.54)], 10), [iron]))
			world.fire(n, Vector3(0, 0.66, 0), 1.35, 2.2, 6.5)
		&"chest":
			var side := Geo.surface("chest")
			n.add_child(Geo.instance(Geo.box(Vector3(0.74, 0.36, 0.5), true), [side, Geo.plain(Color("1a0f14"))]))
			var hinge := Node3D.new()
			hinge.name = "Lid"
			hinge.position = Vector3(0, 0.36, -0.25)
			n.add_child(hinge)
			hinge.add_child(Geo.instance(Geo.box(Vector3(0.78, 0.18, 0.54), true), [side, side], Vector3(0, 0, 0.25)))
			var plate := QuadMesh.new()
			plate.size = Vector2(0.2, 0.2)
			hinge.add_child(Geo.instance(plate, [Geo.surface("lock", Color.WHITE, {"cutout": true, "shine": 0.5})], Vector3(0, 0.02, 0.53)))
		&"fountain":
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.44, 0), Vector2(0.46, 0.34), Vector2(0.38, 0.36), Vector2(0.36, 0.2), Vector2(0, 0.2)], 12), [stone]))
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.1, 0.2), Vector2(0.07, 0.62), Vector2(0.17, 0.7), Vector2(0, 0.66)], 10), [stone]))
			var water := _disc(0.38, 0.3, liquid(&"fountain"))
			water.name = "Water"
			n.add_child(water)
			_glow(water, Color("7fe0ff"), 1.4, 3.6, 0.6)
		&"puddle":
			var plane := PlaneMesh.new()
			plane.size = Vector2.ONE
			var m := Geo.instance(plane, [_wet()], Vector3(0, 0.012, 0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.set_instance_shader_parameter("seed", rng.randf() * TAU)
			n.add_child(m)
		_:
			var flat := Geo.decal(String(kind), 0.9)
			flat.position.y = 0.012
			flat.rotation.y = 0.0 if kind == &"cobweb" else rng.randi_range(0, 3) * PI / 2
			n.add_child(flat)
	return n


static func _stand(n: Node3D, id: String, feet: int, pixels: float = 32.0) -> MeshInstance3D:
	var m := Geo.sprite(Geo.tile_texture(id), Geo.tile_texture(id + "_n"), 1, feet, pixels)
	n.add_child(m)
	return m


static func _glow(n: Node3D, colour: Color, energy: float, reach: float, up: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.position = Vector3(0, up, 0.35)
	n.add_child(l)


static func _candle(n: Node3D, world: World, at: Vector3, tall: float, lit: bool = true) -> void:
	var wax := Geo.plain(Color("f3ead6"))
	n.add_child(Geo.instance(Geo.box(Vector3(0.08, tall, 0.08)), [wax, wax], at))
	if lit:
		world.fire(n, at + Vector3(0, tall + 0.03, 0), 0.32, 0.7, 2.8, Color("ffb060"))
	else:
		var f := world.fx.flame(0.28, Color("ffb060"))
		f.position = at + Vector3(0, tall + 0.03, 0)
		n.add_child(f)


static func _disc(radius: float, up: float, m: Material) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.006
	disc.material = m
	var node := MeshInstance3D.new()
	node.mesh = disc
	node.position.y = up
	return node


static var _puddle: ShaderMaterial

static func _wet() -> ShaderMaterial:
	if _puddle == null:
		_puddle = ShaderMaterial.new()
		_puddle.shader = load("res://src/shaders/puddle.gdshader")
	return _puddle


static var _liquids: Dictionary[StringName, ShaderMaterial] = {}

static func liquid(kind: StringName) -> ShaderMaterial:
	if _liquids.has(kind):
		return _liquids[kind]
	var m := ShaderMaterial.new()
	m.shader = load("res://src/shaders/water.gdshader")
	match kind:
		&"water":
			m.set_shader_parameter("deep", Color("1a5650"))
			m.set_shader_parameter("light", Color("8fe8b8"))
			m.set_shader_parameter("glow", 0.3)
			m.set_shader_parameter("lines", 1.0)
		&"fountain":
			m.set_shader_parameter("lines", 1.0)
		&"lava":
			m.set_shader_parameter("deep", Color("a82a0a"))
			m.set_shader_parameter("light", Color("ffb83a"))
			m.set_shader_parameter("glow", 1.7)
			m.set_shader_parameter("lines", 1.0)
			m.set_shader_parameter("pace", 0.35)
			m.set_shader_parameter("rough", 0.8)
		&"coffee":
			m.set_shader_parameter("deep", Color("2a130a"))
			m.set_shader_parameter("light", Color("5a3018"))
			m.set_shader_parameter("glow", 0.05)
			m.set_shader_parameter("pace", 0.3)
	_liquids[kind] = m
	return m


## A real mug, for when the dungeon runs out of table.
static func mug(radius: float, colour: Color) -> Node3D:
	var n := Node3D.new()
	var clay := Geo.plain(colour, 0.0, 0.25)
	var r := radius
	n.add_child(Geo.instance(Geo.lathe([Vector2(0, 0), Vector2(r * 0.86, 0), Vector2(r, r * 0.12), Vector2(r, r * 2.1), Vector2(r * 0.88, r * 2.1), Vector2(r * 0.86, r * 1.6), Vector2(0, r * 1.6)], 24), [clay]))
	var loop := TorusMesh.new()
	loop.inner_radius = r * 0.42
	loop.outer_radius = r * 0.66
	loop.material = clay
	var handle := MeshInstance3D.new()
	handle.mesh = loop
	handle.position = Vector3(r * 1.05, r * 1.05, 0)
	handle.rotation.x = PI / 2
	n.add_child(handle)
	n.add_child(_disc(r * 0.87, r * 1.72, liquid(&"coffee")))
	return n
