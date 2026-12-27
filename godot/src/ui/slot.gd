class_name Slot
extends Control
## A square icon with a hotkey, used for abilities, potions and gear.

signal pressed

const BOX := 60.0

var icon_id: StringName
var key := ""
var badge := ""
var enabled := true
var active := false
var title := ""
var text := ""
var hovered := false
var _down := false


static func make(p_icon: StringName, p_title: String, p_text: String, p_key: String = "") -> Slot:
	var s := Slot.new()
	s.icon_id = p_icon
	s.title = p_title
	s.text = p_text
	s.key = p_key
	s.custom_minimum_size = Vector2(BOX, BOX + 22)
	if Touch.on:
		s.key = ""
		s.custom_minimum_size.y = BOX
	return s


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func() -> void:
		hovered = true
		Sound.play("hover")
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hovered = false
		_down = false
		queue_redraw())


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_down = click.pressed
		queue_redraw()
		if click.pressed:
			pressed.emit()


func _draw() -> void:
	var box := Rect2(0, 0, BOX, BOX)
	var lit := hovered and enabled
	if active:
		draw_rect(box, Ui.GOLD)
	elif lit:
		draw_rect(box, Color.WHITE)
	draw_rect(box.grow(-3), Color("4a3a12") if active else (Ui.LIT if lit else Ui.TILE))
	var sink := 2.0 if _down and enabled else 0.0
	draw_texture_rect(Ui.icon(icon_id), Rect2(6, 6 + sink, 48, 48), false, Color.WHITE if enabled else Color(0.42, 0.4, 0.5))
	if badge != "":
		draw_rect(box.grow(-3), Color(0, 0, 0, 0.6))
		Ui.draw_text(self, Vector2(BOX / 2, 43), badge, 40, Color.WHITE, true)
	if key != "":
		var f := Ui.font()
		var wide := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(f, Vector2(roundf((BOX - wide) / 2), BOX + 18), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Ui.GOLD if active else (Color.WHITE if enabled else Ui.DIM))
