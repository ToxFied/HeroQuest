class_name RouteCard
extends Control
## A way down: the place, what is odd about it and what waits at the end.

signal picked

const SIZE := Vector2(400, 400)

var route: Places.Route
var number := 1
var depth := 1
var gold := 0
var _hover := false


static func make(r: Places.Route, n: int, p_depth: int, p_gold: int) -> RouteCard:
	var c := RouteCard.new()
	c.route = r
	c.number = n
	c.depth = p_depth
	c.gold = p_gold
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


func _tile(part: String, box: Rect2, shade: float) -> void:
	draw_texture_rect_region(Ui.keep("res://assets/tiles/%s_%s.png" % [route.biome, part]) as Texture2D, box, Rect2(Vector2.ZERO, box.size), Color(shade, shade, shade))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.LIT if _hover else Ui.TILE)
	# A slice of the place, drawn at four pixels to one.
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * 4)
	var glow := 1.0 if _hover else 0.8
	for x in 4:
		# The card is 100 texels wide, so the last tile is cut short.
		var wide := 4 if x == 3 else 32
		_tile("wall%d" % (1 if x == 1 else 0), Rect2(x * 32, 0, wide, 32), glow)
		_tile("floor%d" % [0, 1, 0, 2][x], Rect2(x * 32, 32, wide, 13), glow * 0.8)
	draw_set_transform(Vector2.ZERO)
	var who := route.boss
	if who == &"":
		var locals := Places.biomes[route.biome].monsters
		who = locals[(route.name_index * 3 + depth) % locals.size()]
	Figure.draw_figure(self, who, 0, Vector2(300, 174), 3.0 if route.reward != &"boss" else 2.0)
	var f := Ui.font()
	draw_string(f, Vector2(16, 210), Places.biomes[route.biome].title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Ui.GOLD)
	draw_string(f, Vector2(SIZE.x - 40, 210), str(number), HORIZONTAL_ALIGNMENT_RIGHT, 26, 27, Ui.DIM)
	var name_size := 34 if f.get_string_size(route.title(), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x > SIZE.x - 30 else 40
	draw_string(f, Vector2(16, 246), route.title(), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 28, name_size, Color.WHITE)
	var reward := Places.rewards[route.reward]
	_line(262, &"boss" if route.reward == &"boss" else (&"heart" if route.reward == &"rest" else route.reward), reward.title, reward.text if route.reward != &"gold" else "%d gold." % gold, Ui.GREEN)
	if route.twist != &"":
		var twist := Places.twists[route.twist]
		_line(330, &"warning", twist.title, twist.text, Ui.RED)


func _line(y: float, icon: StringName, title: String, text: String, colour: Color) -> void:
	draw_texture_rect(Ui.icon(icon), Rect2(14, y, 48, 48), false)
	draw_string(Ui.font(), Vector2(74, y + 20), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, colour)
	draw_multiline_string(Ui.font(), Vector2(74, y + 41), text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 84, 20, 2, Color.WHITE)
