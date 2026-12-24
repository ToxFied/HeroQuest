class_name PickCard
extends Control
## One of a few things to choose from: an upgrade, a relic or a piece of gear.

signal picked

const SIZE := Vector2(400, 216)

var hero: Unit
var icon_id: StringName
var head := ""
var head_colour := Color.WHITE
var title := ""
var text := ""
var joke := ""
var number := 1
var _hover := false


static func boon(h: Unit, id: StringName, n: int) -> PickCard:
	var b := Defs.boons[id]
	var c := _make(b.title, b.text, n)
	c.hero = h
	c.head = h.page().title
	c.head_colour = h.page().color
	return c


static func relic(id: StringName, n: int) -> PickCard:
	var r := Relics.all[id]
	var c := _make(r.title, r.text, n)
	c.icon_id = id
	c.head = "Relic"
	c.head_colour = Ui.GOLD
	c.joke = r.joke
	return c


static func gear(id: StringName, n: int) -> PickCard:
	var g := Defs.gear[id]
	var c := _make(g.title, g.summary(), n)
	c.icon_id = id
	c.head = {&"weapon": "Weapon", &"armor": "Armour", &"trinket": "Trinket"}[g.slot]
	c.head_colour = Ui.BLUE
	c.joke = g.joke
	return c


static func gift(g: Run.GiftDef, n: int) -> PickCard:
	var c := _make(g.title, g.text, n)
	c.icon_id = g.icon
	c.head = "Gift"
	c.head_colour = Ui.VIOLET
	return c


static func _make(p_title: String, p_text: String, n: int) -> PickCard:
	var c := PickCard.new()
	c.title = p_title
	c.text = p_text
	c.number = n
	c.custom_minimum_size = SIZE
	return c


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		_hover = true
		Sound.play("hover")
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_hover = false
		queue_redraw())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		picked.emit()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.LIT if _hover else Ui.TILE)
	var face := Rect2(14, 14, 76, 76)
	draw_rect(face, head_colour.darkened(0.72))
	if hero:
		Figure.draw_bust(self, hero.look(), face)
	else:
		draw_texture_rect(Ui.icon(icon_id), Rect2(16, 16, 72, 72), false)
	var f := Ui.font()
	draw_string(f, Vector2(106, 42), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, head_colour)
	draw_string(f, Vector2(106, 78), title, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 114, 34 if f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x > SIZE.x - 116 else 40, Color.WHITE)
	draw_string(f, Vector2(SIZE.x - 40, 40), str(number), HORIZONTAL_ALIGNMENT_RIGHT, 26, 27, Ui.DIM)
	draw_multiline_string(f, Vector2(16, 122), text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 30, 24, 3, Color.WHITE)
	if joke != "":
		var two := f.get_string_size(joke, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > SIZE.x - 30
		draw_multiline_string(f, Vector2(16, SIZE.y - (36 if two else 14)), joke, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 30, 20, 2, Ui.VIOLET)
