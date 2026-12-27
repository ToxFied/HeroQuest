class_name DiceTray
extends SubViewportContainer
## Real 3D dice that tumble in and land on the faces the rules rolled.

const SIZE := Vector2i(2200, 240)  ## Wider than the screen, so dice roll in from outside it.
const SPACING := 1.25
## Which side of the die carries which face: three skulls, two white shields, one black.
const SIDES: Array[Array] = [
	[Vector3.UP, Defs.Face.SKULL], [Vector3.DOWN, Defs.Face.SKULL], [Vector3.RIGHT, Defs.Face.SKULL],
	[Vector3.LEFT, Defs.Face.WHITE], [Vector3.BACK, Defs.Face.WHITE], [Vector3.FORWARD, Defs.Face.BLACK],
]

## Paper, ink, glow and metal for each set in Feats.DICE.
const LOOKS: Dictionary[StringName, Array] = {
	&"bone": [Color("f3ead6"), Color("16121f"), 0.0, 0.0], &"cherry": [Color("b3222e"), Color("fff0e0"), 0.0, 0.0],
	&"jade": [Color("2f8f6a"), Color("eaffea"), 0.0, 0.0], &"ink": [Color("1b1926"), Color("f3ead6"), 0.0, 0.0],
	&"brass": [Color("d8a040"), Color("2a1608"), 0.0, 0.75], &"lava": [Color("1c1216"), Color("ff7a20"), 2.2, 0.0],
	&"his": [Color("5a2a8a"), Color("ffc94a"), 1.2, 0.0],
}

var _view := SubViewport.new()
var _root := Node3D.new()
var _camera := Camera3D.new()
var _sum: Label


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.size = SIZE
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X if not Touch.on else Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	_view.add_child(_root)
	_camera.position = Vector3(0, 7.4, 3.3)
	_camera.rotation_degrees = Vector3(-66, 0, 0)
	_camera.fov = 26
	_view.add_child(_camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-62, 35, 0)
	key.light_energy = 1.5
	key.shadow_enabled = true
	_view.add_child(key)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("a8a4d0")
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	_sum = Ui.label("", 40)
	_sum.add_theme_constant_override("outline_size", 10)
	_sum.add_theme_color_override("font_outline_color", Color.BLACK)
	_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sum.position = Vector2(0, SIZE.y - 46)
	_sum.size = Vector2(SIZE.x, 46)
	get_parent().add_child.call_deferred(_sum)
	hide()
	_sum.hide()


## One of the player's dice, or one of Zargon's when `foe`.
static func make_die(foe: bool = false) -> Node3D:
	var die := Node3D.new()
	var look: Array = LOOKS[&"bone" if foe else Feats.DICE[Settings.dice][0]]
	var paper: Color = look[0] * (Color(1.0, 0.62, 0.56) if foe else Color.WHITE)
	var paint := func(face: Texture2D) -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = load("res://src/shaders/dice.gdshader")
		if face:
			m.set_shader_parameter("face", face)
		m.set_shader_parameter("paper", paper if face else paper.darkened(0.18))
		m.set_shader_parameter("ink", look[1])
		m.set_shader_parameter("shine", look[2])
		m.set_shader_parameter("metal", look[3])
		m.set_shader_parameter("dim", 1.0)
		return m
	var core := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.86
	box.material = paint.call(null)
	core.mesh = box
	die.add_child(core)
	for side in SIDES:
		var normal: Vector3 = side[0]
		var face: Defs.Face = side[1]
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.86
		quad.material = paint.call(load("res://assets/tiles/die_%s.png" % (["skull", "white", "black"][face])))
		var node := MeshInstance3D.new()
		node.mesh = quad
		node.position = normal * 0.436
		var up := Vector3.FORWARD if absf(normal.y) > 0.5 else Vector3.UP
		node.basis = Basis.looking_at(-normal, up)
		die.add_child(node)
	return die


## Turns the die so `face` looks up and reads the right way round.
static func _rest(face: Defs.Face, yaw: float) -> Quaternion:
	var normal := Vector3.UP
	for side in SIDES:
		if side[1] == face:
			normal = side[0]
			break
	var up := Vector3.FORWARD if absf(normal.y) > 0.5 else Vector3.UP
	var shown := Basis.looking_at(-normal, up)
	var wanted := Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	return Quaternion(Vector3.UP, yaw) * (wanted * shown.inverse()).get_rotation_quaternion()


func roll(faces: Array[Defs.Face], guards: Array[Defs.Face], hero_attacks: bool, damage: int, pace: float, words: String = "") -> void:
	for n in _root.get_children():
		n.queue_free()
	show()
	_sum.hide()
	var count := faces.size() + guards.size()
	var gap := 0.9 if not guards.is_empty() else 0.0
	var width := (count - 1) * SPACING + gap
	# Pull the camera back when a lot of dice are in play.
	_camera.position = Vector3(0, 7.4, 3.3) * maxf(1.0, width / 10.5)
	var x := -width / 2.0
	Sound.play("dice", 1.0, 0.12)
	var lucky: Array[Node3D] = []
	var duds: Array[Node3D] = []
	var time := 0.62 * pace
	for i in count:
		var attack := i < faces.size()
		if i == faces.size():
			x += gap
		var face: Defs.Face = faces[i] if attack else guards[i - faces.size()]
		var die := make_die(attack != hero_attacks)
		_root.add_child(die)
		var rest := _rest(face, randf_range(-0.22, 0.22))
		var goal := Vector3(x, 0, randf_range(-0.12, 0.12))
		x += SPACING
		var start := Vector3((-1.0 if attack else 1.0) * 17.0, 2.4, randf_range(1.5, 3.0))
		var axis := Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4), randf_range(-1, 1)).normalized()
		var spin := randf_range(11.0, 16.0)
		var tween := create_tween()
		tween.tween_method(func(t: float) -> void:
			var ease_out := 1.0 - pow(1.0 - t, 2.2)
			die.position = start.lerp(goal, ease_out)
			die.position.y = absf(cos(t * PI * 2.5)) * 2.2 * pow(1.0 - t, 1.6)
			die.quaternion = Quaternion(axis, spin * pow(1.0 - t, 1.8)) * rest, 0.0, 1.0, time + i * 0.03 * pace)
		var good := face == Defs.Face.SKULL if attack else face == (Defs.Face.SKULL if words != "" else (Defs.Face.BLACK if hero_attacks else Defs.Face.WHITE))
		if good:
			lucky.append(die)
		else:
			duds.append(die)
	await get_tree().create_timer(time + count * 0.03 * pace).timeout
	for die in duds:
		if is_instance_valid(die):
			for n in die.get_children():
				create_tween().tween_property((n as MeshInstance3D).mesh.surface_get_material(0), "shader_parameter/dim", 0.3, 0.1)
	for die in lucky:
		if is_instance_valid(die):
			var tween := create_tween()
			tween.tween_property(die, "scale", Vector3.ONE * 1.18, 0.07 * pace)
			tween.tween_property(die, "scale", Vector3.ONE, 0.12 * pace)
	_sum.text = "%d damage" % damage if damage > 0 else ("Blocked" if faces.has(Defs.Face.SKULL) else "Miss")
	if words != "":
		_sum.text = words
	_sum.add_theme_color_override("font_color", (Ui.GOLD if hero_attacks else Ui.RED) if damage > 0 else Ui.WHITE)
	_sum.position = position + Vector2(0, SIZE.y - 40)
	_sum.show()
	await get_tree().create_timer(0.34 * pace).timeout


## Hides the words under the dice, so a question can go there.
func hush() -> void:
	_sum.hide()


func clear() -> void:
	hide()
	_sum.hide()
