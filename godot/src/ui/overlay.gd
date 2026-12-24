class_name Overlay
extends Control
## A full-screen panel over whatever is running. Esc closes it.

signal closed

var body := Ui.column(14)


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Ui.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(Ui.backdrop(Color.BLACK if solid() else Color(0, 0, 0, 0.95)))
	add_child(Ui.centred(body))
	modulate.a = 0.0
	tree_entered.connect(_open, CONNECT_ONE_SHOT)
	tree_exiting.connect(_rest_view.bind(false))


func _open() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.14)
	tween.tween_callback(_rest_view.bind(true))


static var _covers: Array[Overlay] = []

## Nobody can see the 3D scene behind solid black, so it stops drawing.
func _rest_view(covered: bool) -> void:
	_covers.erase(self)
	if covered and solid():
		_covers.append(self)
	get_viewport().disable_3d = not _covers.is_empty()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or get_parent().get_child(-1) != self:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	get_viewport().set_input_as_handled()
	if key.keycode == KEY_ESCAPE:
		close()
	elif not key.echo:
		_key(key.keycode)


## Panels full of text sit on plain black.
func solid() -> bool:
	return true


func _key(_code: Key) -> void:
	pass


func close() -> void:
	closed.emit()
	queue_free()
