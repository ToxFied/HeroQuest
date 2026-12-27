class_name HeroCard
extends Control
## One hero's status down the left edge. Click it to select the hero.

signal picked

const SIZE := Vector2(304, 92)
const LEFT := 98.0
const SMALL := Vector2(236, 74)  ## On a phone.

var hero: Unit
var selected := false
var in_combat := false
var _hover := false
var _hp := -1.0  ## Trails behind the real number, so a hit is easy to spot.


static func make(h: Unit) -> HeroCard:
	var c := HeroCard.new()
	c.hero = h
	c.custom_minimum_size = box()
	return c


static func box() -> Vector2:
	return SMALL if Touch.on else SIZE


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void: _hover = true)
	mouse_exited.connect(func() -> void: _hover = false)


func _process(delta: float) -> void:
	_hp = float(hero.hp) if _hp < hero.hp else move_toward(_hp, hero.hp, delta * 4.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		picked.emit()


func _draw() -> void:
	if Touch.on:
		_draw_small()
		return
	var d := hero.page()
	var done := in_combat and hero.acted
	if selected:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.LIT)
		draw_rect(Rect2(0, 0, 4, SIZE.y), d.color)
	elif _hover:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.TILE)
	var face := Rect2(10, 8, 76, 76)
	draw_rect(face, d.color.darkened(0.72) if hero.alive else Ui.TILE)
	Figure.draw_bust(self, hero.look(), face, (Color(0.5, 0.48, 0.58) if done else Color.WHITE) if hero.alive else Color(0.22, 0.2, 0.26))
	var f := Ui.font()
	draw_string(f, Vector2(LEFT, 28), d.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color.WHITE if hero.alive else Ui.DIM)
	if not hero.alive:
		draw_string(f, Vector2(LEFT, 58), "Fallen", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Ui.RED)
		return
	var most := hero.max_hp()
	var low := hero.hp * 3 <= most
	var wide := SIZE.x - LEFT - 12
	draw_string(f, Vector2(LEFT, 28), "%d/%d" % [hero.hp, most], HORIZONTAL_ALIGNMENT_RIGHT, wide, 27, Ui.RED if low else Color.WHITE)
	var step := minf(16.0, floorf((wide + 2) / most))
	for i in most:
		var colour := Color("3a2530")
		if i < hero.hp:
			colour = Ui.RED if low else Ui.GREEN
		elif i < _hp:
			colour = Color.WHITE
		draw_rect(Rect2(LEFT + i * step, 38, step - 2, 10), colour)
	var x := LEFT
	if in_combat:
		x = _stat(x, &"attack", "", not hero.acted)
		x = _stat(x, &"move", str(hero.move_left), hero.move_left > 0)
	else:
		x = _stat(x, &"attack", str(hero.atk_dice()), true)
		x = _stat(x, &"defence", str(hero.def_dice()), true)
		x = _stat(x, &"move", str(hero.move_points()), true)
	for id: StringName in hero.status:
		if not Hud.STATUS.has(id):
			continue
		draw_texture_rect(Ui.icon(id), Rect2(x, 58, 24, 24), false)
		x += 28


func _draw_small() -> void:
	var d := hero.page()
	var done := in_combat and hero.acted
	if selected:
		draw_rect(Rect2(Vector2.ZERO, SMALL), Ui.LIT)
		draw_rect(Rect2(0, 0, 4, SMALL.y), d.color)
	var face := Rect2(10, 6, 62, 62)
	draw_rect(face, d.color.darkened(0.72) if hero.alive else Ui.TILE)
	Figure.draw_bust(self, hero.look(), face, (Color(0.5, 0.48, 0.58) if done else Color.WHITE) if hero.alive else Color(0.22, 0.2, 0.26))
	var f := Ui.font()
	var left := 82.0
	var wide := SMALL.x - left - 10
	var most := hero.max_hp()
	var low := hero.hp * 3 <= most
	var health := "%d/%d" % [hero.hp, most] if hero.alive else ""
	var room := wide - f.get_string_size(health, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x - 6
	draw_string(f, Vector2(left, 23), d.title, HORIZONTAL_ALIGNMENT_LEFT, room, 24, Color.WHITE if hero.alive else Ui.DIM)
	if not hero.alive:
		draw_string(f, Vector2(left, 52), "Fallen", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Ui.RED)
		return
	draw_string(f, Vector2(left, 23), health, HORIZONTAL_ALIGNMENT_RIGHT, wide, 24, Ui.RED if low else Color.WHITE)
	var step := minf(14.0, floorf((wide + 2) / most))
	for i in most:
		var colour := Color("3a2530")
		if i < hero.hp:
			colour = Ui.RED if low else Ui.GREEN
		elif i < _hp:
			colour = Color.WHITE
		draw_rect(Rect2(left + i * step, 31, step - 2, 8), colour)
	var x := left
	var stats: Array[Array] = [[&"attack", "", not hero.acted], [&"move", str(hero.move_left), hero.move_left > 0]]
	if not in_combat:
		stats = [[&"attack", str(hero.atk_dice()), true], [&"defence", str(hero.def_dice()), true], [&"move", str(hero.move_points()), true]]
	for s in stats:
		draw_texture_rect(Ui.icon(s[0]), Rect2(x, 45, 24, 24), false, Color.WHITE if s[2] else Color(0.3, 0.28, 0.36))
		draw_string(f, Vector2(x + 26, 65), s[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE if s[2] else Ui.DIM)
		x += 30 if s[1] == "" else 50
	for id: StringName in hero.status:
		if Hud.STATUS.has(id) and x < SMALL.x - 24:
			draw_texture_rect(Ui.icon(id), Rect2(x, 45, 24, 24), false)
			x += 26


func _stat(x: float, id: StringName, value: String, ready: bool) -> float:
	draw_texture_rect(Ui.icon(id), Rect2(x, 58, 24, 24), false, Color.WHITE if ready else Color(0.3, 0.28, 0.36))
	if value == "":
		return x + 36
	draw_string(Ui.font(), Vector2(x + 28, 80), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color.WHITE if ready else Ui.DIM)
	return x + 60
