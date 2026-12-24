class_name ShopRow
extends Control
## One thing for sale.

const SIZE := Vector2(496, 60)

var icon_id: StringName
var title := ""
var text := ""
var price := 0
var affordable := true
var _action: Callable
var _hover := false


static func make(p_icon: StringName, p_title: String, p_text: String, p_price: int, p_ok: bool, action: Callable) -> ShopRow:
	var r := ShopRow.new()
	r.icon_id = p_icon
	r.title = p_title
	r.text = p_text
	r.price = p_price
	r.affordable = p_ok
	r._action = action
	r.custom_minimum_size = SIZE
	return r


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
		if affordable:
			_action.call()
		else:
			Sound.play("deny")


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.LIT if _hover and affordable else Ui.TILE)
	var tint := Color.WHITE if affordable else Color(0.45, 0.43, 0.52)
	draw_texture_rect(Ui.icon(icon_id), Rect2(6, 6, 48, 48), false, tint)
	var f := Ui.font()
	draw_string(f, Vector2(66, 27), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, tint)
	var small := 18 if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x > SIZE.x - 130 else 20
	draw_string(f, Vector2(66, 50), text, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 70, small, tint)
	draw_string(f, Vector2(SIZE.x - 74, 28), str(price), HORIZONTAL_ALIGNMENT_RIGHT, 62, 27, Ui.GOLD if affordable else Color(0.5, 0.4, 0.2))
