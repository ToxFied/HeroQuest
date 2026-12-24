class_name ConfirmBox
extends Overlay
## A question with two answers. Esc means no.

signal answered(yes: bool)


func ask(question: String, yes: String, no: String) -> void:
	body.add_child(Ui.centre_text(Ui.label(question, 64, Ui.WHITE, true)))
	var line := Ui.row(24)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var go := Ui.button(yes, func() -> void:
		queue_free()
		answered.emit(true), 40)
	go.add_theme_color_override("font_color", Ui.RED)
	line.add_child(go)
	line.add_child(Ui.button(no, close, 40))
	body.add_child(line)


func close() -> void:
	answered.emit(false)
	super()


func solid() -> bool:
	return false
