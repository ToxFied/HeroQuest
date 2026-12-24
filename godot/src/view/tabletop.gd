class_name Tabletop
extends Node3D
## The table around the board: the mess people leave on it, and the man behind the screen.

const MOODS: Array[StringName] = [&"neutral", &"laugh", &"angry", &"shock", &"smug"]
const DICE := ["skull", "white", "black"]

var host: Node3D
var _face: ShaderMaterial
var _breath := 0.0
var _rest := 0.0
var _mood := 0
var _eyes := OmniLight3D.new()


## `pixels` is how large he looms: fewer pixels per unit is bigger.
func seat(middle: Vector3, pixels: float = 22.0, hiding: bool = true) -> void:
	var tall := 72.0 / pixels
	host = Node3D.new()
	host.position = middle
	add_child(host)
	var man := Geo.sprite(Geo.tile_texture("giant"), Geo.tile_texture("giant_n"), MOODS.size(), 160, pixels)
	man.position = Vector3(0, tall * 0.92 if hiding else 0.0, -0.5)
	_face = (man.mesh as QuadMesh).material as ShaderMaterial
	man.name = "Man"
	host.add_child(man)
	_rest = man.position.y
	# Three panels of cardboard, folded towards him.
	for i in 3 if hiding else 0:
		var wide: float = (128.0 if i == 1 else 64.0) / pixels
		var quad := QuadMesh.new()
		quad.size = Vector2(wide, tall)
		var m := Geo.surface("screen", Color.WHITE, {"repeat": Vector2(0.5 if i == 1 else 0.25, 1), "shift": Vector2([0.0, 0.25, 0.75][i], 0), "rough": 0.7})
		var panel := MeshInstance3D.new()
		panel.mesh = quad
		panel.set_surface_override_material(0, m)
		var side := i - 1
		var turn := -0.45 * side
		panel.rotation = Vector3(-0.12, turn, 0)
		panel.position = Vector3(side * (64.0 / pixels + cos(turn) * wide / 2.0), tall / 2.0, absf(side) * sin(0.45) * wide / 2.0)
		host.add_child(panel)
	_eyes.light_color = Color("ff9a3a")
	_eyes.light_energy = 1.6
	_eyes.omni_range = 220.0 / pixels
	_eyes.position = Vector3(0, tall * (1.7 if hiding else 0.9), 1.2)
	host.add_child(_eyes)


func mood(id: StringName) -> void:
	_mood = maxi(0, MOODS.find(id))
	if _face:
		_face.set_shader_parameter("frame", _mood)


func _process(delta: float) -> void:
	if host == null:
		return
	_breath += delta
	var man := host.get_node("Man") as Node3D
	var quick := 14.0 if MOODS[_mood] == &"laugh" else 1.4
	man.position.y = _rest + sin(_breath * quick) * (0.07 if quick > 2 else 0.05)


## Things around the edge of the board.
func litter(size: Vector2i, rng: RandomNumberGenerator) -> void:
	var floor_y := 0.0
	var spots: Array[Vector3] = []
	var w := float(size.x)
	var d := float(size.y)
	for i in 14:
		var along := rng.randf()
		var off := rng.randf_range(1.6, 3.4)
		match i % 4:
			0: spots.append(Vector3(-off, floor_y, along * d))
			1: spots.append(Vector3(w - 1 + off, floor_y, along * d))
			2: spots.append(Vector3(along * w, floor_y, d - 1 + off))
			3: spots.append(Vector3((along * 0.3 + (0.0 if i % 8 == 3 else 0.7)) * w, floor_y, -off))
	var kinds: Array[StringName] = [&"mug", &"dice", &"dice", &"pencil", &"pencil", &"books", &"snacks", &"paper", &"paper", &"dice", &"coin", &"coin", &"pencil", &"paper"]
	for at in spots:
		var thing := make(kinds.pop_at(rng.randi_range(0, kinds.size() - 1)), rng, Color("46507a"))
		thing.position = at
		thing.rotation.y = rng.randf() * TAU
		add_child(thing)


static func make(kind: StringName, rng: RandomNumberGenerator, mug := Color("c8443c")) -> Node3D:
	var n := Node3D.new()
	match kind:
		&"mug":
			n.add_child(Furniture.mug(0.75, mug))
		&"dice":
			for i in 1 + rng.randi() % 3:
				var die := die_mesh(0.62, rng.randf() > 0.6)
				die.position = Vector3(i * 0.85, 0.31, rng.randf_range(-0.4, 0.4))
				die.rotation = Vector3(PI / 2 * (rng.randi() % 4), rng.randf() * TAU, 0)
				n.add_child(die)
		&"pencil":
			var body := Geo.plain([Color("e8b33a"), Color("3f78b8"), Color("c8443c")][rng.randi() % 3], 0.0, 0.4)
			var stick := Geo.instance(Geo.lathe([Vector2(0.07, 0), Vector2(0.07, 2.2)], 6), [body])
			stick.rotation.z = PI / 2
			stick.position.y = 0.07
			n.add_child(stick)
			var tip := Geo.instance(Geo.lathe([Vector2(0.07, 0), Vector2(0.0, 0.22)], 6), [Geo.plain(Color("e8d0a0"))], Vector3(-2.2, 0.07, 0))
			tip.rotation.z = PI / 2
			n.add_child(tip)
			var rubber := Geo.instance(Geo.lathe([Vector2(0.0, -0.18), Vector2(0.075, -0.18), Vector2(0.075, 0)], 6), [Geo.plain(Color("e88a9a"))], Vector3(0, 0.07, 0))
			rubber.rotation.z = PI / 2
			n.add_child(rubber)
		&"books":
			var up := 0.0
			for i in 3:
				var cover := Geo.plain([Color("7a2230"), Color("2a4a6a"), Color("3a5a34"), Color("6a4a20")][(i + rng.randi()) % 4], 0.0, 0.7)
				var page := Geo.plain(Color("e6dcc0"))
				var book := Node3D.new()
				book.add_child(Geo.instance(Geo.box(Vector3(1.7, 0.05, 2.2)), [cover, cover]))
				book.add_child(Geo.instance(Geo.box(Vector3(1.6, 0.24, 2.1)), [page, page], Vector3(0.04, 0.05, 0)))
				book.add_child(Geo.instance(Geo.box(Vector3(1.7, 0.05, 2.2)), [cover, cover], Vector3(0, 0.29, 0)))
				book.position.y = up
				book.rotation.y = rng.randf_range(-0.3, 0.3)
				up += 0.34
				n.add_child(book)
		&"snacks":
			n.add_child(Geo.instance(Geo.lathe([Vector2(0.5, 0), Vector2(0.95, 0.5), Vector2(1.0, 0.52), Vector2(0.9, 0.5), Vector2(0.5, 0.12), Vector2(0, 0.12)], 20), [Geo.plain(Color("3f78b8"), 0.0, 0.3)]))
			var crisp := Geo.plain(Color("e8b04a"), 0.0, 0.8)
			for i in 26:
				var chip := Geo.instance(Geo.box(Vector3(0.3, 0.03, 0.26)), [crisp, crisp], Vector3(rng.randf_range(-0.55, 0.55), 0.34 + rng.randf() * 0.24, rng.randf_range(-0.55, 0.55)))
				chip.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
				n.add_child(chip)
		&"coin":
			for i in 1 + rng.randi() % 4:
				n.add_child(Geo.instance(Geo.lathe([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 0.05), Vector2(0, 0.05)], 14), [Geo.plain(Color("f0b838"), 0.0, 0.25, 0.7)], Vector3(rng.randf_range(-0.4, 0.4), 0.05 * (i % 2), rng.randf_range(-0.4, 0.4))))
		&"laptop":
			# Whoever brought this has the 2025 version open.
			var shell := Geo.plain(Color("3a3a46"), 0.0, 0.5)
			var keys := Geo.plain(Color("16151d"), 0.0, 0.8)
			n.add_child(Geo.instance(Geo.box(Vector3(2.7, 0.14, 1.8)), [shell, shell]))
			for z in 4:
				for x in 10:
					n.add_child(Geo.instance(Geo.box(Vector3(0.19, 0.04, 0.19)), [keys, keys], Vector3((x - 4.5) * 0.24, 0.13, (z - 2.2) * 0.25)))
			var lid := Node3D.new()
			lid.position = Vector3(0, 0.12, -0.88)
			lid.rotation.x = -0.28
			lid.add_child(Geo.instance(Geo.box(Vector3(2.7, 1.86, 0.1)), [shell, shell], Vector3(0, 0, -0.06)))
			var glass := QuadMesh.new()
			glass.size = Vector2(2.46, 1.64)
			var lit := StandardMaterial3D.new()
			lit.albedo_color = Color.BLACK
			lit.emission_enabled = true
			lit.emission_texture = Geo.tile_texture("crt")
			lit.emission_energy_multiplier = 1.5
			lit.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			lid.add_child(Geo.instance(glass, [lit], Vector3(0, 0.93, 0.0)))
			n.add_child(lid)
			var glow := OmniLight3D.new()
			glow.light_color = Color("6cf09a")
			glow.light_energy = 0.9
			glow.omni_range = 3.0
			glow.position = Vector3(0, 0.9, 0.7)
			n.add_child(glow)
		&"paper":
			var sheet := Geo.decal("papers", 2.6)
			sheet.position.y = 0.02
			n.add_child(sheet)
	return n


## One of the game's own dice: three skulls, two white shields, one black.
static func die_mesh(size: float, foe: bool = false) -> Node3D:
	var die := DiceTray.make_die(foe)
	die.scale = Vector3.ONE * size / 0.86
	return die
