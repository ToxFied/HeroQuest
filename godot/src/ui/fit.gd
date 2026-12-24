class_name Fit
extends Container
## Centres its child and shrinks it when it would not fit on the screen.

const EDGE := 20.0


static func scale_for(need: Vector2, room: Vector2) -> float:
	return minf(1.0, minf(room.x / maxf(need.x, 1.0), room.y / maxf(need.y, 1.0)))


func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	for child: Control in get_children():
		var need := child.get_combined_minimum_size()
		var by := scale_for(need, size - Vector2.ONE * EDGE * 2)
		child.size = need
		child.scale = Vector2.ONE * by
		child.position = ((size - need * by) / 2.0).round()
