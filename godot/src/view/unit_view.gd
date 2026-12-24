class_name UnitView
extends Node3D
## The figure on the board: animation, facing, hits and dying.

## Frames on every sheet, left to right.
const FRAMES := 19
const IDLE := 0
const WALK := 4
const ATTACK := 10  ## Two of wind-up, the hit, the follow-through and the recovery.
const CAST := 15
const HURT := 17
const DOWN := 18
const FLIERS: Array[StringName] = [&"bat", &"ghost", &"imp"]
const HEIGHTS: Dictionary[StringName, float] = {
	&"slimelet": 0.6, &"slime": 0.85, &"goblin": 1.0, &"bomber": 1.0, &"spider": 0.75, &"kevin": 1.0, &"bat": 1.35,
	&"golem": 1.35, &"knight": 1.35, &"wizard": 1.45, &"ogre": 2.2, &"slime_queen": 2.1, &"dragon": 2.75, &"lich": 2.3, &"zargon": 2.4,
	&"intern": 1.35, &"drummer": 1.5,
}
const TINTS: Dictionary[StringName, Color] = {
	&"armoured": Color(0.75, 0.88, 1.2), &"angry": Color(1.35, 0.72, 0.66), &"huge": Color(1.1, 1.05, 0.85),
	&"speedy": Color(0.8, 1.2, 0.85), &"explosive": Color(1.3, 0.95, 0.55), &"healing": Color(0.85, 1.25, 1.0), &"prickly": Color(1.1, 0.8, 1.25),
}

static func ground_row(big: bool) -> int:
	return 89 if big else 60

var unit: Unit
var material: ShaderMaterial
var stand: MeshInstance3D  ## The coloured rim of the base.
var height := 1.1
var gone := false
var _mesh: MeshInstance3D
var _clock := randf() * 4.0
var _anim := &"idle"
var _held := -1


static func make(u: Unit) -> UnitView:
	var v := UnitView.new()
	v.unit = u
	var sheet: Texture2D = load("res://assets/sprites/%s.png" % u.look())
	var normals: Texture2D = load("res://assets/sprites/%s_n.png" % u.look())
	var big := u.is_boss()
	v._mesh = Geo.sprite(sheet, normals, FRAMES, ground_row(big), 30.0)
	v.material = (v._mesh.mesh as QuadMesh).material
	v.height = HEIGHTS.get(u.look(), HEIGHTS.get(u.kind, 1.25))
	v._mesh.position.y = 0.05
	if u.affix != &"":
		v._mesh.scale = Vector3.ONE * (1.35 if u.affix == &"huge" else 1.15)
		v.height *= v._mesh.scale.y
		v.material.set_shader_parameter("tint", TINTS[u.affix])
	v.add_child(v._mesh)
	# Everyone is a miniature, so everyone gets a base.
	var wide := 0.62 if big else 0.34
	var colour := u.page().color if u.is_hero else (Color("d8a52e") if u.affix != &"" or big else Color("8a2a30"))
	v.stand = Geo.instance(Geo.lathe([Vector2(wide, 0), Vector2(wide, 0.035), Vector2(wide * 0.93, 0.06), Vector2(wide * 0.8, 0.06)], 24), [Geo.plain(colour, 0.12, 0.4)])
	var felt := Geo.instance(Geo.lathe([Vector2(wide * 0.82, 0.05), Vector2(0, 0.05)], 24), [Geo.plain(Color("17141c"), 0.0, 0.9)])
	for part: Node3D in [v.stand, felt]:
		part.position.z = -wide * 0.42
		v.add_child(part)
	v.position = World.spot(u.pos)
	v.face(Vector2i.RIGHT if u.is_hero else Vector2i.LEFT)
	return v


func _process(delta: float) -> void:
	_clock += delta
	if _held >= 0:
		_frame(_held)
	elif _anim == &"walk":
		_frame(WALK + int(_clock * 14.0) % 6)
	else:
		_frame(IDLE + int(_clock * 4.5) % 4)
	if unit.kind in FLIERS and _held != DOWN:
		_mesh.position.y = 0.22 + sin(_clock * 3.0) * 0.05
	material.set_shader_parameter("fade", 0.5 if unit.has_status(&"hidden") else 0.0)


func _frame(i: int) -> void:
	material.set_shader_parameter("frame", i)


func face(d: Vector2i) -> void:
	if d.x != 0:
		material.set_shader_parameter("flip", d.x < 0)


func face_cell(c: Vector2i) -> void:
	face(c - unit.pos)


func walk(path: Array[Vector2i], pace: float) -> void:
	_anim = &"walk"
	var from := position
	for c in path:
		var to := World.spot(c)
		face(Vector2i(signi(roundi(to.x - from.x)), 0))
		Sound.pick("step", 3, 1.0 if unit.is_hero else 0.8)
		var tween := create_tween()
		var start := from
		tween.tween_method(func(t: float) -> void:
			position = start.lerp(to, t) + Vector3(0, sin(t * PI) * 0.12, 0), 0.0, 1.0, pace)
		await tween.finished
		from = to
	_anim = &"idle"


## Plays the swing. Returns at the moment of impact; the follow-through keeps going.
func attack(toward: Vector3, lunge: float, pace: float) -> void:
	var home := World.spot(unit.pos)
	var d := toward - home
	d.y = 0
	face(Vector2i(signi(roundi(d.x)), 0))
	d = d.normalized() * lunge
	_held = ATTACK
	var tween := create_tween()
	tween.tween_property(self, "position", home - d * 0.35, 0.09 * pace).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _held = ATTACK + 1)
	tween.tween_interval(0.08 * pace)
	tween.tween_property(self, "position", home + d, 0.06 * pace)
	await tween.finished
	_held = ATTACK + 2
	var back := create_tween()
	back.tween_interval(0.1 * pace)
	back.tween_callback(func() -> void: _held = ATTACK + 3)
	back.tween_interval(0.07 * pace)
	back.tween_callback(func() -> void: _held = ATTACK + 4)
	back.tween_property(self, "position", home, 0.16 * pace).set_ease(Tween.EASE_IN_OUT)
	back.tween_callback(func() -> void: _held = -1)


func hurt(from: Vector3, pace: float) -> void:
	var home := World.spot(unit.pos)
	var push := (home - from)
	push.y = 0
	push = push.normalized() * 0.22
	_held = HURT
	flash(Color.WHITE, 0.16)
	var tween := create_tween()
	tween.tween_property(self, "position", home + push, 0.06 * pace)
	tween.tween_property(self, "position", home, 0.2 * pace).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _held = -1)


func dodge(pace: float) -> void:
	var home := World.spot(unit.pos)
	var tween := create_tween()
	tween.tween_property(self, "position", home + Vector3(0.14, 0, -0.08), 0.07 * pace)
	tween.tween_property(self, "position", home, 0.14 * pace)


func flash(colour: Color, time: float) -> void:
	if Settings.calm:
		return
	var tween := create_tween()
	tween.tween_method(func(a: float) -> void: material.set_shader_parameter("flash", Color(colour, a)), 0.95, 0.0, time)


## Arms up: for spells, shouting and being pleased with yourself.
func cheer(pace: float) -> void:
	var home := position
	_held = CAST
	var tween := create_tween()
	tween.tween_property(self, "position", home + Vector3(0, 0.3, 0), 0.13 * pace).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _held = CAST + 1)
	tween.tween_property(self, "position", home, 0.13 * pace).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _held = -1)
	await tween.finished


func die(pace: float) -> void:
	gone = true
	_held = HURT
	var tween := create_tween()
	tween.tween_interval(0.08 * pace)
	tween.tween_callback(func() -> void: _held = DOWN)
	tween.tween_interval((0.5 if unit.is_hero else 0.22) * pace)
	tween.tween_method(func(t: float) -> void: material.set_shader_parameter("dissolve", t), 0.0, 1.0, 0.4 * pace)
	await tween.finished
	queue_free()


## Slides to a square after a shove.
func slide(to: Vector3, pace: float) -> void:
	_held = HURT
	var tween := create_tween()
	tween.tween_property(self, "position", to, 0.18 * pace).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: _held = -1)
	await tween.finished


## Over the edge and out of the game.
func drop_into(at: Vector3, pace: float) -> void:
	_held = HURT
	var tween := create_tween()
	tween.tween_property(self, "position", at + Vector3(0, 0.45, 0), 0.16 * pace).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", at + Vector3(0, -2.4, 0), 0.34 * pace).set_ease(Tween.EASE_IN)
	await tween.finished


func appear(pace: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_method(func(t: float) -> void: material.set_shader_parameter("dissolve", t), 1.0, 0.0, 0.4 * pace)
	tween.tween_property(self, "position:y", 0.0, 0.3 * pace).from(0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func vanish(pace: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: material.set_shader_parameter("dissolve", t), 0.0, 1.0, 0.2 * pace)
	await tween.finished


func outline(colour: Color) -> void:
	material.set_shader_parameter("edge", colour)
