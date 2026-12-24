class_name GearRow
extends Control
## One of a hero's three slots, with what's in it.

signal pressed

const SIZE := Vector2(320, 66)
const NAMES: Dictionary[StringName, Array] = {
	&"weapon": ["No weapon", &"broadsword"], &"armor": ["No armour", &"chain_mail"], &"trinket": ["No trinket", &"rabbit_foot"],
}

var slot: StringName
var gear_id: StringName
var _hover := false


static func make(p_slot: StringName, p_gear: StringName) -> GearRow:
	var r := GearRow.new()
	r.slot = p_slot
	r.gear_id = p_gear
	r.custom_minimum_size = SIZE
	r.mouse_filter = Control.MOUSE_FILTER_STOP if p_gear != &"" else Control.MOUSE_FILTER_IGNORE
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
		pressed.emit()


func _draw() -> void:
	var f := Ui.font()
	if _hover:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Ui.LIT)
	draw_rect(Rect2(4, 4, 58, 58), Color.BLACK)
	if gear_id == &"":
		draw_texture_rect(Ui.silhouette(Ui.icon(NAMES[slot][1])), Rect2(9, 9, 48, 48), false, Color(0.55, 0.55, 0.6))
		draw_string(f, Vector2(74, 41), NAMES[slot][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Ui.DIM)
		return
	var g := Defs.gear[gear_id]
	draw_texture_rect(Ui.icon(gear_id), Rect2(9, 9, 48, 48), false)
	draw_string(f, Vector2(74, 24), g.title, HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 78, 24, Color.WHITE)
	draw_multiline_string(f, Vector2(74, 43), g.summary(), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 78, 18, 2, Ui.BLUE)
