class_name Fit
extends Container
## Centres its child and shrinks it when it would not fit on the screen. On a phone that would
## make long pages unreadable, so there they keep their width and scroll.

const EDGE := 20.0

var edge := EDGE
var pinned := false  ## Keeps the child at the top left, for a list next to something else.
var _at := 0.0
var _spare := 0.0  ## How much doesn't fit.
var _speed := 0.0
var _loose := false


static func scale_for(need: Vector2, room: Vector2) -> float:
	return minf(1.0, minf(room.x / maxf(need.x, 1.0), room.y / maxf(need.y, 1.0)))


func _ready() -> void:
	set_process(Touch.on)


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var sides := Vector2.ZERO if pinned else Touch.edges(get_viewport())
	var room := size - Vector2(sides.x + sides.y, 0) - Vector2.ONE * edge * 2
	for child: Control in get_children():
		var need := child.get_combined_minimum_size()
		var by := scale_for(need, room)
		_spare = 0.0
		if Touch.on:
			var wide := minf(1.0, room.x / maxf(need.x, 1.0))
			if by < wide * 0.88:
				by = wide
				_spare = need.y * by - room.y
		_at = clampf(_at, -_spare, 0)
		child.size = need
		child.scale = Vector2.ONE * by
		child.position = Vector2(sides.x, 0) + Vector2(edge, edge) if pinned else Vector2(sides.x + edge + (room.x - need.x * by) / 2.0, (size.y - need.y * by) / 2.0)
		if _spare > 0:
			child.position.y = edge + _at
		child.position = child.position.round()
	queue_redraw()


func scrolls() -> bool:
	return _spare > 0 and is_visible_in_tree()


func rewind() -> void:
	_at = 0.0
	catch()
	queue_sort()


func catch() -> void:
	_loose = false
	_speed = 0.0


func drag(by: float) -> void:
	_loose = false
	_speed = lerpf(_speed, by / maxf(get_process_delta_time(), 0.001), 0.4)
	_move(by)


func let_go() -> void:
	_loose = true


func _move(by: float) -> void:
	_at = clampf(_at + by, -_spare, 0)
	queue_sort()


func _process(delta: float) -> void:
	if _loose and absf(_speed) > 20:
		_move(_speed * delta)
		_speed *= exp(-4.0 * delta)


func _draw() -> void:
	if _spare <= 0:
		return
	var tall := size.y - edge * 2
	var bar := maxf(40, tall * tall / (tall + _spare))
	draw_rect(Rect2(size.x - 8, edge + (tall - bar) * -_at / _spare, 4, bar), Color("5b586a"))
