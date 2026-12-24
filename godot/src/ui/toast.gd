class_name Toast
extends Control
## News that slides in at the top: achievements and new heroes.

const SIZE := Vector2(520, 92)

var _waiting: Array[Dictionary] = []
var _now: Dictionary = {}
var _age := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE


func push(news: Array[Dictionary]) -> void:
	_waiting.append_array(news)


func _process(delta: float) -> void:
	if _now.is_empty():
		if _waiting.is_empty():
			return
		_now = _waiting.pop_front()
		_age = 0.0
		Sound.play("unlock")
	_age += delta
	if _age > 3.6:
		_now = {}
	var slide := minf(clampf(_age / 0.25, 0, 1), clampf((3.6 - _age) / 0.25, 0, 1))
	position = Vector2((get_viewport_rect().size.x - SIZE.x) / 2, lerpf(-SIZE.y, 16, ease(slide, 0.4)))
	queue_redraw()


func _draw() -> void:
	if _now.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color.BLACK)
	draw_rect(Rect2(0, SIZE.y - 4, SIZE.x, 4), Ui.GOLD)
	if _now["type"] == &"hero":
		Figure.draw_bust(self, _now["id"], Rect2(12, 10, 72, 72))
	else:
		draw_texture_rect(Ui.icon(_now["icon"]), Rect2(24, 22, 48, 48), false)
	draw_string(Ui.font(), Vector2(98, 42), _now["title"], HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 110, 32, Ui.GOLD)
	draw_string(Ui.font(), Vector2(98, 72), _now["text"], HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 110, 24, Color.WHITE)
