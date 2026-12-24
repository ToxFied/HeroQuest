class_name Choice
extends BoxContainer
## A row of words where one is lit.

signal picked(index: int)

var at := 0
var _size := 28


static func make(options: Array[String], start: int, font_size: int = 28, down: bool = false) -> Choice:
	var c := Choice.new()
	c.vertical = down
	c.add_theme_constant_override("separation", 0 if down else 4)
	c.at = start
	c._size = font_size
	for i in options.size():
		var b := Ui.button(options[i], func() -> void:
			c.at = i
			c._paint()
			c.picked.emit(i), font_size)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if down else HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(b)
	c._paint()
	return c


func _paint() -> void:
	for i in get_child_count():
		var b := get_child(i) as Button
		b.add_theme_color_override("font_color", Ui.GOLD if i == at else Ui.DIM)
